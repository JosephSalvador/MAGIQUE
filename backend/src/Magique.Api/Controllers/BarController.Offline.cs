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
        var settingKey = "offline-terminal-" + request.DeviceId;
        var setting = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == settingKey, ct);
        if (setting == null)
        {
            setting = new SystemSetting { BusinessUnitId = unit, Key = settingKey, Category = "BarOffline" };
            _db.SystemSettings.Add(setting);
        }
        var fingerprint = Convert.ToHexString(SHA256.HashData(key));
        if (setting.Value.Length > 0 && setting.Value != fingerprint &&
            await _db.BarTerminalStockAllocations.AnyAsync(a => a.BusinessUnitId == unit && a.DeviceId == request.DeviceId && a.RemainingUnits > 0, ct))
            return Conflict(new { error = "Sync and release the existing terminal allocation before resetting its identity." });
        setting.Value = fingerprint;
        setting.UpdatedByUserId = GetCurrentUserId();
        setting.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);
        return await BuildOfflineProfiles(unit, request.DeviceId, key, stations, ct);
    }

    [HttpPost("offline-refresh/{unit:guid}")]
    [AllowAnonymous]
    [EnableRateLimiting("OfflineJournalRateLimit")]
    public async Task<IActionResult> RefreshOffline(Guid unit, [FromBody] BarOfflineRefreshRequest request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.DeviceId) || request.DeviceId.Length > 80 ||
            !request.DeviceId.All(c => char.IsAsciiLetterOrDigit(c) || c is '-' or '_') ||
            string.IsNullOrWhiteSpace(request.VerifierKey)) return Unauthorized();
        byte[] key;
        try { key = Convert.FromBase64String(request.VerifierKey); }
        catch (FormatException) { return Unauthorized(); }
        if (key.Length != 32) return Unauthorized();
        var keyHash = Convert.ToHexString(SHA256.HashData(key));
        var settingKey = "offline-terminal-" + request.DeviceId;
        var stored = await _db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.Key == settingKey)
            .Select(s => s.Value).SingleOrDefaultAsync(ct);
        if (stored == null || !CryptographicOperations.FixedTimeEquals(
            System.Text.Encoding.UTF8.GetBytes(stored), System.Text.Encoding.UTF8.GetBytes(keyHash)))
            return Unauthorized();
        var stations = await _db.BarStations.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.IsActive)
            .OrderBy(s => s.Code).ToListAsync(ct);
        if (stations.Count == 0) return BadRequest();
        return await BuildOfflineProfiles(unit, request.DeviceId, key, stations, ct, includeWorkspace: true);
    }

    private async Task<IActionResult> BuildOfflineProfiles(Guid unit, string deviceId, byte[] key,
        List<BarStation> stations, CancellationToken ct, bool includeWorkspace = false)
    {
        var users = await _db.Users.AsNoTracking().Where(u => u.AccountStatus == AccountStatus.Active &&
            !u.IsLocked && !u.IsBarDutyBlocked && !u.PinResetDue && u.PinHash != "" && u.PinSalt != "").ToListAsync(ct);
        var now = DateTime.UtcNow;
        var expires = now.AddDays(7);
        var signer = new BarOfflineGrantSigner(HttpContext.RequestServices.GetRequiredService<IConfiguration>());
        var profiles = new List<object>();
        var cashierWorkspaces = new Dictionary<string, object>();
        var storekeeperWorkspaces = new Dictionary<string, object>();
        foreach (var user in users.Where(u => u.Scope == UserScope.Global || u.GetAllBusinessUnitIds().Contains(unit)))
        {
            var role = user.GetAllAssignedRoles().FirstOrDefault(r => r is UserRole.WaiterFloorStaff or
                UserRole.BarCashier or UserRole.MainStoreManager or UserRole.KitchenChef or UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.GroupBarManager or UserRole.DirectorOfOperations);
            if (!user.GetAllAssignedRoles().Contains(role) || role is not (UserRole.WaiterFloorStaff or
                UserRole.BarCashier or UserRole.MainStoreManager or UserRole.KitchenChef or UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.GroupBarManager or UserRole.DirectorOfOperations)) continue;
            byte[] hash, salt;
            try { hash = Convert.FromBase64String(user.PinHash); salt = Convert.FromBase64String(user.PinSalt); }
            catch (FormatException) { continue; }
            if (hash.Length != 32 || salt.Length != 16) continue;
            var destinations = role == UserRole.KitchenChef
                ? stations.Where(s => s.StationType is BarStationType.Kitchen or BarStationType.Chipsi)
                : stations.Take(1);
            foreach (var destination in destinations)
            {
                var grant = signer.Sign(new BarOfflineGrant(user.Id, unit, destination.Id, Guid.Empty,
                    deviceId, role.ToString(), now, expires));
                profiles.Add(new { userId = user.Id, stationId = destination.Id, employeeCode = user.EmployeeCode,
                    name = user.FullName, initials = user.Initials, email = user.Email, department = user.Department,
                    role = role.ToString(), salt = user.PinSalt,
                    verifier = Convert.ToBase64String(HMACSHA256.HashData(key, hash)), grant, expiresUtc = expires });
            }
            CryptographicOperations.ZeroMemory(hash);
            if (CashierOperator(user)) cashierWorkspaces[user.Id.ToString()] = await BuildCashierWorkspace(unit, user, ct);
            if (StorekeeperOperator(user)) storekeeperWorkspaces[user.Id.ToString()] = await BuildStorekeeperWorkspace(unit, user, ct);
        }
        CryptographicOperations.ZeroMemory(key);
        var workspace = includeWorkspace ? await _mediator.Send(new GetBarWorkspaceQuery(unit), ct) : null;
        if (workspace != null) workspace = workspace with { RecentShifts = new() };
        return Ok(new { stationId = stations[0].Id, profiles, workspace, cashierWorkspaces, storekeeperWorkspaces,
            stockAllocation = await TerminalStockSnapshot(unit, deviceId, ct) });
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
        if (role is not (UserRole.WaiterFloorStaff or UserRole.BarCashier or UserRole.KitchenChef))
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
                s.Key == settingKey && s.Value != "disabled", ct) &&
                await _db.BarStations.AnyAsync(s => s.Id == grant.StationId && s.BusinessUnitId == unit && s.IsActive, ct);
            if (designated != grant.DeviceId && !prepared) return Forbid();
            if (grant.UnitId != unit || entry.OccurredUtc.Kind != DateTimeKind.Utc ||
                entry.OccurredUtc < grant.IssuedUtc || entry.OccurredUtc > grant.ExpiresUtc ||
                entry.OccurredUtc > now || now > grant.ExpiresUtc.AddHours(24))
                return Forbid();

            // The receipt marker and all business changes commit together,
            // including changes made by handlers that call SaveChanges.
            await using var transaction = entry.Operation is "CashierCommand" or "StorekeeperCommand"
                ? await db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable, ct)
                : await db.Database.BeginTransactionAsync(ct);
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
            if (entry.Operation == "CashierCommand" && CashierOperator(actor))
            {
                if (entry.Command == null || entry.Command.Pin != null || entry.Command.RequestId != Guid.ParseExact(entry.Id, "N"))
                    return BadRequest(new { error = "Invalid cashier journal command." });
                if (entry.Command.Operation == "Decide" && role is not (UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.GroupBarManager or UserRole.DirectorOfOperations)) return Forbid();
                if (entry.Command.Operation != "Decide" && role is not (UserRole.BarCashier or UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.GroupBarManager or UserRole.DirectorOfOperations)) return Forbid();
                var command = entry.Command;
                if (entry.LocalOrderRefs != null)
                {
                    var mapped = new Dictionary<Guid, Guid>();
                    foreach (var reference in entry.LocalOrderRefs)
                    {
                        var id = await _db.BarOfflineSyncRecords.Where(r => r.BusinessUnitId == unit && r.DeviceId == grant.DeviceId &&
                            r.ClientTransactionId == reference.Value && (r.OperationType == "TabOrder" || r.OperationType == "CashOrder"))
                            .Select(r => r.ResultEntityId).SingleOrDefaultAsync(ct);
                        if (id == null) return Conflict(new { error = "Sync the locally created bill first." });
                        mapped[reference.Key] = id.Value;
                    }
                    command = command with { OrderIds = command.OrderIds?.Select(id => mapped.GetValueOrDefault(id, id)).ToList(),
                        ResourceId = command.ResourceId.HasValue ? mapped.GetValueOrDefault(command.ResourceId.Value, command.ResourceId.Value) : null };
                }
                var applied = await CashierExecuteCore(unit, command, actor, ct, verifiedOfflineGrant: true, occurredUtc: entry.OccurredUtc);
                if (applied is not OkObjectResult ok) return applied;
                var response = System.Text.Json.JsonSerializer.SerializeToElement(ok.Value);
                if (response.TryGetProperty("requiresReason", out var requiresReason) && requiresReason.ValueKind == System.Text.Json.JsonValueKind.True)
                    return Conflict(new { error = "The recorded submission now requires difference review." });
                resultId = command.RequestId;
            }
            else if (entry.Operation == "StorekeeperCommand" && StorekeeperOperator(actor))
            {
                if (entry.StorekeeperCommand == null || entry.StorekeeperCommand.Pin != null ||
                    entry.StorekeeperCommand.RequestId != Guid.ParseExact(entry.Id, "N"))
                    return BadRequest(new { error = "Invalid storekeeper journal command." });
                if (entry.StorekeeperCommand.Operation == "Decide" &&
                    role is not (UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.GroupBarManager or UserRole.DirectorOfOperations))
                    return Forbid();
                if (entry.StorekeeperCommand.Operation != "Decide" &&
                    role is not (UserRole.MainStoreManager or UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.GroupBarManager or UserRole.DirectorOfOperations))
                    return Forbid();
                var applied = await StorekeeperExecuteCore(unit, entry.StorekeeperCommand, actor, ct,
                    verifiedOfflineGrant: true, occurredUtc: entry.OccurredUtc);
                if (applied is not OkObjectResult) return applied;
                resultId = entry.StorekeeperCommand.RequestId;
            }
            else if ((entry.Operation is "CashOrder" or "TabOrder") && role == UserRole.WaiterFloorStaff)
            {
                if (entry.Items == null || entry.Items.Count == 0) return BadRequest();
                Guid? existingId = null;
                if (entry.OrderId.HasValue || entry.OrderRef != null)
                    existingId = await ResolveJournalOrder(unit, grant, entry, ct);
                var priorTickets = existingId.HasValue
                    ? await _db.BarStationTickets.Where(t => t.BarOrderId == existingId.Value)
                        .Select(t => t.Id).ToListAsync(ct)
                    : new List<Guid>();
                var created = await mediator.Send(new CreateBarOrderCommand(unit, entry.VenueTableId,
                    entry.Label ?? "Offline counter", entry.Operation == "CashOrder" ? "PayFirst" : "OpenTab",
                    entry.Items, actor.Id, existingId, OfflineDeviceId: grant.DeviceId), ct);
                if (entry.Operation == "TabOrder" && created.PaymentMode != "OpenTab")
                    return Conflict(new { error = "This table requires payment first." });
                foreach (var local in entry.LocalTickets ?? new List<BarJournalLocalTicket>())
                {
                    if (local.Id.Length != 32 || !local.Id.All(Uri.IsHexDigit)) return BadRequest();
                    var match = created.Tickets.SingleOrDefault(t => t.BarStationId == local.StationId && !priorTickets.Contains(t.Id));
                    if (match == null) return Conflict(new { error = "Local ticket could not be matched." });
                    _db.BarOfflineSyncRecords.Add(new BarOfflineSyncRecord { BusinessUnitId = unit,
                        StationId = grant.StationId, DeviceId = grant.DeviceId, ClientTransactionId = local.Id,
                        OperationType = "LocalTicket", ResultEntityId = match.Id, ClientTimestampUtc = entry.OccurredUtc });
                }
                resultId = created.Id;
            }
            else if (entry.Operation == "OrderPayment" && role == UserRole.BarCashier)
            {
                var orderId = await ResolveJournalOrder(unit, grant, entry, ct);
                if (entry.PaymentMethod != "Cash" || entry.Amount is null or <= 0 ||
                    !await _db.BarOrders.AnyAsync(o => o.Id == orderId && o.BusinessUnitId == unit, ct))
                    return BadRequest();
                await mediator.Send(new RecordBarOrderPaymentCommand(orderId, entry.Amount.Value,
                    "Cash", null, actor.Id, entry.Id), ct);
                resultId = orderId;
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
            else if (entry.Operation == "TicketPhase" && role == UserRole.KitchenChef)
            {
                var ticketId = await ResolveLocalTicket(unit, grant, entry, ct);
                if (!ticketId.HasValue)
                {
                    var orderId = await ResolveJournalOrder(unit, grant, entry, ct);
                    ticketId = await _db.BarStationTickets.Where(t => t.BarOrderId == orderId &&
                        t.BarStationId == grant.StationId).OrderByDescending(t => t.CreatedAt)
                        .Select(t => (Guid?)t.Id).FirstOrDefaultAsync(ct);
                }
                var ticket = await _db.BarStationTickets.SingleOrDefaultAsync(t => t.Id == ticketId &&
                    t.BusinessUnitId == unit && t.BarStationId == grant.StationId, ct);
                if (ticket == null || ticket.Status != BarTicketStatus.Queued ||
                    entry.Phase is not ("Preparing" or "Ready") ||
                    ticket.PrepPhase != (entry.Phase == "Preparing" ? null : "Preparing")) return Conflict();
                ticket.PrepPhase = entry.Phase;
                resultId = ticket.Id;
            }
            else if (entry.Operation == "TicketIssue" && role == UserRole.KitchenChef)
            {
                var ticketId = await ResolveLocalTicket(unit, grant, entry, ct);
                if (!ticketId.HasValue)
                {
                    var orderId = await ResolveJournalOrder(unit, grant, entry, ct);
                    ticketId = await _db.BarStationTickets.Where(t => t.BarOrderId == orderId &&
                        t.BarStationId == grant.StationId).OrderByDescending(t => t.CreatedAt)
                        .Select(t => (Guid?)t.Id).FirstOrDefaultAsync(ct);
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
            o.BusinessUnitId == unit && (grant.DutyId == Guid.Empty || o.Tickets.Any(t => t.BarStationId == grant.StationId)), ct))
            return entry.OrderId.Value;
        var record = await _db.BarOfflineSyncRecords.AsNoTracking().SingleOrDefaultAsync(r =>
            r.ClientTransactionId == entry.OrderRef && r.BusinessUnitId == unit &&
            (grant.DutyId == Guid.Empty || r.StationId == grant.StationId) && r.DeviceId == grant.DeviceId &&
            (r.OperationType == "CashOrder" || r.OperationType == "TabOrder"), ct);
        return record?.ResultEntityId ?? throw new InvalidOperationException("Sync the order first.");
    }

    private async Task<Guid?> ResolveLocalTicket(Guid unit, BarOfflineGrant grant, BarJournalReplayRequest entry, CancellationToken ct)
    {
        if (entry.TicketId.HasValue) return entry.TicketId;
        if (entry.TicketRef == null) return null;
        return await _db.BarOfflineSyncRecords.Where(r => r.ClientTransactionId == entry.TicketRef &&
            r.BusinessUnitId == unit && r.DeviceId == grant.DeviceId && r.OperationType == "LocalTicket")
            .Select(r => r.ResultEntityId).SingleOrDefaultAsync(ct);
    }
}

public record BarOfflineGrantRequest(Guid StationId, string DeviceId, string Pin);
public record BarOfflinePrepareRequest(string DeviceId, string VerifierKey, string Pin);
public record BarOfflineRefreshRequest(string DeviceId, string VerifierKey);
public record BarJournalLocalTicket(string Id, Guid StationId);
public record BarJournalReplayRequest(string Id, string Grant, string Operation, DateTime OccurredUtc,
    List<CreateBarOrderItemInput>? Items = null, Guid? VenueTableId = null, string? Label = null,
    Guid? OrderId = null, string? OrderRef = null, decimal? Amount = null, Guid? TicketId = null,
    List<Guid>? LineIds = null, Guid? BatchId = null, Dictionary<Guid, decimal>? Allocations = null,
    List<string>? LineRefs = null, string? BatchRef = null, string? PaymentMethod = null, string? Phase = null,
    List<BarJournalLocalTicket>? LocalTickets = null, string? TicketRef = null,
    BarController.CashierCommand? Command = null, Dictionary<Guid, string>? LocalOrderRefs = null,
    BarController.StorekeeperCommand? StorekeeperCommand = null);
