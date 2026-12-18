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
    public record TillAction(Guid StationId, Guid? TicketId, string? Token, string? Pin, string? Reason);

    [HttpPost("controls/{unit:guid}/till/{actionName}")]
    [HasPermission(Permissions.BarDispense)]
    public async Task<IActionResult> TillActionAsync(Guid unit, string actionName, TillAction input, CancellationToken ct)
    {
        var actor = await Staff(unit);
        await RequireDuty(unit, input.StationId);
        var roles = actor.GetAllAssignedRoles();
        if (!roles.Any(r => r is UserRole.FrontBarBartender or UserRole.KitchenChef)) return Forbid();
        async Task<string> Venue() => await _db.BusinessUnits.Where(u => u.Id == unit).Select(u => u.Name).SingleAsync(ct);
        var query = _db.BarStationTickets.Where(t => t.BusinessUnitId == unit && t.BarStationId == input.StationId);
        if (actionName == "bind")
        {
            await ConfirmAsync(unit, input.Pin, "BAR_PRINTER_BIND", input.StationId, UserRole.FrontBarBartender, UserRole.KitchenChef);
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
        var all = actor.GetAllAssignedRoles().Any(r => r is UserRole.BarCashier or UserRole.BarOperationsManager
            or UserRole.BarSupervisor or UserRole.ManagingDirector or UserRole.ExecutiveOwner);
        var orders = await _db.BarOrders.AsNoTracking().AsSplitQuery().Include(o => o.Items).Include(o => o.Tickets)
            .Where(o => o.BusinessUnitId == unit && o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid &&
                (all || o.WaiterUserId == actor.Id)).OrderBy(o => o.CreatedAt).ToListAsync(ct);
        return Ok(new { bills = orders.Select(o => new { o.Id, staff = o.WaiterUserId, waiter = o.WaiterName,
            number = o.ReceiptNumber ?? o.OrderNumber, table = o.TableOrTabLabel, o.CreatedAt,
            due = Collectable(o), transit = o.CashInTransitTzs, mode = o.PaymentMode.ToString() })
            .Where(b => b.due > 0 || b.transit > 0) });
    }

    public record BundlePayment(Guid RequestId, Dictionary<Guid, decimal> Amounts, string Pin, string Method,
        decimal Cash, string? Reference);

    [HttpPost("controls/{unit:guid}/settle")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> Settle(Guid unit, BundlePayment input, CancellationToken ct)
    {
        await RequireDuty(unit);
        if (input.RequestId == Guid.Empty || input.Amounts == null || input.Amounts.Count is 0 or > 200 ||
            input.Amounts.Values.Any(v => v <= 0 || decimal.Round(v,2) != v) || input.Cash < 0 ||
            input.Cash > input.Amounts.Values.Sum() || input.Method is not ("Cash" or "M-Pesa" or "Card") ||
            (input.Method == "Cash" && input.Cash != input.Amounts.Values.Sum())) return BadRequest();
        await ConfirmAsync(unit, input.Pin, "BAR_BATCH_PAYMENT", input.RequestId,
            UserRole.BarCashier, UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner);
        var db = (DbContext)_db;
        await using var tx = await db.Database.BeginTransactionAsync(ct);
        var ids = input.Amounts.Keys.ToArray();
        var bills = await _db.BarOrders.Include(o => o.Items).Include(o => o.Tickets)
            .Where(o => o.BusinessUnitId == unit && ids.Contains(o.Id)).OrderBy(o => o.Id).ToListAsync(ct);
        if (bills.Count != ids.Length || bills.Select(o => o.WaiterUserId).Distinct().Count() != 1 ||
            bills.Any(o => o.Status != BarOrderStatus.Open || input.Amounts[o.Id] > Collectable(o) ||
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
        return Ok(new { success = true });
    }
}
