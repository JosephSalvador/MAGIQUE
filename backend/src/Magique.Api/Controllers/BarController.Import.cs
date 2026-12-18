using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    public record ImportItem(string Code, string Name, string Category, int VolumeMl, decimal PriceTzs, decimal CostPriceTzs);
    public record ProductBatch(Guid BusinessUnitId, Guid StationId, List<ImportItem> Items, string Pin);

    [HttpPost("products/bulk")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> ImportProducts(ProductBatch batch, CancellationToken ct)
    {
        var unit = batch.BusinessUnitId;
        var actor = await Staff(unit);
        if (batch.Items is not { Count: >= 1 and <= 50 } || string.IsNullOrWhiteSpace(batch.Pin))
            return BadRequest(new { message = "Enter 1–50 products and your PIN." });
        if (!await _db.BarStations.AnyAsync(s => s.Id == batch.StationId && s.BusinessUnitId == unit && s.IsActive, ct))
            return BadRequest(new { message = "Select an active counter in this venue." });
        var codes = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var item in batch.Items)
        {
            if (item == null || string.IsNullOrWhiteSpace(item.Code) || item.Code.Length > 64 ||
                string.IsNullOrWhiteSpace(item.Name) || item.Name.Length > 120 ||
                string.IsNullOrWhiteSpace(item.Category) || item.Category.Length > 80 ||
                item.VolumeMl is < 1 or > 100000 || item.PriceTzs is <= 0 or > 999999999 ||
                item.CostPriceTzs is < 0 or > 999999999 || !codes.Add(item.Code.Trim()))
                return BadRequest(new { message = "Invalid or repeated product at row " + (codes.Count + 1) });
        }
        var keys = codes.Select(c => c.ToUpperInvariant()).ToList();
        var existing = await _db.BarProducts.Where(p => p.BusinessUnitId == unit && keys.Contains(p.Code.ToUpper()))
            .Select(p => p.Code).ToListAsync(ct);
        if (existing.Count > 0) return Conflict(new { message = "Zipo tayari / Already exist: " + string.Join(", ", existing) });
        await _pins.VerifyAndAuditAsync(actor.Id, batch.Pin, "products.bulk", "BAR", "Bar", unit.ToString(), cancellationToken: ct);
        await using var tx = await ((DbContext)_db).Database.BeginTransactionAsync(ct);
        foreach (var row in batch.Items)
            await _mediator.Send(new CreateBarProductCommand(unit, row.Code.Trim(), row.Name.Trim(),
                row.Category.Trim(), "BTL", row.VolumeMl, row.PriceTzs, 0, 0, 12, actor.Id,
                batch.StationId, "CrateAndUnit", RequiresEmptyBottleReturn: false, CostPriceTzs: row.CostPriceTzs), ct);
        await tx.CommitAsync(ct);
        return Ok(new { count = batch.Items.Count });
    }
}
