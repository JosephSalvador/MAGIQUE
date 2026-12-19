using System.Data;
using System.Text.RegularExpressions;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    public record SheetRequest(Guid BusinessUnitId, Guid StationId, string? Pin,
        Dictionary<int, decimal>? Prices, Dictionary<Guid, int>? Units);

    private async Task<BarStation> SheetStation(SheetRequest request, CancellationToken ct)
    {
        var unit = await ScopeAsync(request.BusinessUnitId);
        return await _db.BarStations.AsNoTracking().SingleOrDefaultAsync(s =>
            s.BusinessUnitId == unit && s.Id == request.StationId && s.IsActive && s.TracksStock, ct)
            ?? throw new InvalidOperationException("Select a stock counter in this venue.");
    }

    private Task SheetPin(SheetRequest r, string action) =>
        ConfirmAsync(r.BusinessUnitId, r.Pin, action, r.StationId, UserRole.MainStoreManager,
            UserRole.BarOperationsManager, UserRole.GroupBarManager, UserRole.ManagingDirector,
            UserRole.DirectorOfOperations, UserRole.ExecutiveOwner);

    internal static string CatalogKey(string name)
    {
        // Ignore spacing and punctuation when recognizing an already imported
        // name, but do not merge spelling variants: the stock sheet can contain
        // genuinely different SKUs (for example, different size/price units).
        return Regex.Replace(name.ToUpperInvariant(), "[^A-Z0-9]", "");
    }

    [HttpPost("stock-sheet/catalog")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> SheetCatalog(SheetRequest request, CancellationToken ct)
    {
        await ScopeAsync(request.BusinessUnitId);
        if (request.Prices != null) await SheetPin(request with { StationId = request.BusinessUnitId }, "BAR_MAGICAL_CATALOG");
        return Ok(await ImportLoungeAsync(_db, request.BusinessUnitId, request.Prices, ct));
    }

    internal static async Task<object> ImportLoungeAsync(Magique.Application.Common.Interfaces.IMagiqueDbContext db,
        Guid unit, Dictionary<int, decimal>? selections, CancellationToken ct)
    {
        var bu = await db.BusinessUnits.AsNoTracking().Where(b => b.Id == unit &&
            (b.Code == "MQ-LOUNGE" || b.Code == "MQ-MAGICA") && b.IsActive)
            .Select(b => new { b.Id, b.Name, b.OfficeLocation }).SingleOrDefaultAsync(ct)
            ?? throw new InvalidOperationException("Choose the lounge to import this stock sheet.");
        var stations = await db.BarStations.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.IsActive && s.TracksStock)
            .Select(s => new { s.Id, s.Name, s.Code, s.StationType, s.LocationId }).ToListAsync(ct);
        var existing = await db.BarProducts.IgnoreQueryFilters().AsNoTracking()
            .Where(p => p.BusinessUnitId == bu.Id).Select(p => new {p.Name, p.Code}).ToListAsync(ct);
        var names = existing.Select(p => CatalogKey(p.Name)).ToHashSet();
        var codes = existing.Select(p => p.Code).ToHashSet(StringComparer.OrdinalIgnoreCase);
        var preview = new List<object>();
        var added = 0;
        foreach (var item in MagicalItem.Rows.OrderBy(i => i.Number))
        {
            var code = $"MGL-{item.Number:D4}";
            var type = item.Category switch
            {
                "BEERS LOCAL" or "BEERS IMPORTED" or "SOFT DRINKS" or "CIGARRETES" or "POOL TABLE" => BarStationType.LocalBeerAndSoda,
                "JUICE ZONE" when !item.Service => BarStationType.LocalBeerAndSoda,
                "SHOTS" => BarStationType.Spirits,
                _ when item.Service && item.Number != 46 => BarStationType.Cocktail,
                _ => BarStationType.Spirits
            };
            // Import remains one-click even when a venue has multiple counters of
            // the same type. This only supplies a safe default; table-zone routing
            // may choose a different matching counter when an order is placed.
            var station = stations.Where(s => s.StationType == type)
                .OrderBy(s => s.Code).ThenBy(s => s.Name).ThenBy(s => s.Id)
                .FirstOrDefault()
                ?? (type == BarStationType.Cocktail
                    ? stations.Where(s => s.StationType == BarStationType.VipBar)
                        .OrderBy(s => s.Code).ThenBy(s => s.Name).ThenBy(s => s.Id)
                        .FirstOrDefault()
                        ?? stations.Where(s => s.StationType == BarStationType.Spirits)
                            .OrderBy(s => s.Code).ThenBy(s => s.Id).FirstOrDefault()
                    : null)
                ?? throw new InvalidOperationException($"Check the lounge counter for {type}.");
            var matched = names.Contains(CatalogKey(item.Name)) || codes.Contains(code);
            var price = item.Price;
            preview.Add(new { item.Number, item.Name, item.Category, item.Unit, item.Service, counter = station.Name,
                price, matched, sources = new[] { $"{item.Name} · {item.Price:0}" } });
            if (matched || selections == null || !selections.TryGetValue(item.Number, out var selected)) continue;
            if (selected <= 0 || selected > 999999999 || (price > 0 && selected != price))
                throw new InvalidOperationException($"Check price for {item.Name}.");
            var product = new BarProduct
            {
                BusinessUnitId = bu.Id, OfficeLocation = bu.OfficeLocation, BusinessUnitName = bu.Name,
                LocationId = station.LocationId, DefaultStationId = station.Id,
                Code = code, Name = item.Name, Category = item.Category, PriceTzs = selected,
                MainStoreUnits = 0, FrontBarUnits = 0, FrontBarOpenMl = 0,
                UnitType = item.Unit, VolumeMl = item.Ml, UnitsPerCrate = 1, MinReorderPoint = 0,
                RequiresEmptyBottleReturn = false, TrackingMode = item.Service
                    ? BarProductTrackingMode.PortionOrService : BarProductTrackingMode.CrateAndUnit
            };
            db.BarProducts.Add(product);
            if (!item.Service)
                db.StationStockBalances.Add(new StationStockBalance { BusinessUnitId = bu.Id,
                    BarStationId = station.Id, BarProductId = product.Id, MinReorderPoint = 0 });
            added++;
        }
        if (added > 0) await db.SaveChangesAsync(ct);
        return new { venue = bu.Name, preview, added };
    }

    [HttpPost("stock-sheet/issue")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> IssueSheet(SheetRequest request, CancellationToken ct)
    {
        var station = await SheetStation(request, ct);
        var units = request.Units;
        if (units == null || units.Count is < 1 or > 40 || units.Values.Any(q => q <= 0))
            return BadRequest(new { message = "Enter positive quantities for up to 40 products." });
        await SheetPin(request, "BAR_BATCH_DISPATCH");
        var actor = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == GetCurrentUserId(), ct);
        var ids = units.Keys.ToArray();
        await using var tx = await ((DbContext)_db).Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var products = await _db.BarProducts.Where(p => ids.Contains(p.Id) && p.BusinessUnitId == station.BusinessUnitId
            && p.DefaultStationId == station.Id && p.IsActive && !p.IsDeleted && p.TrackingMode != BarProductTrackingMode.PortionOrService).ToListAsync(ct);
        if (products.Count != ids.Length || await _db.BarRestockTransfers.AnyAsync(t =>
            t.BarStationId == station.Id && ids.Contains(t.BarProductId) &&
            (t.Status == BarRestockStatus.Pending || t.Status == BarRestockStatus.Dispatched), ct))
            return Conflict(new { message = "Refresh stock and finish any pending deliveries for these products first." });
        foreach (var p in products)
        {
            var qty = units[p.Id];
            if (qty > p.MainStoreUnits) return Conflict(new { message = $"{p.Name}: only {p.MainStoreUnits} available." });
            p.DispatchFromMainStore(qty);
            var transfer = new BarRestockTransfer
            {
                BusinessUnitId = p.BusinessUnitId, BarStationId = station.Id, BarProductId = p.Id,
                TransferCode = "RST-" + Guid.NewGuid().ToString("N")[..16], RequestedUnits = qty, IssuedUnits = qty,
                RequestedByUserId = actor.Id, RequestedByName = actor.FullName, DispatchedByUserId = actor.Id,
                DispatchedByName = actor.FullName, DispatchedAt = DateTime.UtcNow, Status = BarRestockStatus.Dispatched
            };
            _db.BarRestockTransfers.Add(transfer);
            _db.BarStockMovements.Add(new BarStockMovement
            {
                BusinessUnitId = p.BusinessUnitId, BarProductId = p.Id, LocationId = p.LocationId,
                MovementType = BarStockMovementType.TransferToFrontBar, DeltaMainStoreUnits = -qty,
                BalanceMainStoreAfter = p.MainStoreUnits, BalanceFrontBarAfter = p.FrontBarUnits,
                BalanceOpenMlAfter = p.FrontBarOpenMl, UnitCostTzs = p.CostPriceTzs,
                PerformedByUserId = actor.Id, ReferenceCode = transfer.TransferCode, ReferenceEntityId = transfer.Id,
                Notes = $"Sent to {station.Name} · awaiting receipt"
            });
        }
        await _db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return Ok(new { dispatched = products.Count });
    }

    [HttpGet("stock-sheet")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> DailySheet(Guid businessUnitId, CancellationToken ct)
    {
        var unit = await ScopeAsync(businessUnitId);
        // 10:00 EAT is 07:00 UTC. Show sealed units across all counters.
        var start = DateTime.UtcNow.AddHours(-7).Date.AddHours(7);
        var moves = await _db.BarStockMovements.AsNoTracking()
            .Where(m => m.BusinessUnitId == unit && m.CreatedAt >= start && m.CreatedAt < start.AddDays(1))
            .Select(m => new {m.BarProductId, m.MovementType, m.DeltaFrontBarUnits, m.DeltaMainStoreUnits})
            .ToListAsync(ct);
        var rows = moves.GroupBy(m => m.BarProductId).ToDictionary(g => g.Key, g => new
        {
            change = g.Sum(m => m.DeltaFrontBarUnits),
            received = g.Where(m => m.MovementType == BarStockMovementType.TransferToFrontBar).Sum(m => m.DeltaFrontBarUnits),
            issued = -g.Where(m => m.MovementType == BarStockMovementType.TransferToFrontBar).Sum(m => m.DeltaMainStoreUnits),
            deliveries = g.Where(m => m.MovementType == BarStockMovementType.PurchaseReceive).Sum(m => m.DeltaMainStoreUnits),
            sold = -g.Where(m => m.MovementType is BarStockMovementType.DirectSale or BarStockMovementType.RecipeDepletion).Sum(m => m.DeltaFrontBarUnits),
            spoil = -g.Where(m => m.MovementType == BarStockMovementType.WastageOrBreakage).Sum(m => m.DeltaFrontBarUnits),
            variance = g.Where(m => m.MovementType == BarStockMovementType.BlindAuditVariance).Sum(m => m.DeltaFrontBarUnits)
        });
        var balances = await _db.StationStockBalances.AsNoTracking().Where(b => b.BusinessUnitId == unit)
            .GroupBy(b => b.BarProductId).Select(g => new { id = g.Key, qty = g.Sum(b => b.SealedUnits) })
            .ToDictionaryAsync(b => b.id, b => b.qty, ct);
        return Ok(new { start, rows, balances });
    }
}
