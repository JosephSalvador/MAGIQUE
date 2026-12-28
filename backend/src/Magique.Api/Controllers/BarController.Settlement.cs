using System.Text.Json;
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
    public record BulkSettlementRequest(Guid RequestId, Guid StaffId, decimal Cash, decimal Mobile,
        decimal Credit, string? DebtorName, string? Reference, string Pin, string? MobileMethod = null);
    public record CreditPaymentRequest(Guid CreditId, decimal Amount, string Method, string? Reference, string Pin, Guid RequestId);

    private Task<Dictionary<Guid, BarDebtorCredit>> Credits(Guid unit, CancellationToken ct) =>
        BarDebtorCredits.LoadAsync(_db, unit, ct);

    [HttpPost("controls/{unit:guid}/debtor-ledger")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> DebtorLedger(Guid unit, CancellationToken ct)
    {
        var actor = await Staff(unit);
        if (!actor.GetAllAssignedRoles().Any(r => r is UserRole.BarCashier or UserRole.BarOperationsManager or
            UserRole.BarSupervisor or UserRole.ManagingDirector or UserRole.ExecutiveOwner)) return Forbid();
        var credits = await Credits(unit, ct);
        return Ok(new { credits = credits.Select(c => new { id = c.Key, c.Value.OrderId, c.Value.Name,
            c.Value.Original, c.Value.Remaining, c.Value.CreatedAt }).Where(c => c.Remaining > 0) });
    }

    [HttpPost("controls/{unit:guid}/bulk-settlement")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> BulkSettlement(Guid unit, [FromBody] BulkSettlementRequest input, CancellationToken ct)
    {
        await RequireDuty(unit);
        await ConfirmAsync(unit, input.Pin, "BAR_WAITER_SETTLEMENT", input.RequestId,
            UserRole.BarCashier, UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner);
        if (input.Credit > 0) return Conflict(new { error = "Select signed bills and submit a manager approval request in the cashier workspace." });
        decimal total = input.Cash + input.Mobile + input.Credit;
        if (input.RequestId == Guid.Empty || input.StaffId == Guid.Empty || total <= 0 ||
            new[] { input.Cash, input.Mobile, input.Credit }.Any(x => x < 0 || decimal.Round(x, 2) != x) ||
            (input.Mobile > 0 && (input.MobileMethod is not ("M-Pesa" or "Mixx by Yas" or "Airtel Money"))) ||
            (input.Credit > 0 && (string.IsNullOrWhiteSpace(input.DebtorName) || input.DebtorName.Trim().Length > 150)))
            return BadRequest(new { error = "Check amounts, debtor name and mobile reference." });
        var db = (DbContext)_db;
        await using var tx = await db.Database.BeginTransactionAsync(ct);
        if (db.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
        {
            long key = BitConverter.ToInt64(unit.ToByteArray(), 0);
            await db.Database.ExecuteSqlInterpolatedAsync($"SELECT pg_advisory_xact_lock({key})", ct);
        }
        string marker = "bar.settlement." + input.RequestId;
        var previous = await _db.SystemSettings.AsNoTracking().SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == marker, ct);
        if (previous != null) return Ok(new { success = true, receipt = JsonSerializer.Deserialize<JsonElement>(previous.Value) });
        if (db.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
            await db.Database.ExecuteSqlInterpolatedAsync($"SELECT 1 FROM hospitality.bar_orders WHERE \"BusinessUnitId\" = {unit} AND \"Status\" = 'Open' FOR UPDATE", ct);
        var credits = await Credits(unit, ct);
        var signed = await SignedBills(unit, ct);
        var orders = await _db.BarOrders.Include(o => o.Items).Include(o => o.Tickets).Include(o => o.Payments)
            .Where(o => o.BusinessUnitId == unit && o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid)
            .OrderBy(o => o.CreatedAt).ThenBy(o => o.Id).ToListAsync(ct);
        var eligible = orders.Where(o => (signed.TryGetValue(o.Id, out var s) ? s.StaffId : o.WaiterUserId) == input.StaffId)
            .Select(o => (Order: o, Due: Math.Max(0, Collectable(o) - credits.Values.Where(c => c.OrderId == o.Id).Sum(c => c.Remaining))))
            .Where(x => x.Due > 0).ToList();
        if (total > eligible.Sum(x => x.Due)) return Conflict(new { error = "Amount exceeds staff balance. Refresh and retry." });
        var before = eligible.Sum(x => x.Due);
        var staffName = await _db.Users.Where(u => u.Id == input.StaffId).Select(u => u.FullName).SingleAsync(ct);
        var cashierName = await _db.Users.Where(u => u.Id == GetCurrentUserId()).Select(u => u.FullName).SingleAsync(ct);
        decimal cash = input.Cash, mobile = input.Mobile, credit = input.Credit;
        int n = 0;
        string? mobileReference = input.Reference;
        foreach (var entry in eligible)
        {
            if (cash + mobile + credit == 0) break;
            var id = entry.Order.Id;
            decimal room = entry.Due;
            decimal c = Math.Min(cash, room); cash -= c; room -= c;
            decimal m = Math.Min(mobile, room); mobile -= m; room -= m;
            decimal k = Math.Min(credit, room); credit -= k;
            if (k > 0 && entry.Order.PaymentMode != BarPaymentMode.OpenTab)
                return Conflict(new { error = "Signed credit requires an open-tab order." });
            string refId = input.RequestId.ToString("N") + "-" + (++n);
            if (c > 0) await _mediator.Send(new RecordBarOrderPaymentCommand(id, c, "Cash", null, GetCurrentUserId(), refId + "-c"), ct);
            if (m > 0) await _mediator.Send(new RecordBarOrderPaymentCommand(id, m, input.MobileMethod!, mobileReference, GetCurrentUserId(), refId + "-m"), ct);
            if (m > 0) mobileReference = null;
            if (k > 0)
            {
                var value = new BarDebtorCredit(id, input.DebtorName!.Trim(), k, k, DateTime.UtcNow);
                _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarDebtorCredit",
                    Key = Guid.NewGuid().ToString(), Value = JsonSerializer.Serialize(value), UpdatedByUserId = GetCurrentUserId() });
                if (entry.Order.PaidAmountTzs + k + credits.Values.Where(c => c.OrderId == id).Sum(c => c.Remaining) >=
                    entry.Order.TotalAmountTzs - entry.Order.DiscountTzs && entry.Order.Tickets.All(t => t.Status is BarTicketStatus.Issued or BarTicketStatus.Voided))
                {
                    entry.Order.Status = BarOrderStatus.Completed;
                    if (entry.Order.VenueTableId.HasValue && !await _db.BarOrders.AnyAsync(o => o.Id != id && o.VenueTableId == entry.Order.VenueTableId && o.Status == BarOrderStatus.Open, ct))
                    {
                        var table = await _db.VenueTables.SingleAsync(t => t.Id == entry.Order.VenueTableId, ct);
                        table.LockedByUserId = null; table.LockedByName = null; table.LockedUntilUtc = null;
                    }
                }
            }
        }
        var receipt = new { reference = input.RequestId, staff = staffName, cashier = cashierName, before,
            cash = input.Cash, mobile = input.Mobile, method = input.MobileMethod, credit = input.Credit,
            debtor = input.DebtorName, remaining = before - total, time = DateTime.UtcNow };
        _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarSettlement",
            Key = marker, Value = JsonSerializer.Serialize(receipt), UpdatedByUserId = GetCurrentUserId() });
        await _db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return Ok(new { success = true, receipt });
    }

    [HttpPost("controls/{unit:guid}/credit-payment")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> CreditPayment(Guid unit, [FromBody] CreditPaymentRequest input, CancellationToken ct)
    {
        await RequireDuty(unit);
        await ConfirmAsync(unit, input.Pin, "BAR_DEBTOR_PAYMENT", input.CreditId,
            UserRole.BarCashier, UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner);
        if (input.RequestId == Guid.Empty || input.Amount <= 0 || decimal.Round(input.Amount, 2) != input.Amount ||
            input.Method is not ("Cash" or "M-Pesa" or "Mixx by Yas" or "Airtel Money" or "Card") ||
            input.Reference?.Length > 120) return BadRequest();
        var db = (DbContext)_db;
        await using var tx = await db.Database.BeginTransactionAsync(ct);
        if (db.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
        {
            long key = BitConverter.ToInt64(unit.ToByteArray(), 0);
            await db.Database.ExecuteSqlInterpolatedAsync($"SELECT pg_advisory_xact_lock({key})", ct);
        }
        string marker = "bar.credit-payment." + input.RequestId;
        if (await _db.SystemSettings.AnyAsync(s => s.BusinessUnitId == unit && s.Key == marker, ct))
            return Ok(new { success = true });
        var setting = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit &&
            s.Category == "BarDebtorCredit" && s.Key == input.CreditId.ToString(), ct);
        if (setting == null || JsonSerializer.Deserialize<BarDebtorCredit>(setting.Value) is not { } credit) return NotFound();
        if (input.Amount > credit.Remaining) return Conflict(new { error = "Amount exceeds debtor balance." });
        if (db.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
            await db.Database.ExecuteSqlInterpolatedAsync($"SELECT 1 FROM hospitality.bar_orders WHERE \"Id\" = {credit.OrderId} FOR UPDATE", ct);
        await _mediator.Send(new RecordBarOrderPaymentCommand(credit.OrderId, input.Amount, input.Method,
            input.Reference, GetCurrentUserId(), Guid.NewGuid().ToString("N"), DebtorCreditId: input.CreditId), ct);
        setting.Value = JsonSerializer.Serialize(credit with { Remaining = credit.Remaining - input.Amount });
        setting.UpdatedAt = DateTime.UtcNow; setting.UpdatedByUserId = GetCurrentUserId();
        _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarSettlement",
            Key = marker, Value = input.CreditId.ToString(), UpdatedByUserId = GetCurrentUserId() });
        await _db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return Ok(new { success = true, remaining = credit.Remaining - input.Amount });
    }

    [HttpPost("controls/{unit:guid}/role-summary")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> RoleSummary(Guid unit, CancellationToken ct)
    {
        var actor = await Staff(unit);
        var roles = actor.GetAllAssignedRoles();
        bool management = roles.Any(r => r is UserRole.BarOperationsManager or UserRole.BarSupervisor or
            UserRole.GroupBarManager or UserRole.ManagingDirector or UserRole.ExecutiveOwner or UserRole.DirectorOfOperations);
        var start = DateTime.UtcNow.AddHours(3).Date.AddHours(-3);
        var orders = await _db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit &&
            o.CreatedAt >= start && o.Status != BarOrderStatus.Voided && (management || o.WaiterUserId == actor.Id))
            .Select(o => new { id = o.Id, number = o.ReceiptNumber ?? o.OrderNumber, detail = o.TableOrTabLabel ?? "", time = o.CreatedAt,
                amount = o.TotalAmountTzs - o.DiscountTzs, paid = o.PaidAmountTzs, status = o.PaymentStatus.ToString(), items = o.Items.Where(i => !i.IsVoided).Select(i => new { name = i.ItemName, qty = i.Quantity, amount = i.LineTotalTzs }).ToList() }).ToListAsync(ct);
        var payments = await (from p in _db.BarOrderPayments.AsNoTracking()
            join o in _db.BarOrders.AsNoTracking() on p.BarOrderId equals o.Id
            where o.BusinessUnitId == unit && p.PaidAt >= start && !p.IsReversed && (management || p.CashierUserId == actor.Id || o.WaiterUserId == actor.Id)
            select new { number = o.ReceiptNumber ?? o.OrderNumber, detail = p.PaymentMethod, amount = p.AmountTzs, time = p.PaidAt, cashier = p.CashierName }).ToListAsync(ct);
        var stock = roles.Any(r => r is UserRole.MainStoreManager) ? await _db.BarStockMovements.AsNoTracking()
            .Where(m => m.BusinessUnitId == unit && m.PerformedByUserId == actor.Id && m.CreatedAt >= start)
            .Select(m => new { number = m.ReferenceCode ?? "", detail = m.MovementType.ToString(), amount = m.DeltaMainStoreUnits }).ToListAsync(ct) : null;
        var credits = await Credits(unit, ct);
        var dueRows = await _db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit &&
            o.WaiterUserId == actor.Id && o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid)
            .Select(o => new { o.Id, number = o.ReceiptNumber ?? o.OrderNumber, amount = o.TotalAmountTzs - o.DiscountTzs -
                o.PaidAmountTzs - o.CashInTransitTzs }).ToListAsync(ct);
        var outstanding = dueRows.Select(o => new { o.number, amount = Math.Max(0m,
            o.amount - credits.Values.Where(c => c.OrderId == o.Id).Sum(c => c.Remaining)) });
        return Ok(new { orders, payments, stock, outstanding, name = actor.FullName });
    }
}
