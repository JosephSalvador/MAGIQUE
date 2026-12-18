using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    public record ImportItem(string? Code, string Name, string Category, int VolumeMl, decimal PriceTzs, decimal CostPriceTzs,
        string Type = "Unit", string Unit = "BTL", int Pack = 1, int Tots = 0,
        decimal TotPrice = 0, bool ReturnBottle = false);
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
        var codes = new HashSet<string>();
        var products = new List<CreateBarProductCommand>();
        foreach (var item in batch.Items)
        {
            if (item == null || string.IsNullOrWhiteSpace(item.Name) || item.Name.Length > 120 ||
                string.IsNullOrWhiteSpace(item.Category) || item.Category.Length > 80 ||
                string.IsNullOrWhiteSpace(item.Unit) || item.Unit.Length > 32 ||
                item.Type is not ("Unit" or "Tot" or "Portion" or "Service") ||
                item.VolumeMl is < 0 or > 100000 || item.Pack is < 1 or > 10000 ||
                item.Tots is < 0 or > 1000 || item.TotPrice is < 0 or > 999999999 ||
                (item.Type == "Tot" && (item.Tots == 0 || item.TotPrice == 0 || item.VolumeMl == 0)) ||
                item.PriceTzs is <= 0 or > 999999999 || item.CostPriceTzs is < 0 or > 999999999)
                return BadRequest(new { message = "Invalid product at row " + (products.Count + 1) });
            var identity = System.Text.Json.JsonSerializer.Serialize(new object[] {
                unit, item.Name.Trim().ToUpperInvariant(), item.Unit.Trim().ToUpperInvariant(), item.VolumeMl });
            var code = "BAR-" + Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(
                System.Text.Encoding.UTF8.GetBytes(identity)))[..16];
            if (!codes.Add(code)) return Conflict(new { message = "Duplicate / Imerudiwa: " + item.Name });
            var mode = item.Type switch { "Tot" => "BottleAndTot", "Unit" => "CrateAndUnit", _ => "PortionOrService" };
            products.Add(new CreateBarProductCommand(unit, code, item.Name.Trim(), item.Category.Trim(),
                item.Unit.Trim(), item.VolumeMl, item.PriceTzs, 0, 0, 12, actor.Id, batch.StationId,
                mode, item.Pack, item.Tots, AllowTotSale: item.Type == "Tot",
                RequiresEmptyBottleReturn: item.Type == "Unit" && item.ReturnBottle,
                CostPriceTzs: item.CostPriceTzs, TotSellingPriceTzs: item.Type == "Tot" ? item.TotPrice : 0));
        }
        var keys = codes.ToList();
        var names = products.Select(x => x.Name.ToUpperInvariant()).ToList();
        var existing = await _db.BarProducts.Where(p => p.BusinessUnitId == unit &&
            (keys.Contains(p.Code) || names.Contains(p.Name.ToUpper())))
            .Select(p => new { p.Code, p.Name, p.VolumeMl, p.UnitType }).ToListAsync(ct);
        foreach (var p in existing)
            if (codes.Contains(p.Code) || products.Any(x => x.Name.Equals(p.Name, StringComparison.OrdinalIgnoreCase) &&
                x.VolumeMl == p.VolumeMl && x.UnitType.Equals(p.UnitType, StringComparison.OrdinalIgnoreCase)))
                return Conflict(new { message = "Already exists / Ipo tayari: " + p.Name });
        await _pins.VerifyAndAuditAsync(actor.Id, batch.Pin, "products.bulk", "BAR", "Bar", unit.ToString(), cancellationToken: ct);
        await using var tx = await ((DbContext)_db).Database.BeginTransactionAsync(ct);
        foreach (var product in products) await _mediator.Send(product, ct);
        await tx.CommitAsync(ct);
        return Ok(new { count = batch.Items.Count });
    }
}
