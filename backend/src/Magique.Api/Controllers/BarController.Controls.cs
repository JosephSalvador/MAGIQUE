using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    private async Task<Guid?> ScopeAsync(Guid? requested, bool allowGroup = false)
    {
        var actor = await _db.Users.AsNoTracking().SingleAsync(x => x.Id == GetCurrentUserId());
        if (actor.AccountStatus != AccountStatus.Active || actor.IsLocked)
            throw new UnauthorizedAccessException("Inactive account.");
        var isGlobal = actor.Scope == UserScope.Global;
        if (isGlobal && (allowGroup || requested.HasValue)) return requested;
        var ids = actor.GetAllBusinessUnitIds();
        if (!requested.HasValue && isGlobal) return actor.BusinessUnitId;
        var selected = requested ?? actor.BusinessUnitId ?? ids.FirstOrDefault();
        if (selected == Guid.Empty || !ids.Contains(selected)) throw new UnauthorizedAccessException("Venue access denied.");
        return selected;
    }

    private async Task<EmployeeUser> Staff(Guid unit)
    {
        var actor = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == GetCurrentUserId());
        var isGlobal = actor.Scope == UserScope.Global;
        if (actor.IsLocked || actor.AccountStatus != AccountStatus.Active || unit == Guid.Empty ||
            (!isGlobal && !actor.GetAllBusinessUnitIds().Contains(unit)))
            throw new UnauthorizedAccessException("Venue access denied.");
        return actor;
    }

    private async Task RequireDuty(Guid unit, Guid? station = null)
    {
        var actor = await Staff(unit);
        var roles = actor.GetAllAssignedRoles();
        if (!roles.Any(r => r is UserRole.BarSupervisor or UserRole.BarOperationsManager or UserRole.ExecutiveOwner
            or UserRole.GroupBarManager or UserRole.DirectorOfOperations or UserRole.ManagingDirector) &&
            roles.Any(r => r is UserRole.FrontBarBartender or UserRole.BarCashier or UserRole.WaiterFloorStaff or UserRole.KitchenChef))
        {
            var now = DateTime.UtcNow;
            if (!await _db.BarDuties.AnyAsync(d => d.EmployeeId == actor.Id && d.BusinessUnitId == unit &&
                (!station.HasValue || d.StationId == station.Value) && d.AcceptedAt != null && d.FromUtc <= now &&
                (d.ExtendedUntilUtc ?? d.UntilUtc) > now))
                throw new InvalidOperationException("Hakuna zamu hai hapa. Kubali zamu au wasiliana na meneja. / Active shift required.");
        }
        if (actor.IsBarDutyBlocked)
        {
            var reasonText = string.IsNullOrWhiteSpace(actor.BarDutyBlockReason)
                ? string.Empty
                : $" ({actor.BarDutyBlockReason})";
            throw new InvalidOperationException(
                $"Umezuiwa kufanya zamu na Meneja{reasonText}. / You are currently set OFF DUTY by your Manager{reasonText}.");
        }
    }

    [HttpGet("controls/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> Controls(Guid unit)
    {
        var actor = await Staff(unit);
        var roles = actor.GetAllAssignedRoles();
        var manage = roles.Any(r => r is UserRole.BarOperationsManager or UserRole.ManagingDirector
            or UserRole.ExecutiveOwner or UserRole.DirectorOfOperations or UserRole.GroupBarManager);
        var cashier = roles.Contains(UserRole.BarCashier);
        var collect = roles.Contains(UserRole.WaiterFloorStaff) || roles.Contains(UserRole.FrontBarBartender);
        var now = DateTime.UtcNow;
        var todayUtc = now.Date;

        var duties = await _db.BarDuties.AsNoTracking().Where(d => d.BusinessUnitId == unit &&
            d.EmployeeId == actor.Id && (d.ExtendedUntilUtc ?? d.UntilUtc) > now)
            .OrderBy(d => d.FromUtc).ToListAsync();

        var activeIds = manage ? await _db.BarDuties.AsNoTracking().Where(d => d.BusinessUnitId == unit &&
            d.AcceptedAt != null && d.FromUtc <= now && (d.ExtendedUntilUtc ?? d.UntilUtc) > now)
            .Select(d => d.EmployeeId).Distinct().ToListAsync() : new List<Guid>();
        var staff = manage ? (await _db.Users.AsNoTracking().Where(x => x.AccountStatus == AccountStatus.Active &&
            !x.IsLocked && x.Id != actor.Id && (x.BusinessUnitId == unit || x.AdditionalBusinessUnitIdsCsv != null)).ToListAsync())
            .Where(x => x.GetAllBusinessUnitIds().Contains(unit))
            .OrderBy(x => x.FullName)
            .Select(x => new
            {
                x.Id,
                x.FullName,
                x.EmployeeCode,
                role = x.Role.ToString(),
                isOnDuty = !x.IsBarDutyBlocked && activeIds.Contains(x.Id),
                hasShift = activeIds.Contains(x.Id),
                blockReason = x.BarDutyBlockReason
            }).ToList() : null;

        var bills = collect ? await _db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit &&
            o.WaiterUserId == actor.Id && o.Status == BarOrderStatus.Open &&
            o.TotalAmountTzs > o.DiscountTzs + o.PaidAmountTzs + o.CashInTransitTzs)
            .Select(o => new { o.Id, OrderNumber = o.ReceiptNumber ?? o.OrderNumber, o.TableOrTabLabel,
                amount = o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs - o.CashInTransitTzs }).ToListAsync() : null;

        var held = await (from line in _db.BarCashCustodies.AsNoTracking()
            join bill in _db.BarOrders on line.OrderId equals bill.Id
            where line.BusinessUnitId == unit && line.Received < line.Amount && line.Status != BarCashCustodyStatus.Reversed &&
                (manage || line.CollectorId == actor.Id || (cashier && line.BatchId != null))
            select new { line.Id, line.BatchId, OrderNumber = bill.ReceiptNumber ?? bill.OrderNumber, bill.WaiterName, line.CollectedAt,
                line.PaymentMethod, line.ReferenceCode, status = line.Status.ToString(),
                mine = line.CollectorId == actor.Id, disputed = line.ReceivedAt != null,
                amount = line.Amount - line.Received }).ToListAsync();

        // Waiter personal dashboard summary (Section 3: Mauzo yangu, Pesa nilizonazo, Nimekabidhi, Bili wazi)
        var cfg = await BarCounterRules.GetOrDefaultProtectionConfigAsync(_db, unit, HttpContext.RequestAborted);
        var myTodayOrders = collect
            ? await _db.BarOrders.AsNoTracking()
                .Where(o => o.BusinessUnitId == unit && o.WaiterUserId == actor.Id &&
                            o.Status != BarOrderStatus.Voided && o.CreatedAt >= todayUtc)
                .ToListAsync()
            : new List<BarOrder>();
        var myCustodiesToday = collect
            ? await _db.BarCashCustodies.AsNoTracking()
                .Where(c => c.BusinessUnitId == unit && c.CollectorId == actor.Id &&
                            c.Status != BarCashCustodyStatus.Reversed && c.CollectedAt >= todayUtc)
                .ToListAsync()
            : new List<BarCashCustody>();

        var mySalesTzs = myTodayOrders.Sum(o => Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs));
        var cashInHandTzs = held.Where(h => h.mine && !h.disputed).Sum(h => h.amount);
        var cashHandedOverTzs = myCustodiesToday.Sum(c => c.Received);
        var openBillsTzs = bills?.Sum(b => b.amount) ?? 0m;
        var cashHoldBlocked = cashInHandTzs >= cfg.MaxCashHoldTzs;

        var waiterSummary = collect ? new
        {
            staffName = actor.FullName,
            mySalesTzs,
            cashInHandTzs,
            cashHandedOverTzs,
            openBillsTzs,
            maxCashHoldTzs = cfg.MaxCashHoldTzs,
            cashHoldBlocked
        } : null;

        var creditOrders = manage || roles.Contains(UserRole.BarSupervisor)
            ? await _db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit &&
                o.Tickets.Any(t => t.RequiresCreditApproval && t.Status == BarTicketStatus.AwaitingPayment))
                .Select(o => new { o.Id, OrderNumber = o.ReceiptNumber ?? o.OrderNumber, o.BarGuestProfileId }).ToListAsync()
            : null;
        return Ok(new
        {
            manage,
            cashier,
            collect,
            onDuty = !actor.IsBarDutyBlocked,
            blockReason = actor.BarDutyBlockReason,
            staff,
            duties,
            bills,
            held,
            waiterSummary,
            creditOrders
        });
    }

    [HttpPost("controls/{unit:guid}/{actionName}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> Control(Guid unit, string actionName, [FromBody] BarControlRequest input,
        CancellationToken ct)
    {
        var actor = await Staff(unit);
        var now = DateTime.UtcNow;
        var id = input.Id;
        if (actionName == "approve-credit")
            return await ApproveCredit(id, new ApproveBarCreditRequest(input.Pin, input.Amount, input.Reason ?? ""), ct);
        if (actionName is "toggle-duty" or "bulk-assign" or "bulk-duty")
            await ConfirmAsync(unit, input.Pin, "BAR_DUTY_CHANGE", unit, UserRole.BarOperationsManager,
                UserRole.ManagingDirector, UserRole.ExecutiveOwner, UserRole.DirectorOfOperations, UserRole.GroupBarManager);
        if (actionName == "toggle-duty")
        {
            var callerRoles = actor.GetAllAssignedRoles();
            if (!callerRoles.Any(r => r is UserRole.BarOperationsManager or UserRole.ManagingDirector
                or UserRole.ExecutiveOwner or UserRole.DirectorOfOperations or UserRole.GroupBarManager))
            {
                return Forbid();
            }
            var targetId = input.EmployeeId ?? id;
            var target = await _db.Users.SingleOrDefaultAsync(x => x.Id == targetId, ct);
            if (target == null || target.Id == actor.Id || !target.GetAllBusinessUnitIds().Contains(unit))
                return BadRequest(new { error = "Staff member not found in this venue." });

            bool nextOnDuty = input.IsOnDuty ?? target.IsBarDutyBlocked;
            target.IsBarDutyBlocked = !nextOnDuty;
            target.BarDutyBlockReason = target.IsBarDutyBlocked ? input.Reason?.Trim() : null;
            target.UpdatedAt = now;
            await _db.SaveChangesAsync(ct);

            return Ok(new { success = true, employeeId = target.Id, isOnDuty = nextOnDuty });
        }
        if (actionName is "bulk-assign" or "bulk-duty")
        {
            var callerRoles = actor.GetAllAssignedRoles();
            if (!callerRoles.Any(r => r is UserRole.BarOperationsManager or UserRole.ManagingDirector
                or UserRole.ExecutiveOwner or UserRole.DirectorOfOperations or UserRole.GroupBarManager))
            {
                return Forbid();
            }

            var targetIds = (input.EmployeeIds ?? new List<Guid>()).Where(g => g != Guid.Empty && g != actor.Id).Distinct().ToList();
            if (targetIds.Count == 0)
                return BadRequest(new { error = "Select at least one staff member." });

            var targets = (await _db.Users
                .Where(u => targetIds.Contains(u.Id) && u.AccountStatus == AccountStatus.Active && !u.IsLocked)
                .ToListAsync(ct))
                .Where(u => u.GetAllBusinessUnitIds().Contains(unit))
                .ToList();

            if (targets.Count == 0)
                return BadRequest(new { error = "No valid staff members found for this venue." });

            if (actionName == "bulk-duty")
            {
                bool nextOnDuty = input.IsOnDuty ?? true;
                foreach (var target in targets)
                {
                    target.IsBarDutyBlocked = !nextOnDuty;
                    target.BarDutyBlockReason = target.IsBarDutyBlocked
                        ? (string.IsNullOrWhiteSpace(input.Reason) ? "Amezuiwa na Meneja / Blocked by Manager" : input.Reason.Trim())
                        : null;
                    target.UpdatedAt = now;
                }
                await _db.SaveChangesAsync(ct);
                return Ok(new { success = true, updatedCount = targets.Count, isOnDuty = nextOnDuty });
            }

            // bulk-assign: 1-click Morning / Evening / Night shift for multiple staff at once
            Guid stationId = id;
            if (stationId == Guid.Empty || !await _db.BarStations.AnyAsync(s => s.Id == stationId && s.BusinessUnitId == unit && s.IsActive, ct))
            {
                stationId = await _db.BarStations.AsNoTracking()
                    .Where(s => s.BusinessUnitId == unit && s.IsActive)
                    .OrderBy(s => s.Name)
                    .Select(s => s.Id)
                    .FirstOrDefaultAsync(ct);
            }
            if (stationId == Guid.Empty)
                return BadRequest(new { error = "No active bar counter configured for this venue." });

            var shiftType = Enum.TryParse<BarShiftScheduleType>(input.ShiftType, true, out var parsedType)
                ? parsedType
                : BarShiftScheduleType.Evening;
            var durationHours = Math.Clamp(input.Hours > 0 ? input.Hours : 8, 1, 16);
            var start = input.StartUtc?.ToUniversalTime() ?? now;
            var shiftReason = string.IsNullOrWhiteSpace(input.Reason) ? $"{shiftType} shift ({durationHours}h)" : input.Reason.Trim();

            foreach (var target in targets)
            {
                target.IsBarDutyBlocked = false;
                target.BarDutyBlockReason = null;
                target.UpdatedAt = now;
                _db.BarDuties.Add(new BarDuty
                {
                    BusinessUnitId = unit,
                    StationId = stationId,
                    EmployeeId = target.Id,
                    ManagerId = actor.Id,
                    ShiftType = shiftType,
                    IsEmergency = shiftType == BarShiftScheduleType.Emergency,
                    AssignedRole = target.Role,
                    Reason = shiftReason,
                    FromUtc = start,
                    UntilUtc = start.AddHours(durationHours),
                    AcceptedAt = now
                });
            }
            await _db.SaveChangesAsync(ct);
            return Ok(new { success = true, updatedCount = targets.Count, shiftType = shiftType.ToString() });
        }
        if (actionName is "assign" or "policy" or "extend")
        {
            if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length > 500)
                return BadRequest(new { error = "Give a mandatory reason." });

            await ConfirmAsync(unit, input.Pin, "BAR_" + actionName.ToUpperInvariant(), id,
                UserRole.BarOperationsManager, UserRole.ManagingDirector,
                UserRole.ExecutiveOwner, UserRole.DirectorOfOperations, UserRole.GroupBarManager);

            if (actionName == "assign")
            {
                if (!await _db.BarStations.AnyAsync(x => x.Id == id && x.BusinessUnitId == unit && x.IsActive, ct))
                    return BadRequest(new { error = "Select a valid active counter." });
                var staff = await _db.Users.AsNoTracking().SingleOrDefaultAsync(x => x.Id == input.EmployeeId, ct);
                var start = input.StartUtc?.ToUniversalTime() ?? now;
                if (staff == null || staff.Id == actor.Id || !staff.GetAllBusinessUnitIds().Contains(unit) ||
                    staff.IsLocked || staff.AccountStatus != AccountStatus.Active || input.Hours is < 1 or > 16 ||
                    start < now.AddMinutes(-1)) return BadRequest(new { error = "Check employee and duration." });

                var shiftType = Enum.TryParse<BarShiftScheduleType>(input.ShiftType, true, out var parsedType)
                    ? parsedType
                    : (input.IsEmergency ? BarShiftScheduleType.Emergency : BarShiftScheduleType.Evening);
                var isEmergency = input.IsEmergency || shiftType == BarShiftScheduleType.Emergency;

                _db.BarDuties.Add(new BarDuty
                {
                    BusinessUnitId = unit,
                    StationId = id,
                    EmployeeId = staff.Id,
                    ManagerId = actor.Id,
                    ShiftType = shiftType,
                    IsEmergency = isEmergency,
                    AssignedRole = staff.Role,
                    Reason = input.Reason.Trim(),
                    FromUtc = start,
                    UntilUtc = start.AddHours(input.Hours)
                });

                if (isEmergency)
                {
                    var groupManagers = await _db.Users.AsNoTracking()
                        .Where(u => u.AccountStatus == AccountStatus.Active && !u.IsLocked &&
                                    (u.Role == UserRole.GroupBarManager || u.Role == UserRole.DirectorOfOperations))
                        .ToListAsync(ct);
                    foreach (var gm in groupManagers.Where(g => g.Scope == UserScope.Global || g.GetAllBusinessUnitIds().Contains(unit)))
                    {
                        _db.Notifications.Add(new Notification
                        {
                            RecipientUserId = gm.Id,
                            BusinessUnitId = unit,
                            Type = "BAR_EMERGENCY_SHIFT",
                            Severity = NotificationSeverity.Warning,
                            Title = "Emergency shift assignment / Zamu ya dharura",
                            Message = $"{actor.FullName} assigned {staff.FullName} for {input.Hours}h. Reason: {input.Reason.Trim()}",
                            TargetModule = AppModule.BarInventory,
                            CreatedAt = now
                        });
                    }
                }
            }
            else if (actionName == "extend")
            {
                var duty = await _db.BarDuties.SingleOrDefaultAsync(d => d.Id == id && d.BusinessUnitId == unit, ct);
                if (duty == null || input.Hours is < 1 or > 8)
                    return BadRequest(new { error = "Check shift duty and extension hours (1-8)." });
                if (duty.EmployeeId == actor.Id)
                    return Forbid();
                var baseUntil = duty.ExtendedUntilUtc ?? duty.UntilUtc;
                duty.ExtendedUntilUtc = baseUntil.AddHours(input.Hours);
                duty.ExtendedByManagerId = actor.Id;
                duty.ExtensionReason = input.Reason.Trim();
            }
            else
            {
                var scope = Enum.TryParse<BarPolicyScope>(input.Scope, true, out var parsedScope)
                    ? parsedScope
                    : (input.Hours == 0 ? BarPolicyScope.CounterPermanent : BarPolicyScope.CounterTemporary);

                if (scope == BarPolicyScope.GroupMandatory &&
                    !actor.GetAllAssignedRoles().Any(r => r is UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.DirectorOfOperations or UserRole.GroupBarManager))
                {
                    return Forbid();
                }

                if (scope is BarPolicyScope.CounterTemporary or BarPolicyScope.CounterPermanent &&
                    !await _db.BarStations.AnyAsync(x => x.Id == id && x.BusinessUnitId == unit && x.IsActive, ct))
                    return BadRequest(new { error = "Select a valid active counter." });

                if (input.Mode is not ("PayFirst" or "OpenTab" or "DepositFirst" or "AuthorizedCreditOnly") || input.Hours is < 0 or > 168)
                    return BadRequest(new { error = "Check counter policy mode and duration." });
                if (input.Mode == "DepositFirst" && input.DepositMinPercent is <= 0 or > 100)
                    return BadRequest(new { error = "Deposit percentage must be greater than zero and at most 100." });

                _db.BarCounterPolicies.Add(new BarCounterPolicy
                {
                    BusinessUnitId = unit,
                    StationId = id,
                    ManagerId = actor.Id,
                    Scope = scope,
                    Mode = input.Mode,
                    Preset = input.Preset,
                    DepositMinPercent = input.DepositMinPercent,
                    Reason = input.Reason.Trim(),
                    FromUtc = now,
                    UntilUtc = input.Hours == 0 ? null : now.AddHours(input.Hours)
                });

                // Immediate notification to affected venue staff
                var venueStaff = await _db.Users.AsNoTracking()
                    .Where(u => u.AccountStatus == AccountStatus.Active && !u.IsLocked && u.Id != actor.Id &&
                                (u.BusinessUnitId == unit || u.AdditionalBusinessUnitIdsCsv != null))
                    .ToListAsync(ct);
                foreach (var member in venueStaff.Where(m => m.GetAllBusinessUnitIds().Contains(unit)))
                {
                    _db.Notifications.Add(new Notification
                    {
                        RecipientUserId = member.Id,
                        BusinessUnitId = unit,
                        Type = "BAR_POLICY_CHANGED",
                        Severity = NotificationSeverity.Info,
                        Title = "Utaratibu wa malipo umebadilika / Payment policy updated",
                        Message = $"Counter policy set to {input.Mode} ({(input.Hours == 0 ? "Until changed" : $"{input.Hours}h")}). Reason: {input.Reason.Trim()}",
                        TargetModule = AppModule.BarInventory,
                        CreatedAt = now
                    });
                }
            }
        }
        else if (actionName == "accept")
        {
            var duty = await _db.BarDuties.SingleOrDefaultAsync(x => x.Id == id && x.BusinessUnitId == unit &&
                x.EmployeeId == actor.Id && x.AcceptedAt == null && x.FromUtc <= now && (x.ExtendedUntilUtc ?? x.UntilUtc) > now, ct);
            if (duty == null) return Conflict(new { error = "Check your shift time." });
            await ConfirmAsync(unit, input.Pin, "BAR_DUTY_ACCEPT", id, actor.Role);
            duty.AcceptedAt = now;
        }
        else
        {
            await RequireDuty(unit);
            if (actionName == "receive")
            {
                await ConfirmAsync(unit, input.Pin, "BAR_CASH_RECEIVE", id, UserRole.BarCashier, UserRole.BarOperationsManager);
                await BarCounterRules.ReceiveAsync(_db, unit, id, actor.Id, input.Amount, input.Allocations, ct);
                return Ok(new { success = true });
            }
            if (actionName is not ("collect" or "submit")) return NotFound();
            await ConfirmAsync(unit, input.Pin, "BAR_CASH_" + actionName.ToUpperInvariant(), id,
                UserRole.WaiterFloorStaff, UserRole.FrontBarBartender);
            if (actionName == "collect")
            {
                var method = string.IsNullOrWhiteSpace(input.PaymentMethod) ? "Cash" : input.PaymentMethod.Trim();
                var isCash = string.Equals(method, "Cash", StringComparison.OrdinalIgnoreCase);

                if (isCash)
                {
                    var cfg = await BarCounterRules.GetOrDefaultProtectionConfigAsync(_db, unit, ct);
                    var currentlyHeld = await _db.BarCashCustodies.AsNoTracking()
                        .Where(c => c.BusinessUnitId == unit && c.CollectorId == actor.Id &&
                                    c.ReceivedAt == null && c.Status != BarCashCustodyStatus.Reversed)
                        .SumAsync(c => c.Amount - c.Received, ct);
                    if (currentlyHeld + input.Amount > cfg.MaxCashHoldTzs)
                    {
                        return Conflict(new
                        {
                            error = $"Umeshikilia TZS {currentlyHeld:N0}. Kabidhi pesa kwa keshia kwanza kabla ya kupokea nyingine / Cash holding limit (TZS {cfg.MaxCashHoldTzs:N0}) reached. Hand over cash to cashier first."
                        });
                    }
                }

                if (!string.IsNullOrWhiteSpace(input.ClientRequestId) &&
                    await _db.BarCashCustodies.AnyAsync(c => c.ClientRequestId == input.ClientRequestId, ct))
                {
                    return Ok(new { success = true, duplicateIgnored = true });
                }

                var bill = await _db.BarOrders.SingleOrDefaultAsync(o => o.Id == id && o.BusinessUnitId == unit &&
                    o.WaiterUserId == actor.Id && o.Status == BarOrderStatus.Open, ct);
                if (bill == null || input.Amount <= 0 || input.Amount != decimal.Round(input.Amount, 2) ||
                    input.Amount > bill.TotalAmountTzs - bill.DiscountTzs - bill.PaidAmountTzs - bill.CashInTransitTzs)
                    return Conflict(new { error = "Refresh and check the bill balance." });
                bill.CashInTransitTzs += input.Amount;
                _db.BarCashCustodies.Add(new BarCashCustody
                {
                    BusinessUnitId = unit,
                    OrderId = id,
                    CollectorId = actor.Id,
                    Amount = input.Amount,
                    PaymentMethod = method,
                    ReferenceCode = input.ReferenceCode?.Trim(),
                    Status = BarCashCustodyStatus.Collected,
                    ClientRequestId = input.ClientRequestId?.Trim()
                });
            }
            else
            {
                if (input.Lines == null || input.Lines.Count == 0) return BadRequest();
                var lines = await _db.BarCashCustodies.Where(x => x.CollectorId == actor.Id &&
                    x.BusinessUnitId == unit && x.BatchId == null && x.Status == BarCashCustodyStatus.Collected &&
                    input.Lines.Contains(x.Id)).ToListAsync(ct);
                if (lines.Count != input.Lines.Count) return Conflict(new { error = "Refresh the handover." });
                var batch = Guid.NewGuid();
                foreach (var line in lines)
                {
                    line.BatchId = batch;
                    line.SubmittedAt = now;
                    line.Status = BarCashCustodyStatus.Submitted;
                }
            }
        }
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true });
    }
}

public record BarControlRequest(
    Guid Id,
    string Pin,
    decimal Amount = 0,
    Guid? EmployeeId = null,
    string? Reason = null,
    int Hours = 8,
    string? Mode = null,
    DateTime? StartUtc = null,
    List<Guid>? Lines = null,
    Dictionary<Guid, decimal>? Allocations = null,
    string? ShiftType = null,
    bool IsEmergency = false,
    string? Scope = null,
    string? Preset = null,
    decimal? DepositMinPercent = null,
    string? PaymentMethod = null,
    string? ReferenceCode = null,
    string? ClientRequestId = null,
    bool? IsOnDuty = null,
    List<Guid>? EmployeeIds = null
);
