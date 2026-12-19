using Magique.Api.Security;
using Magique.Application.Features.Bar;
using Magique.Domain.Entities;
using Magique.Infrastructure.Persistence;
using MediatR;
using Magique.Domain.Constants;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using System.Security.Cryptography;

namespace Magique.Api.Controllers;

public partial class BarController
{
    [HttpPost("offline-prepare/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> PrepareOffline(Guid unit, [FromBody] BarOfflinePrepareRequest request, CancellationToken ct)
    {
        await ConfirmAsync(unit, request.Pin, "BAR_OFFLINE_PREPARE", unit,
            UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.MainStoreManager,
            UserRole.SystemAdministrator, UserRole.ManagingDirector, UserRole.GroupBarManager);
        if (string.IsNullOrWhiteSpace(request.DeviceId) || request.DeviceId.Length > 80 ||
            !request.DeviceId.All(c => char.IsAsciiLetterOrDigit(c) || c is '-' or '_')) return BadRequest();
        byte[] key;
        if (string.IsNullOrWhiteSpace(request.VerifierKey)) return BadRequest();
        try { key = Convert.FromBase64String(request.VerifierKey); }
        catch (FormatException) { return BadRequest(); }
        if (key.Length != 32) return BadRequest();
        var stations = await _db.BarStations.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.IsActive)
            .OrderBy(s => s.Code).ToListAsync(ct);
        if (stations.Count == 0) return BadRequest(new { error = "Configure a station first." });
        var station = stations[0];
        var settingKey = "offline-terminal-" + request.DeviceId;
        var setting = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == settingKey, ct);
        if (setting == null)
        {
            setting = new SystemSetting { BusinessUnitId = unit, Key = settingKey, Category = "BarOffline" };
            _db.SystemSettings.Add(setting);
        }
        setting.Value = "enabled";
        setting.UpdatedByUserId = GetCurrentUserId();
        setting.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);
        var users = await _db.Users.AsNoTracking().Where(u => u.AccountStatus == AccountStatus.Active &&
            !u.IsLocked && !u.IsBarDutyBlocked && !u.PinResetDue && u.PinHash != "" && u.PinSalt != "").ToListAsync(ct);
        var now = DateTime.UtcNow;
        var expires = now.AddHours(8);
        var signer = new BarOfflineGrantSigner(HttpContext.RequestServices.GetRequiredService<IConfiguration>());
        var profiles = new List<object>();
        foreach (var user in users.Where(u => u.Scope == UserScope.Global || u.GetAllBusinessUnitIds().Contains(unit)))
        {
            var role = user.GetAllAssignedRoles().FirstOrDefault(r => r is UserRole.WaiterFloorStaff or
                UserRole.FrontBarBartender or UserRole.BarCashier or UserRole.KitchenChef);
            if (!user.GetAllAssignedRoles().Contains(role) || role is not (UserRole.WaiterFloorStaff or
                UserRole.FrontBarBartender or UserRole.BarCashier or UserRole.KitchenChef)) continue;
            byte[] hash, salt;
            try { hash = Convert.FromBase64String(user.PinHash); salt = Convert.FromBase64String(user.PinSalt); }
            catch (FormatException) { continue; }
            if (hash.Length != 32 || salt.Length != 16) continue;
            var destinations = role == UserRole.KitchenChef
                ? stations.Where(s => s.StationType is BarStationType.Kitchen or BarStationType.Chipsi)
                : role == UserRole.FrontBarBartender
                    ? stations.Where(s => s.StationType is not (BarStationType.Kitchen or BarStationType.Chipsi))
                    : stations.Take(1);
            foreach (var destination in destinations)
            {
                var grant = signer.Sign(new BarOfflineGrant(user.Id, unit, destination.Id, Guid.Empty,
                    request.DeviceId, role.ToString(), now, expires));
                profiles.Add(new { userId = user.Id, stationId = destination.Id, employeeCode = user.EmployeeCode,
                    name = user.FullName, initials = user.Initials, email = user.Email, department = user.Department,
                    role = role.ToString(), salt = user.PinSalt,
                    verifier = Convert.ToBase64String(HMACSHA256.HashData(key, hash)), grant, expiresUtc = expires });
            }
            CryptographicOperations.ZeroMemory(hash);
        }
        CryptographicOperations.ZeroMemory(key);
        return Ok(new { stationId = station.Id, profiles });
    }

    [HttpPost("offline-grant/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> IssueOfflineGrant(Guid unit, [FromBody] BarOfflineGrantRequest request, CancellationToken ct)
    {
        var actor = await Staff(unit);
        if (string.IsNullOrWhiteSpace(request.DeviceId) || request.DeviceId.Length > 100)
            return BadRequest(new { error = "Select the designated till." });
        var configuration = HttpContext.RequestServices.GetRequiredService<IConfiguration>();
        var designated = configuration[$"BarOffline:Devices:{request.StationId}"];
        if (string.IsNullOrWhiteSpace(designated) || designated != request.DeviceId)
            return BadRequest(new { error = "This device is not registered as the designated till for this counter." });
        var now = DateTime.UtcNow;
        var duty = await _db.BarDuties.AsNoTracking().Where(d => d.BusinessUnitId == unit &&
            d.StationId == request.StationId && d.EmployeeId == actor.Id && d.AcceptedAt != null &&
            d.FromUtc <= now && (d.ExtendedUntilUtc ?? d.UntilUtc) > now)
            .OrderByDescending(d => d.FromUtc).FirstOrDefaultAsync(ct);
        if (duty == null) return Forbid();
        var role = duty.AssignedRole ?? actor.Role;
        if (role is not (UserRole.WaiterFloorStaff or UserRole.FrontBarBartender or UserRole.BarCashier or UserRole.KitchenChef))
            return Forbid();
        await ConfirmAsync(unit, request.Pin, "BAR_OFFLINE_GRANT", duty.Id, role);
        var expires = (duty.ExtendedUntilUtc ?? duty.UntilUtc);
        if (expires > now.AddHours(8)) expires = now.AddHours(8);
        var signer = new BarOfflineGrantSigner(configuration);
        var grant = new BarOfflineGrant(actor.Id, unit, request.StationId, duty.Id,
            request.DeviceId, role.ToString(), now, expires);
        return Ok(new { grant = signer.Sign(grant), expiresUtc = expires, userId = actor.Id,
            name = actor.FullName, role = role.ToString() });
    }

    [HttpPost("offline-journal/{unit:guid}")]
    [AllowAnonymous]
    [EnableRateLimiting("OfflineJournalRateLimit")]
    public async Task<IActionResult> ReplayJournal(Guid unit, [FromBody] List<BarJournalReplayRequest> entries, CancellationToken ct)
    {
        // Each entry requires a valid server-signed, device-bound grant below.
        if (entries == null || entries.Count is < 1 or > 100) return BadRequest();
        var services = HttpContext.RequestServices;
        var signer = new BarOfflineGrantSigner(services.GetRequiredService<IConfiguration>());
        var db = services.GetRequiredService<MagiqueDbContext>();
        var mediator = services.GetRequiredService<IMediator>();
        var results = new List<object>();
        foreach (var entry in entries)
        {
            if (string.IsNullOrWhiteSpace(entry.Id) || entry.Id.Length != 32 ||
                !entry.Id.All(Uri.IsHexDigit)) return BadRequest(new { error = "Invalid journal ID." });
            if (string.IsNullOrWhiteSpace(entry.Grant)) return Unauthorized();
            BarOfflineGrant grant;
            try { grant = signer.Verify(entry.Grant); }
            catch (UnauthorizedAccessException) { return Unauthorized(); }
            var now = DateTime.UtcNow;
            var designated = services.GetRequiredService<IConfiguration>()[$"BarOffline:Devices:{grant.StationId}"];
            var settingKey = "offline-terminal-" + grant.DeviceId;
            var prepared = await _db.SystemSettings.AnyAsync(s => s.BusinessUnitId == unit &&
                s.Key == settingKey && s.Value == "enabled", ct) &&
                await _db.BarStations.AnyAsync(s => s.Id == grant.StationId && s.BusinessUnitId == unit && s.IsActive, ct);
            if (designated != grant.DeviceId && !prepared) return Forbid();
            if (grant.UnitId != unit || entry.OccurredUtc.Kind != DateTimeKind.Utc ||
                entry.OccurredUtc < grant.IssuedUtc || entry.OccurredUtc > grant.ExpiresUtc ||
                entry.OccurredUtc > now || now > grant.ExpiresUtc.AddHours(24))
                return Forbid();

            // The receipt marker and all business changes commit together,
            // including changes made by handlers that call SaveChanges.
            await using var transaction = await db.Database.BeginTransactionAsync(ct);
            var prior = await _db.BarOfflineSyncRecords.AsNoTracking()
                .SingleOrDefaultAsync(x => x.ClientTransactionId == entry.Id, ct);
            if (prior != null)
            {
                if (prior.BusinessUnitId != unit || prior.DeviceId != grant.DeviceId ||
                    prior.StationId != grant.StationId)
                    return Conflict(new { error = "Journal ID belongs to another till." });
                results.Add(new { entry.Id, status = "AlreadySynced", resultId = prior.ResultEntityId });
                await transaction.CommitAsync(ct);
                continue;
            }
            var actor = await _db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == grant.UserId, ct);
            var duty = await _db.BarDuties.AsNoTracking().SingleOrDefaultAsync(d => d.Id == grant.DutyId, ct);
            if (actor == null || actor.IsLocked || actor.IsBarDutyBlocked || actor.PinResetDue || actor.AccountStatus != AccountStatus.Active ||
                (grant.DutyId == Guid.Empty ? !prepared : duty == null || duty.EmployeeId != actor.Id || duty.BusinessUnitId != unit ||
                duty.StationId != grant.StationId || duty.AcceptedAt == null ||
                duty.FromUtc > entry.OccurredUtc || (duty.ExtendedUntilUtc ?? duty.UntilUtc) < entry.OccurredUtc) ||
                !Enum.TryParse<UserRole>(grant.Role, out var role) || !actor.GetAllAssignedRoles().Contains(role) ||
                (actor.Scope != UserScope.Global && !actor.GetAllBusinessUnitIds().Contains(unit)))
                return Forbid();

            Guid resultId;
            if (entry.Operation is "CashOrder" or "TabOrder" && role is UserRole.WaiterFloorStaff or UserRole.FrontBarBartender)
            {
                if (entry.Items == null || entry.Items.Count == 0) return BadRequest();
                var created = await mediator.Send(new CreateBarOrderCommand(unit, entry.VenueTableId,
                    entry.Label ?? "Offline counter", entry.Operation == "CashOrder" ? "PayFirst" : null, entry.Items, actor.Id), ct);
                if (entry.Operation == "TabOrder" && created.PaymentMode != "OpenTab")
                    return Conflict(new { error = "This table requires payment first." });
                if (role == UserRole.FrontBarBartender && created.Tickets.Any(t => t.BarStationId != grant.StationId))
                    return Conflict(new { error = "Order contains another counter's products." });
                resultId = created.Id;
            }
            else if (entry.Operation == "CashCollect" && role is UserRole.WaiterFloorStaff or UserRole.FrontBarBartender)
            {
                var orderId = await ResolveJournalOrder(unit, grant, entry, ct);
                var bill = await _db.BarOrders.SingleAsync(o => o.Id == orderId && o.BusinessUnitId == unit, ct);
                var amount = entry.Amount ?? 0;
                if (bill.WaiterUserId != actor.Id || bill.Status != BarOrderStatus.Open ||
                    amount <= 0 || amount != decimal.Round(amount, 2) ||
                    amount > bill.TotalAmountTzs - bill.DiscountTzs - bill.PaidAmountTzs - bill.CashInTransitTzs)
                    return Conflict(new { error = "Cash collection requires review." });
                bill.CashInTransitTzs += amount;
                var custody = new BarCashCustody { BusinessUnitId = unit, OrderId = bill.Id,
                    CollectorId = actor.Id, Amount = amount, CollectedAt = entry.OccurredUtc,
                    ClientRequestId = entry.Id };
                _db.BarCashCustodies.Add(custody);
                resultId = custody.Id;
            }
            else if (entry.Operation == "CashSubmit" && role is UserRole.WaiterFloorStaff or UserRole.FrontBarBartender)
            {
                var ids = entry.LineIds ?? new List<Guid>();
                foreach (var reference in entry.LineRefs ?? new List<string>())
                {
                    var lineId = await _db.BarOfflineSyncRecords.Where(r => r.ClientTransactionId == reference &&
                        r.BusinessUnitId == unit && r.DeviceId == grant.DeviceId && r.StationId == grant.StationId &&
                        r.OperationType == "CashCollect").Select(r => r.ResultEntityId).SingleOrDefaultAsync(ct);
                    if (!lineId.HasValue) return Conflict(new { error = "Sync collections first." });
                    ids.Add(lineId.Value);
                }
                var lines = await _db.BarCashCustodies.Where(x => ids.Contains(x.Id) &&
                    x.BusinessUnitId == unit && x.CollectorId == actor.Id).ToListAsync(ct);
                if (lines.Count == 0 || lines.Count != ids.Count ||
                    lines.Any(x => x.BatchId != null || x.ReceivedAt != null)) return Conflict();
                resultId = Guid.NewGuid();
                foreach (var line in lines) { line.BatchId = resultId; line.SubmittedAt = entry.OccurredUtc;
                    line.Status = BarCashCustodyStatus.Submitted; }
            }
            else if (entry.Operation == "CashConfirm" && role == UserRole.BarCashier)
            {
                var batchId = entry.BatchId;
                if (!batchId.HasValue && entry.BatchRef != null)
                    batchId = await _db.BarOfflineSyncRecords.Where(r => r.ClientTransactionId == entry.BatchRef &&
                        r.BusinessUnitId == unit && r.DeviceId == grant.DeviceId && r.StationId == grant.StationId &&
                        r.OperationType == "CashSubmit").Select(r => r.ResultEntityId).SingleOrDefaultAsync(ct);
                if (!batchId.HasValue) return Conflict(new { error = "Sync the handover first." });
                var batch = await _db.BarCashCustodies.Where(x => x.BatchId == batchId &&
                    x.BusinessUnitId == unit).ToListAsync(ct);
                if (batch.Count == 0 || batch.Any(x => x.CollectorId == actor.Id)) return Forbid();
                var orderIds = batch.Select(x => x.OrderId).Distinct().ToList();
                var ownedOrders = await _db.BarOfflineSyncRecords.Where(r => r.BusinessUnitId == unit &&
                    r.DeviceId == grant.DeviceId && r.StationId == grant.StationId &&
                    (r.OperationType == "CashOrder" || r.OperationType == "TabOrder") &&
                    r.ResultEntityId.HasValue && orderIds.Contains(r.ResultEntityId.Value))
                    .Select(r => r.ResultEntityId!.Value).Distinct().CountAsync(ct);
                if (ownedOrders != orderIds.Count) return Forbid();
                await BarCounterRules.ReceiveAsync(_db, unit, batchId.Value, actor.Id,
                    entry.Amount ?? 0, entry.Allocations, ct);
                resultId = batchId.Value;
            }
            else if (entry.Operation == "TicketIssue" && role is UserRole.FrontBarBartender or UserRole.KitchenChef)
            {
                var ticketId = entry.TicketId;
                if (!ticketId.HasValue)
                {
                    var orderId = await ResolveJournalOrder(unit, grant, entry, ct);
                    ticketId = await _db.BarStationTickets.Where(t => t.BarOrderId == orderId &&
                        t.BarStationId == grant.StationId).Select(t => (Guid?)t.Id).SingleOrDefaultAsync(ct);
                }
                if (!ticketId.HasValue || !await _db.BarStationTickets.AnyAsync(t => t.Id == ticketId &&
                    t.BusinessUnitId == unit && t.BarStationId == grant.StationId, ct)) return Forbid();
                var issued = await mediator.Send(new IssueStationTicketCommand(ticketId.Value, actor.Id), ct);
                resultId = issued.Id;
            }
            else return Forbid();

            _db.BarOfflineSyncRecords.Add(new BarOfflineSyncRecord { BusinessUnitId = unit,
                StationId = grant.StationId, DeviceId = grant.DeviceId, ClientTransactionId = entry.Id,
                OperationType = entry.Operation, ResultEntityId = resultId, ClientTimestampUtc = entry.OccurredUtc });
            await _db.SaveChangesAsync(ct);
            await transaction.CommitAsync(ct);
            results.Add(new { entry.Id, status = "Applied", resultId });
        }
        return Ok(new { results });
    }

    private async Task<Guid> ResolveJournalOrder(Guid unit, BarOfflineGrant grant, BarJournalReplayRequest entry, CancellationToken ct)
    {
        if (entry.OrderId.HasValue && await _db.BarOrders.AnyAsync(o => o.Id == entry.OrderId &&
            o.BusinessUnitId == unit && o.Tickets.Any(t => t.BarStationId == grant.StationId), ct))
            return entry.OrderId.Value;
        var record = await _db.BarOfflineSyncRecords.AsNoTracking().SingleOrDefaultAsync(r =>
            r.ClientTransactionId == entry.OrderRef && r.BusinessUnitId == unit &&
            r.StationId == grant.StationId && r.DeviceId == grant.DeviceId &&
            (r.OperationType == "CashOrder" || r.OperationType == "TabOrder"), ct);
        return record?.ResultEntityId ?? throw new InvalidOperationException("Sync the order first.");
    }
}

public record BarOfflineGrantRequest(Guid StationId, string DeviceId, string Pin);
public record BarOfflinePrepareRequest(string DeviceId, string VerifierKey, string Pin);
public record BarJournalReplayRequest(string Id, string Grant, string Operation, DateTime OccurredUtc,
    List<CreateBarOrderItemInput>? Items = null, Guid? VenueTableId = null, string? Label = null,
    Guid? OrderId = null, string? OrderRef = null, decimal? Amount = null, Guid? TicketId = null,
    List<Guid>? LineIds = null, Guid? BatchId = null, Dictionary<Guid, decimal>? Allocations = null,
    List<string>? LineRefs = null, string? BatchRef = null);
