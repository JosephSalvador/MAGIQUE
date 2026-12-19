using Magique.Domain.Constants;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    [HttpGet("sales-analytics/{unit:guid}")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> SalesAnalytics(Guid unit, [FromQuery] DateTime fromUtc,
        [FromQuery] DateTime toUtc, CancellationToken ct)
    {
        await Staff(unit);
        if (fromUtc.Kind != DateTimeKind.Utc || toUtc.Kind != DateTimeKind.Utc ||
            toUtc <= fromUtc || toUtc - fromUtc > TimeSpan.FromDays(32))
            return BadRequest(new { error = "Select a UTC range of up to 32 days." });

        var orders = _db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit &&
            o.CreatedAt >= fromUtc && o.CreatedAt < toUtc && o.Status != BarOrderStatus.Voided &&
            o.PaymentStatus == BarPaymentStatus.Paid);
        var summary = await orders.GroupBy(o => 1).Select(g => new { count = g.Count(), sales = g.Sum(o => o.TotalAmountTzs) })
            .FirstOrDefaultAsync(ct);
        var openBillCount = await _db.BarOrders.AsNoTracking().CountAsync(o => o.BusinessUnitId == unit &&
            o.Status != BarOrderStatus.Voided && o.PaymentStatus != BarPaymentStatus.Paid, ct);
        var payments = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => p.BusinessUnitId == unit && !p.IsReversed && p.PaidAt >= fromUtc && p.PaidAt < toUtc)
            .GroupBy(p => p.PaymentMethod).Select(g => new { name = g.Key, amount = g.Sum(p => p.AmountTzs) })
            .OrderByDescending(x => x.amount).ToListAsync(ct);
        var staff = await orders.GroupBy(o => new { o.WaiterUserId, o.WaiterName })
            .Select(g => new { id = g.Key.WaiterUserId, name = g.Key.WaiterName, orders = g.Count(), sales = g.Sum(o => o.TotalAmountTzs) })
            .OrderByDescending(x => x.sales).ToListAsync(ct);
        var products = await _db.BarOrderItems.AsNoTracking().Where(i => !i.IsVoided && i.BarOrder != null &&
                i.BarOrder.BusinessUnitId == unit && i.BarOrder.CreatedAt >= fromUtc && i.BarOrder.CreatedAt < toUtc &&
                i.BarOrder.Status != BarOrderStatus.Voided && i.BarOrder.PaymentStatus == BarPaymentStatus.Paid)
            .GroupBy(i => i.ItemName).Select(g => new { name = g.Key, quantity = g.Sum(i => i.Quantity), sales = g.Sum(i => i.LineTotalTzs) })
            .OrderByDescending(x => x.quantity).Take(20).ToListAsync(ct);
        var daily = await orders.GroupBy(o => o.CreatedAt.Date).Select(g => new { day = g.Key, sales = g.Sum(o => o.TotalAmountTzs), orders = g.Count() })
            .OrderBy(x => x.day).ToListAsync(ct);
        var hourly = await orders.Where(o => toUtc - fromUtc <= TimeSpan.FromDays(2))
            .GroupBy(o => new { day = o.CreatedAt.Date, hour = o.CreatedAt.Hour })
            .Select(g => new { g.Key.day, g.Key.hour, sales = g.Sum(o => o.TotalAmountTzs) })
            .OrderBy(x => x.day).ThenBy(x => x.hour).ToListAsync(ct);
        return Ok(new { totalSales = summary?.sales ?? 0m, orderCount = summary?.count ?? 0, openBillCount, payments, staff, products, daily, hourly });
    }
}
