using System.Text.Json;
using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public record SplitLine(Guid ItemId, int Quantity);
public record SplitPart(string Label, List<SplitLine> Lines);
public record SplitPlanRequest(List<SplitPart> Parts);
public record SplitPaymentRequest(string PaymentMethod, string? ReferenceCode, string Pin, string ClientRequestId);

public partial class BarController
{
    private static readonly JsonSerializerOptions SplitJson = new(JsonSerializerDefaults.Web);

    private async Task<BarOrder?> SplitOrder(Guid id, CancellationToken ct)
    {
        var order = await _db.BarOrders.Include(o => o.Items).SingleOrDefaultAsync(o => o.Id == id, ct);
        if (order == null) return null;
        var actor = await Staff(order.BusinessUnitId);
        var roles = actor.GetAllAssignedRoles();
        if (order.WaiterUserId != actor.Id && !roles.Any(r => r is UserRole.BarCashier or UserRole.BarOperationsManager
            or UserRole.BarSupervisor or UserRole.ManagingDirector or UserRole.ExecutiveOwner or UserRole.GroupBarManager))
            throw new UnauthorizedAccessException("You cannot manage this bill.");
        return order;
    }

    private static object SplitDto(BarSplitBill b) => new {
        b.Id, b.Label, b.AmountTzs, b.Paid, lines = JsonSerializer.Deserialize<List<SplitLine>>(b.LinesJson, SplitJson)
    };

    [HttpGet("orders/{id:guid}/splits")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> GetSplits(Guid id, CancellationToken ct)
    {
        var order = await SplitOrder(id, ct);
        if (order == null) return NotFound();
        var venue = await _db.BusinessUnits.Where(u => u.Id == order.BusinessUnitId).Select(u => u.Name).SingleAsync(ct);
        var bills = await _db.BarSplitBills.AsNoTracking().Where(b => b.BarOrderId == id).OrderBy(b => b.CreatedAt).ThenBy(b => b.Id).ToListAsync(ct);
        return Ok(new { venue, bills = bills.Select(SplitDto) });
    }

    [HttpPost("orders/{id:guid}/splits")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> CreateSplits(Guid id, SplitPlanRequest input, CancellationToken ct)
    {
        var order = await SplitOrder(id, ct);
        if (order == null) return NotFound();
        if (order.Status != BarOrderStatus.Open || order.PaidAmountTzs != 0 || order.CashInTransitTzs != 0 ||
            await _db.BarSplitBills.AnyAsync(b => b.BarOrderId == id, ct))
            return Conflict(new { error = "Only an unpaid order without existing splits can be split." });
        var items = order.Items.Where(i => !i.IsVoided).ToDictionary(i => i.Id);
        if (input.Parts == null || input.Parts.Count is < 2 or > 20 || items.Count == 0 ||
            input.Parts.Any(p => string.IsNullOrWhiteSpace(p.Label) || p.Label.Trim().Length > 80 ||
                p.Lines == null || p.Lines.Count == 0 || p.Lines.Any(l => l.Quantity <= 0 || !items.ContainsKey(l.ItemId))))
            return BadRequest(new { error = "Enter 2 to 20 bills with valid items and quantities." });
        var allocated = input.Parts.SelectMany(p => p.Lines).GroupBy(l => l.ItemId)
            .ToDictionary(g => g.Key, g => g.Sum(l => (long)l.Quantity));
        if (items.Values.Any(i => !allocated.TryGetValue(i.Id, out var qty) || qty != i.Quantity))
            return BadRequest(new { error = "Assign every item exactly once." });
        var gross = items.Values.Sum(i => i.LineTotalTzs);
        var net = order.TotalAmountTzs - order.DiscountTzs;
        if (gross <= 0 || net <= 0) return BadRequest();
        decimal assigned = 0;
        var bills = new List<BarSplitBill>();
        for (int n = 0; n < input.Parts.Count; n++)
        {
            var part = input.Parts[n];
            var value = part.Lines.Sum(l => items[l.ItemId].UnitPriceTzs * l.Quantity);
            var amount = n == input.Parts.Count - 1 ? net - assigned : Math.Round(net * value / gross, 2, MidpointRounding.AwayFromZero);
            if (amount <= 0) return BadRequest(new { error = "A split bill has no payable amount." });
            assigned += amount;
            bills.Add(new BarSplitBill { BusinessUnitId = order.BusinessUnitId, BarOrderId = id, Label = part.Label.Trim(),
                LinesJson = JsonSerializer.Serialize(part.Lines, SplitJson), AmountTzs = amount, CreatedAt = DateTime.UtcNow.AddTicks(n) });
        }
        order.UpdatedAt = DateTime.UtcNow;
        _db.BarSplitBills.AddRange(bills);
        await _db.SaveChangesAsync(ct);
        return Ok(new { bills = bills.Select(SplitDto) });
    }

    [HttpDelete("orders/{id:guid}/splits")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> RemoveSplits(Guid id, CancellationToken ct)
    {
        var order = await SplitOrder(id, ct);
        if (order == null) return NotFound();
        var bills = await _db.BarSplitBills.Where(b => b.BarOrderId == id).ToListAsync(ct);
        if (bills.Any(b => b.Paid)) return Conflict(new { error = "A paid split cannot be removed." });
        _db.BarSplitBills.RemoveRange(bills);
        order.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true });
    }

    [HttpPost("orders/{id:guid}/splits/{splitId:guid}/pay")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> PaySplit(Guid id, Guid splitId, SplitPaymentRequest input, CancellationToken ct)
    {
        var order = await SplitOrder(id, ct);
        if (order == null) return NotFound();
        await ConfirmAsync(order.BusinessUnitId, input.Pin, "BAR_SPLIT_PAYMENT", splitId, UserRole.BarCashier,
            UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner);
        var bill = await _db.BarSplitBills.AsNoTracking().SingleOrDefaultAsync(b => b.Id == splitId && b.BarOrderId == id, ct);
        if (bill == null) return NotFound();
        if (string.IsNullOrWhiteSpace(input.ClientRequestId)) return BadRequest();
        var result = await _mediator.Send(new RecordBarOrderPaymentCommand(id, bill.AmountTzs, input.PaymentMethod,
            input.ReferenceCode, GetCurrentUserId(), input.ClientRequestId, splitId), ct);
        return Ok(result);
    }
}
