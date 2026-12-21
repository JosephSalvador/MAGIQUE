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
    public record CatalogProduct(Guid? Id, string Name, string Category, string UnitType, decimal PriceTzs,
        decimal CostPriceTzs, Guid StationId, int UnitsPerCrate = 1, string TrackingMode = "CrateAndUnit",
        Guid? SourceId = null, decimal UnitsPerSale = 0, bool IsActive = true);
    public record CatalogCategory(string Name, string? PreviousName = null);
    [HttpGet("catalog/{unit:guid}")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> Catalog(Guid unit, CancellationToken ct)
    {
        await ScopeAsync(unit);
        var products = await _db.BarProducts.AsNoTracking().Where(p => p.BusinessUnitId == unit && !p.IsDeleted)
            .OrderBy(p => p.Name).ToListAsync(ct);
        var groups = await _db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.Category == "BarProductCategory")
            .Select(s => s.Value).ToListAsync(ct);
        return Ok(new { products = products.Select(p => new { p.Id, p.Code, p.Name, p.Category, p.UnitType, p.PriceTzs,
            p.CostPriceTzs, p.DefaultStationId, p.UnitsPerCrate, trackingMode = p.TrackingMode.ToString(), p.IsActive }),
            categories = groups.Concat(products.Select(p => p.Category)).Distinct().OrderBy(s => s) });
    }
    [HttpPost("catalog/{unit:guid}/category")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> SaveCatalogCategory(Guid unit, CatalogCategory input, CancellationToken ct)
    {
        await ScopeAsync(unit);
        var name = input.Name.Trim();
        if (name.Length is < 1 or > 80) return BadRequest(new { error = "Enter a category name (1-80 characters)." });
        if (input.PreviousName != null && !input.PreviousName.Equals(name, StringComparison.OrdinalIgnoreCase) &&
            (BarStockPolicy.IsSource(input.PreviousName) || BarStockPolicy.IsSource(name)))
            return BadRequest(new { error = "Malighafi identifies stock materials and cannot be renamed." });
        await using var tx = await ((DbContext)_db).Database.BeginTransactionAsync(ct);
        if (input.PreviousName != null)
        {
            var rows = await _db.BarProducts.Where(p => p.BusinessUnitId == unit && p.Category == input.PreviousName && !p.IsDeleted).ToListAsync(ct);
            foreach (var p in rows) { p.Category = name; p.UpdatedAt = DateTime.UtcNow; }
            var old = await _db.SystemSettings.Where(s => s.BusinessUnitId == unit && s.Category == "BarProductCategory" && s.Value == input.PreviousName).ToListAsync(ct);
            foreach (var row in old) row.Value = name;
        }
        if (!await _db.SystemSettings.AnyAsync(s => s.BusinessUnitId == unit && s.Category == "BarProductCategory" && s.Value == name, ct))
            _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarProductCategory", Key = Guid.NewGuid().ToString(), Value = name, UpdatedByUserId = GetCurrentUserId() });
        _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarCatalogAudit", Key = Guid.NewGuid().ToString(),
            Value = JsonSerializer.Serialize(new { action = "category", input.PreviousName, Name = name }), UpdatedByUserId = GetCurrentUserId() });
        await _db.SaveChangesAsync(ct); await tx.CommitAsync(ct);
        return Ok(new { success = true });
    }
    [HttpPost("catalog/{unit:guid}/product")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> SaveCatalogProduct(Guid unit, CatalogProduct input, CancellationToken ct)
    {
        await ScopeAsync(unit);
        if (string.IsNullOrWhiteSpace(input.Name) || input.Name.Length > 180 || string.IsNullOrWhiteSpace(input.Category) || input.Category.Length > 80 ||
            input.PriceTzs < 0 || input.PriceTzs > 999999999 || input.CostPriceTzs < 0 || input.UnitsPerCrate is < 1 or > 100000 ||
            input.UnitType.Length is < 1 or > 20 || !Enum.TryParse<BarProductTrackingMode>(input.TrackingMode, out var mode))
            return BadRequest(new { error = "Check product name, category, prices and units." });
        if (!await _db.BarStations.AnyAsync(s => s.Id == input.StationId && s.BusinessUnitId == unit && s.IsActive, ct)) return BadRequest(new { error = "Select a destination in this company." });
        var product = input.Id.HasValue ? await _db.BarProducts.SingleOrDefaultAsync(p => p.Id == input.Id && p.BusinessUnitId == unit && !p.IsDeleted, ct) : new BarProduct { BusinessUnitId = unit, Code = "PRD-" + Guid.NewGuid().ToString("N")[..12].ToUpperInvariant(), RequiresEmptyBottleReturn = false };
        if (product == null) return NotFound();
        if (input.Id.HasValue && product.TrackingMode != mode && (product.MainStoreUnits != 0 || product.FrontBarUnits != 0 ||
            await _db.KitchenBatches.AnyAsync(b => b.BarProductId == product.Id, ct))) return Conflict(new { error = "A stocked product must retain its tracking mode." });
        var before = new { product.Name, product.Category, product.PriceTzs, product.CostPriceTzs, product.UnitType, product.DefaultStationId, product.IsActive };
        product.Name = input.Name.Trim(); product.Category = input.Category.Trim(); product.UnitType = input.UnitType;
        product.PriceTzs = input.PriceTzs; product.CostPriceTzs = input.CostPriceTzs;
        product.DefaultStationId = input.StationId; product.UnitsPerCrate = input.UnitsPerCrate;
        product.TrackingMode = mode; product.IsActive = input.IsActive; product.UpdatedAt = DateTime.UtcNow;
        if (!input.Id.HasValue) _db.BarProducts.Add(product);
        if (input.SourceId.HasValue)
        {
            var source = await _db.BarProducts.SingleOrDefaultAsync(p => p.Id == input.SourceId && p.BusinessUnitId == unit && p.Category == BarStockPolicy.SourceCategory && p.IsActive, ct);
            var count = input.UnitsPerSale * (source?.UnitsPerCrate ?? 1);
            if (source == null || mode != BarProductTrackingMode.PortionOrService || count <= 0 || count != decimal.Truncate(count) || count > int.MaxValue)
                return BadRequest(new { error = "Check the stock material and quantity consumed per sale." });
            var key = "bar.kitchen.link." + product.Id;
            var link = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == key, ct);
            if (link == null) { link = new SystemSetting { BusinessUnitId = unit, Key = key, Category = "Bar" }; _db.SystemSettings.Add(link); }
            link.Value = JsonSerializer.Serialize(new BarStockPolicy.SourceLink(source.Id, (int)count)); link.UpdatedByUserId = GetCurrentUserId();
        }
        _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarCatalogAudit", Key = Guid.NewGuid().ToString(),
            Value = JsonSerializer.Serialize(new { action = "product", product.Id, before, after = input }), UpdatedByUserId = GetCurrentUserId() });
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true, product.Id, product.Code });
    }
}
