using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Text.Json;

namespace Magique.Api.Controllers;

public partial class BarController
{
    public record TillAction(Guid StationId, Guid? TicketId, string? Token, string? Pin, string? Reason, Guid? CollectorId);

    [HttpPost("controls/{unit:guid}/till/{actionName}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> TillActionAsync(Guid unit, string actionName, TillAction input, CancellationToken ct)
    {
        var actor = await Staff(unit);
        await RequireDuty(unit);
        var roles = actor.GetAllAssignedRoles();
        var cashier = roles.Any(r => r is UserRole.BarCashier or UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.ManagingDirector or UserRole.ExecutiveOwner);
        var bartender = roles.Any(r => r is UserRole.FrontBarBartender or UserRole.KitchenChef);
        if (actionName == "receipt" && !cashier) return Forbid();
        if (actionName != "receipt" && !bartender) return Forbid();
        async Task<string> Venue() => await _db.BusinessUnits.Where(u => u.Id == unit).Select(u => u.Name).SingleAsync(ct);
        if (actionName == "receipt")
        {
            var order = await _db.BarOrders.AsNoTracking().Include(o => o.Items).Include(o => o.Tickets).Include(o => o.Payments)
                .SingleOrDefaultAsync(o => o.BusinessUnitId == unit && o.Id == input.TicketId, ct);
            if (order == null || input.CollectorId != GetCurrentUserId()) return NotFound();
            var issued = order.Tickets.Where(t => t.Status == BarTicketStatus.Issued).Select(t => t.Id).ToHashSet();
            var delivered = order.Items.Where(i => !i.IsVoided && i.BarStationTicketId.HasValue && issued.Contains(i.BarStationTicketId.Value)).Sum(i => i.LineTotalTzs);
            var payments = order.Payments.Where(p => !p.IsReversed && p.CashierUserId == GetCurrentUserId()).OrderBy(p => p.PaidAt).ToList();
            if (payments.Count == 0) return NotFound();
            var venue = await Venue();
            var items = order.Items.Where(i => !i.IsVoided && i.BarStationTicketId.HasValue && issued.Contains(i.BarStationTicketId.Value))
                .GroupBy(i => i.ItemName).Select(g => new { qty = g.Sum(i => i.Quantity), name = g.Key, amount = g.Sum(i => i.LineTotalTzs) });
            var amendments = order.Items.Where(i => i.IsVoided && i.AmendedAtUtc.HasValue)
                .Select(i => new
                {
                    from = i.ItemName,
                    to = order.Items.FirstOrDefault(r => r.Id == i.ReplacedByItemId)?.ItemName,
                    reason = i.AmendmentReason,
                    disposition = i.AmendmentDisposition
                }).ToList();
            return Ok(new { venue, copy = 0, billSnapshot = System.Text.Json.JsonSerializer.Serialize(new {
                number = order.ReceiptNumber ?? order.OrderNumber, table = order.TableOrTabLabel, waiter = order.WaiterName, time = DateTime.UtcNow,
                sequence = 1, paid = order.PaymentStatus == BarPaymentStatus.Paid, receipt = true, total = delivered,
                balance = Math.Max(0m, delivered - order.PaidAmountTzs), paidAmount = order.PaidAmountTzs,
                payments = payments.Select(p => new { paymentMethod = p.PaymentMethod, amountTzs = p.AmountTzs, p.ReferenceCode, p.PaidAt }),
                items, amended = amendments.Count > 0, amendments
            }) });
        }
        var query = _db.BarStationTickets.Where(t => t.BusinessUnitId == unit && t.BarStationId == input.StationId);
        if (actionName == "bind")
        {
            await ConfirmAsync(unit, input.Pin, "BAR_PRINTER_BIND", input.StationId, UserRole.BarOperationsManager,
                UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner, UserRole.GroupBarManager);
            return Ok(new { success = true });
        }
        if (actionName == "queue")
        {
            var pending = await query.AsNoTracking().Where(t => t.Status == BarTicketStatus.Queued)
                .OrderBy(t => t.CreatedAt).Select(t => new { t.Id, t.PrepPhase, t.CreatedAt,
                    number = t.BarOrder!.ReceiptNumber ?? t.BarOrder.OrderNumber, table = t.BarOrder.TableOrTabLabel,
                    waiter = t.BarOrder.WaiterName, station = t.BarStation!.Name,
                    extra = t.BarOrder.Tickets.Any(x => x.CreatedAt < t.CreatedAt),
                    items = t.BarOrder.Items.Where(i => !i.IsVoided && i.BarStationTicketId == t.Id)
                        .Select(i => new { i.Quantity, i.ItemName }).ToList() }).ToListAsync(ct);
            var print = await query.AnyAsync(t => t.Status == BarTicketStatus.Issued && t.BillSnapshot != null &&
                t.PrintedCount == 0 && t.PrintToken == null, ct);
            return Ok(new { pending, print });
        }
        if (actionName == "claim")
        {
            var next = await query.Where(t => t.Status == BarTicketStatus.Issued && t.BillSnapshot != null &&
                t.PrintedCount == 0 && t.PrintToken == null).OrderBy(t => t.IssuedAt).FirstOrDefaultAsync(ct);
            if (next == null) return Ok(new { empty = true });
            next.PrintToken = Guid.NewGuid().ToString("N");
            try { await _db.SaveChangesAsync(ct); }
            catch (DbUpdateConcurrencyException) { return Conflict(); }
            return Ok(new { next.Id, next.PrintToken, next.BillSnapshot, venue = await Venue(), copy = 0 });
        }
        if (actionName == "history")
        {
            var history = await query.AsNoTracking().Where(t => t.Status == BarTicketStatus.Issued && t.BillSnapshot != null)
                .OrderBy(t => t.PrintedCount > 0).ThenByDescending(t => t.IssuedAt).Take(100)
                .Select(t => new { t.Id, t.PrintedCount, t.IssuedAt, number = t.BarOrder!.ReceiptNumber,
                    table = t.BarOrder.TableOrTabLabel, claimed = t.PrintToken != null }).ToListAsync(ct);
            return Ok(new { history });
        }
        var ticket = await query.SingleOrDefaultAsync(t => t.Id == input.TicketId, ct);
        if (ticket == null) return NotFound();
        if (actionName is "accept" or "ready")
        {
            if (ticket.Status != BarTicketStatus.Queued ||
                ticket.PrepPhase != (actionName == "accept" ? null : "Preparing")) return Conflict();
            ticket.PrepPhase = actionName == "accept" ? "Preparing" : "Ready";
        }
        else
        {
            if (ticket.Status != BarTicketStatus.Issued || ticket.BillSnapshot == null) return Conflict();
            if (actionName == "copy")
            {
                if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length > 150) return BadRequest();
                await ConfirmAsync(unit, input.Pin, "BAR_PRINT_COPY", ticket.Id, UserRole.FrontBarBartender, UserRole.KitchenChef);
                ticket.PrintToken = Guid.NewGuid().ToString("N");
                ticket.PrintHistory += System.Text.Json.JsonSerializer.Serialize(new { actor.Id, input.Reason, at = DateTime.UtcNow }) + "\n";
                ticket.PrintedCount = Math.Max(1, ticket.PrintedCount) + 1;
                await _db.SaveChangesAsync(ct);
                return Ok(new { ticket.Id, ticket.PrintToken, ticket.BillSnapshot, venue = await Venue(), copy = ticket.PrintedCount });
            }
            if (actionName != "ack" || input.Token == null || input.Token != ticket.PrintToken) return Conflict();
            ticket.PrintedCount = Math.Max(1, ticket.PrintedCount);
            ticket.PrintToken = null;
        }
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true });
    }

    private static decimal Collectable(BarOrder o)
    {
        var amount = o.TotalAmountTzs - o.DiscountTzs;
        if (o.PaymentMode == BarPaymentMode.OpenTab)
        {
            var issued = o.Tickets.Where(t => t.Status == BarTicketStatus.Issued).Select(t => t.Id).ToHashSet();
            amount = Math.Min(amount, o.Items.Where(i => !i.IsVoided && issued.Contains(i.BarStationTicketId ?? Guid.Empty))
                .Sum(i => i.LineTotalTzs));
        }
        return Math.Max(0, amount - o.PaidAmountTzs - o.CashInTransitTzs);
    }

    [HttpPost("controls/{unit:guid}/till-balances")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> TillBalances(Guid unit, CancellationToken ct)
    {
        var actor = await Staff(unit);
        await RequireDuty(unit);
        var all = actor.GetAllAssignedRoles().Any(r => r is UserRole.BarCashier or UserRole.BarOperationsManager or
            UserRole.BarSupervisor or UserRole.ManagingDirector or UserRole.ExecutiveOwner or
            UserRole.GroupBarManager or UserRole.DirectorOfOperations or UserRole.SystemAdministrator);
        var signed = await SignedBills(unit, ct);
        var credits = await BarDebtorCredits.LoadAsync(_db, unit, ct);
        var mine = signed.Where(x => x.Value.StaffId == actor.Id).Select(x => x.Key).ToArray();
        var orders = await _db.BarOrders.AsNoTracking().AsSplitQuery().Include(o => o.Items).Include(o => o.Tickets)
            .Where(o => o.BusinessUnitId == unit && o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid &&
                (all || o.WaiterUserId == actor.Id || mine.Contains(o.Id))).OrderBy(o => o.CreatedAt).ToListAsync(ct);
        var staffIds = signed.Values.Select(x => x.StaffId).Distinct().ToArray();
        var names = await _db.Users.AsNoTracking().Where(u => staffIds.Contains(u.Id)).ToDictionaryAsync(u => u.Id, u => u.FullName, ct);
        var bills = orders.Select(o => new { o.Id,
            staff = signed.TryGetValue(o.Id, out var s) ? s.StaffId : o.WaiterUserId,
            waiter = signed.TryGetValue(o.Id, out var s2) && names.ContainsKey(s2.StaffId) ? names[s2.StaffId] : o.WaiterName,
            signed = signed.ContainsKey(o.Id),
            number = o.ReceiptNumber ?? o.OrderNumber, table = o.TableOrTabLabel, o.CreatedAt,
            due = Math.Max(0m, Collectable(o) - credits.Values.Where(c => c.OrderId == o.Id).Sum(c => c.Remaining)), transit = o.CashInTransitTzs, mode = o.PaymentMode.ToString() })
            .Where(b => b.due > 0 || b.transit > 0).ToList();
        var debtors = bills.Where(b => b.staff.HasValue).Select(b => b.staff!.Value).Distinct().ToArray();
        var history = all ? await _db.BarOrders.AsNoTracking()
            .Where(o => o.BusinessUnitId == unit && o.WaiterUserId.HasValue &&
                debtors.Contains(o.WaiterUserId.Value) && o.PaymentStatus == BarPaymentStatus.Paid)
            .OrderByDescending(o => o.CreatedAt)
            .Select(o => new { staff = o.WaiterUserId, number = o.ReceiptNumber ?? o.OrderNumber,
                table = o.TableOrTabLabel, paid = o.PaidAmountTzs }).ToListAsync(ct) : null;
        var start = DateTime.UtcNow.AddHours(3).Date.AddHours(-3);
        var directory = all ? (await _db.Users.AsNoTracking()
            .Where(u => u.AccountStatus == AccountStatus.Active && !u.IsLocked &&
                (u.BusinessUnitId == unit || u.AdditionalBusinessUnitIdsCsv != null))
            .ToListAsync(ct))
            .Where(u => u.GetAllBusinessUnitIds().Contains(unit))
            .Select(u => new { id = u.Id, name = u.FullName })
            .OrderBy(u => u.name)
            .ToList() : null;
        var salesRows = all ? await _db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit &&
            o.CreatedAt >= start && o.Status != BarOrderStatus.Voided)
            .Select(o => new { o.WaiterUserId, Sales = o.TotalAmountTzs - o.DiscountTzs, Paid = o.PaidAmountTzs }).ToListAsync(ct) : null;
        var staff = directory?.Select(p => new {
            p.id, p.name, sales = salesRows!.Where(o => o.WaiterUserId == p.id).Sum(o => o.Sales),
            paid = salesRows!.Where(o => o.WaiterUserId == p.id).Sum(o => o.Paid),
            previousDebt = bills.Where(b => b.staff == p.id && b.CreatedAt < start).Sum(b => b.due)
        }).ToList();
        return Ok(new { bills, history, staff });
    }

    private async Task<Dictionary<Guid, SignedBillEntry>> SignedBills(Guid unit, CancellationToken ct)
    {
        var rows = await _db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.Category == "BarSignedBill")
            .Select(s => new { s.Key, s.Value }).ToListAsync(ct);
        var result = new Dictionary<Guid, SignedBillEntry>();
        foreach (var row in rows)
            if (Guid.TryParse(row.Key.Replace("signed-bill-", ""), out var id) &&
                JsonSerializer.Deserialize<SignedBillEntry>(row.Value) is { Released: false } entry) result[id] = entry;
        return result;
    }

    public record BundlePayment(Guid RequestId, Dictionary<Guid, decimal> Amounts, string Pin, string Method,
        decimal Cash, string? Reference, Guid? CollectorId);

    [HttpPost("controls/{unit:guid}/cashier-report")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> CashierReport(Guid unit, CancellationToken ct)
    {
        await Staff(unit);
        var own = User.IsInRole(nameof(UserRole.BarCashier));
        var management = new[] { UserRole.BarOperationsManager, UserRole.BarSupervisor,
            UserRole.GroupBarManager, UserRole.ManagingDirector, UserRole.ExecutiveOwner,
            UserRole.DirectorOfOperations }.Any(role => User.IsInRole(role.ToString()));
        if (!own && !management) return Forbid();
        var actor = GetCurrentUserId();
        var start = DateTime.UtcNow.AddHours(3).Date.AddHours(-3);
        var rows = await (from payment in _db.BarOrderPayments.AsNoTracking()
            join order in _db.BarOrders.AsNoTracking() on payment.BarOrderId equals order.Id
            where order.BusinessUnitId == unit && payment.PaidAt >= start &&
                !payment.IsReversed && (management || payment.CashierUserId == actor)
            orderby payment.PaidAt
            select new { number = order.ReceiptNumber ?? order.OrderNumber, payment.PaymentMethod,
                amount = payment.AmountTzs, time = payment.PaidAt }).ToListAsync(ct);
        return Ok(new { rows });
    }

    [HttpPost("controls/{unit:guid}/settle")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> Settle(Guid unit, BundlePayment input, CancellationToken ct)
    {
        await RequireDuty(unit);
        if (input.CollectorId != GetCurrentUserId() || input.RequestId == Guid.Empty || input.Amounts == null || input.Amounts.Count is 0 or > 200 ||
            input.Amounts.Values.Any(v => v <= 0 || decimal.Round(v,2) != v) || input.Cash < 0 ||
            input.Cash > input.Amounts.Values.Sum() || input.Method is not ("Cash" or "M-Pesa" or "Card") ||
            (input.Method == "Cash" && input.Cash != input.Amounts.Values.Sum())) return BadRequest();
        await ConfirmAsync(unit, input.Pin, "BAR_BATCH_PAYMENT", input.RequestId,
            UserRole.BarCashier, UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner);
        var db = (DbContext)_db;
        await using var tx = await db.Database.BeginTransactionAsync(ct);
        if (db.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
        {
            long key = BitConverter.ToInt64(unit.ToByteArray(), 0);
            await db.Database.ExecuteSqlInterpolatedAsync($"SELECT pg_advisory_xact_lock({key})", ct);
        }
        var credits = await BarDebtorCredits.LoadAsync(_db, unit, ct);
        var ids = input.Amounts.Keys.ToArray();
        var bills = await _db.BarOrders.Include(o => o.Items).Include(o => o.Tickets).Include(o => o.Payments)
            .Where(o => o.BusinessUnitId == unit && ids.Contains(o.Id)).OrderBy(o => o.Id).ToListAsync(ct);
        var signed = await SignedBills(unit, ct);
        if (bills.Count != ids.Length || bills.Select(o => signed.TryGetValue(o.Id, out var s) ? (Guid?)s.StaffId : o.WaiterUserId).Distinct().Count() != 1 ||
            bills.Any(o => o.Status != BarOrderStatus.Open || input.Amounts[o.Id] > Collectable(o) - credits.Values.Where(c => c.OrderId == o.Id).Sum(c => c.Remaining) ||
                (input.Cash > 0 && o.WaiterUserId == GetCurrentUserId())))
            return Conflict(new { error = "Refresh bills and check the amount or collector." });
        var cash = input.Cash;
        var reference = input.Reference;
        foreach (var bill in bills)
        {
            var amount = input.Amounts[bill.Id];
            var part = Math.Min(cash, amount);
            var key = $"{input.RequestId:N}-{bill.Id:N}";
            if (part > 0)
                await _mediator.Send(new RecordBarOrderPaymentCommand(bill.Id, part, "Cash", null, GetCurrentUserId(), key+"-cash"), ct);
            cash -= part;
            if (amount > part)
            {
                await _mediator.Send(new RecordBarOrderPaymentCommand(bill.Id, amount-part, input.Method, reference,
                    GetCurrentUserId(), key+"-other"), ct);
                reference = null; // one external transfer; remaining allocations share the batch prefix
            }
        }
        await tx.CommitAsync(ct);
        var receipts = bills.Where(o => o.Payments.Any(p => p.CashierUserId == GetCurrentUserId() && !p.IsReversed)).Select(o => o.Id).ToList();
        return Ok(new { success = true, receiptOrderIds = receipts });
    }
}
