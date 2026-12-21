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

    public record SheetCountLine(Guid ProductId, int Closing, string? Remarks);
    public record SaveSheetCountsRequest(Guid BusinessUnitId, string? StationId, string? Pin, bool Finish, List<SheetCountLine> Counts);

    [HttpGet("stock-sheet")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> DailySheet(
        Guid businessUnitId,
        [FromQuery] string? stationId = null,
        [FromQuery] DateTime? fromUtc = null,
        [FromQuery] DateTime? toUtc = null,
        CancellationToken ct = default)
    {
        var unit = await ScopeAsync(businessUnitId);
        // Default business day window: 10:00 EAT (07:00 UTC) to +24h.
        var defaultStart = DateTime.UtcNow.AddHours(-7).Date.AddHours(7);
        var start = fromUtc.HasValue ? DateTime.SpecifyKind(fromUtc.Value, DateTimeKind.Utc) : defaultStart;
        var end = toUtc.HasValue ? DateTime.SpecifyKind(toUtc.Value, DateTimeKind.Utc) : start.AddDays(1);
        if (end <= start) end = start.AddDays(1);

        var normalizedKey = string.IsNullOrWhiteSpace(stationId) ? "ALL" : stationId.Trim();
        var isMainStore = string.Equals(normalizedKey, "MAIN_STORE", StringComparison.OrdinalIgnoreCase);
        Guid? selectedStationGuid = !isMainStore && Guid.TryParse(normalizedKey, out var sg) ? sg : null;

        var stations = await _db.BarStations.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit && s.IsActive)
            .OrderBy(s => s.Code).ThenBy(s => s.Name)
            .ToListAsync(ct);

        string stationName = isMainStore
            ? "MAIN STORE"
            : selectedStationGuid.HasValue
                ? (stations.FirstOrDefault(s => s.Id == selectedStationGuid.Value)?.Name ?? "COUNTER")
                : "ALL COUNTERS";

        var moves = await _db.BarStockMovements.AsNoTracking()
            .Where(m => m.BusinessUnitId == unit && m.CreatedAt >= start && m.CreatedAt < end)
            .OrderBy(m => m.CreatedAt)
            .Select(m => new
            {
                m.BarProductId,
                m.MovementType,
                m.DeltaFrontBarUnits,
                m.DeltaMainStoreUnits,
                m.Notes,
                m.CreatedAt
            })
            .ToListAsync(ct);

        // Legacy dictionary for existing DailyStockSheet consumers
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

        var stationBalances = await _db.StationStockBalances.AsNoTracking()
            .Where(b => b.BusinessUnitId == unit)
            .ToListAsync(ct);

        var balances = stationBalances
            .GroupBy(b => b.BarProductId)
            .ToDictionary(g => g.Key, g => g.Sum(b => b.SealedUnits));

        var balanceByStationProduct = selectedStationGuid.HasValue
            ? stationBalances.Where(b => b.BarStationId == selectedStationGuid.Value)
                .GroupBy(b => b.BarProductId)
                .ToDictionary(g => g.Key, g => g.Sum(b => b.SealedUnits))
            : balances;

        var products = await _db.BarProducts.AsNoTracking()
            .Where(p => p.BusinessUnitId == unit && !p.IsDeleted)
            .OrderBy(p => p.Category).ThenBy(p => p.Name)
            .ToListAsync(ct);

        var movesByProduct = moves.GroupBy(m => m.BarProductId)
            .ToDictionary(g => g.Key, g => g.ToList());

        var items = new List<object>(products.Count);
        decimal openingValue = 0m, purchasesValue = 0m, transfersValue = 0m, breakageValue = 0m;
        decimal closingValue = 0m, expectedSalesTotal = 0m, posSalesTotal = 0m, cogsTotal = 0m;
        decimal shortageSp = 0m, excessSp = 0m;

        int rowIdx = 1;
        foreach (var p in products)
        {
            var hasStationBal = selectedStationGuid.HasValue && balanceByStationProduct.ContainsKey(p.Id);
            if (selectedStationGuid.HasValue && p.DefaultStationId != selectedStationGuid.Value && !hasStationBal)
            {
                continue;
            }

            var pm = movesByProduct.TryGetValue(p.Id, out var list) ? list : [];

            int purch = pm.Where(m => m.MovementType == BarStockMovementType.PurchaseReceive)
                .Sum(m => m.DeltaMainStoreUnits);
            int receive = pm.Where(m => m.MovementType is BarStockMovementType.TransferToFrontBar or BarStockMovementType.InterVenueTransferIn)
                .Sum(m => isMainStore ? m.DeltaMainStoreUnits : m.DeltaFrontBarUnits);
            int issue = pm.Where(m => m.MovementType is BarStockMovementType.TransferToFrontBar or BarStockMovementType.InterVenueTransferOut)
                .Sum(m => isMainStore ? Math.Max(0, -m.DeltaMainStoreUnits) : 0);
            int prep = pm.Where(m => m.MovementType is BarStockMovementType.StockAdjustment or BarStockMovementType.InitialStock)
                .Sum(m => isMainStore ? m.DeltaMainStoreUnits : m.DeltaFrontBarUnits);
            int sales = pm.Where(m => m.MovementType == BarStockMovementType.DirectSale)
                .Sum(m => Math.Max(0, -(isMainStore ? m.DeltaMainStoreUnits : m.DeltaFrontBarUnits)));
            int recipe = pm.Where(m => m.MovementType == BarStockMovementType.RecipeDepletion)
                .Sum(m => Math.Max(0, -(isMainStore ? m.DeltaMainStoreUnits : m.DeltaFrontBarUnits)));
            int breaks = pm.Where(m => m.MovementType == BarStockMovementType.WastageOrBreakage)
                .Sum(m => Math.Max(0, -(isMainStore ? m.DeltaMainStoreUnits : m.DeltaFrontBarUnits)));
            int auditVar = pm.Where(m => m.MovementType == BarStockMovementType.BlindAuditVariance)
                .Sum(m => isMainStore ? m.DeltaMainStoreUnits : m.DeltaFrontBarUnits);

            if (isMainStore)
            {
                receive = pm.Where(m => m.MovementType == BarStockMovementType.InterVenueTransferIn)
                    .Sum(m => Math.Max(0, m.DeltaMainStoreUnits));
            }
            else
            {
                purch = 0; // Purchases enter Main Store first.
                receive = pm.Where(m => m.MovementType == BarStockMovementType.TransferToFrontBar)
                    .Sum(m => Math.Max(0, m.DeltaFrontBarUnits));
            }

            int systemBal = isMainStore
                ? p.MainStoreUnits
                : (balanceByStationProduct.TryGetValue(p.Id, out var sb) ? sb : p.FrontBarUnits);

            int open = systemBal - purch - receive + issue - prep + sales + recipe + breaks - auditVar;
            int total = open + purch + receive - issue + prep;
            int closing = systemBal;
            int variance = systemBal - closing;
            string remarks = pm.LastOrDefault(m => m.MovementType == BarStockMovementType.BlindAuditVariance && !string.IsNullOrWhiteSpace(m.Notes))?.Notes ?? string.Empty;

            decimal cost = p.CostPriceTzs;
            decimal sell = p.PriceTzs;
            decimal stkSalesTzs = Math.Max(0, total - breaks - closing) * sell;
            decimal posSalesTzs = sales * sell;

            openingValue += Math.Max(0, open) * cost;
            purchasesValue += Math.Max(0, purch) * cost;
            transfersValue += Math.Max(0, receive) * cost;
            breakageValue += Math.Max(0, breaks) * cost;
            closingValue += Math.Max(0, closing) * cost;
            expectedSalesTotal += stkSalesTzs;
            posSalesTotal += posSalesTzs;
            cogsTotal += Math.Max(0, sales + recipe) * cost;

            var codeDigits = Regex.Match(p.Code ?? string.Empty, @"\d+$").Value;
            var shortId = !string.IsNullOrEmpty(codeDigits) ? codeDigits.TrimStart('0') : rowIdx.ToString();
            if (string.IsNullOrEmpty(shortId)) shortId = rowIdx.ToString();

            items.Add(new
            {
                id = p.Id,
                code = p.Code,
                shortId,
                name = p.Name,
                category = p.Category,
                unit = p.UnitType,
                costPriceTzs = cost,
                sellingPriceTzs = sell,
                isActive = p.IsActive,
                minReorderPoint = p.MinReorderPoint,
                stationId = selectedStationGuid ?? p.DefaultStationId,
                trackingMode = p.TrackingMode.ToString(),
                open,
                purch,
                receive,
                issue,
                prep,
                total,
                sales,
                recipe,
                breaks,
                system = systemBal,
                closing,
                variance,
                remarks,
                stkSalesTzs,
                posSalesTzs
            });
            rowIdx++;
        }

        decimal totalOpeningValue = openingValue + purchasesValue + transfersValue;
        decimal grossMarginPct = posSalesTotal > 0 ? Math.Round(((posSalesTotal - cogsTotal) / posSalesTotal) * 100m, 3) : 0m;
        var lastUpdatedUtc = moves.Count > 0 ? moves[^1].CreatedAt : DateTime.UtcNow;

        return Ok(new
        {
            start,
            rows,
            balances,
            stationName,
            stationKey = isMainStore ? "MAIN_STORE" : (selectedStationGuid?.ToString() ?? "ALL"),
            fromUtc = start,
            toUtc = end,
            lastUpdatedUtc,
            items,
            summary = new
            {
                openingValueTzs = openingValue,
                purchasesValueTzs = purchasesValue,
                transfersValueTzs = transfersValue,
                totalOpeningValueTzs = totalOpeningValue,
                breakageValueTzs = breakageValue,
                closingValueTzs = closingValue,
                cogsTzs = cogsTotal,
                expectedSalesTzs = expectedSalesTotal,
                posSalesTzs = posSalesTotal,
                grossMarginPercent = grossMarginPct,
                shortageSpTzs = shortageSp,
                excessSpTzs = excessSp
            }
        });
    }

    [HttpPost("stock-sheet/save-counts")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> SaveSheetCounts(SaveSheetCountsRequest request, CancellationToken ct)
    {
        var unit = await ScopeAsync(request.BusinessUnitId)
            ?? throw new UnauthorizedAccessException("Select an authorized business unit.");
        if (request.Counts == null || request.Counts.Count == 0)
            return BadRequest(new { message = "No closing counts supplied." });
        if (request.Counts.Any(c => c.Closing < 0))
            return BadRequest(new { message = "Closing counts cannot be negative." });

        var isMainStore = string.Equals(request.StationId?.Trim(), "MAIN_STORE", StringComparison.OrdinalIgnoreCase);
        Guid? stationGuid = !isMainStore && Guid.TryParse(request.StationId, out var sg) ? sg : null;

        if (!isMainStore && !stationGuid.HasValue)
            return BadRequest(new { message = "Select a specific counter or MAIN_STORE before saving closing counts." });

        if (request.Finish)
        {
            await ConfirmAsync(unit, request.Pin, "BAR_STOCK_SHEET_FINISH", stationGuid ?? unit,
                UserRole.MainStoreManager, UserRole.BarOperationsManager, UserRole.GroupBarManager,
                UserRole.ManagingDirector, UserRole.DirectorOfOperations, UserRole.ExecutiveOwner);
        }

        var actor = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == GetCurrentUserId(), ct);
        var productIds = request.Counts.Select(c => c.ProductId).Distinct().ToArray();

        await using var tx = await ((DbContext)_db).Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var products = await _db.BarProducts
            .Where(p => p.BusinessUnitId == unit && !p.IsDeleted && productIds.Contains(p.Id))
            .ToDictionaryAsync(p => p.Id, ct);

        var stationBalances = !isMainStore
            ? await _db.StationStockBalances
                .Where(b => b.BusinessUnitId == unit && productIds.Contains(b.BarProductId))
                .ToListAsync(ct)
            : [];

        int adjusted = 0;
        var now = DateTime.UtcNow;

        foreach (var line in request.Counts)
        {
            if (!products.TryGetValue(line.ProductId, out var product)) continue;

            if (isMainStore)
            {
                var diff = line.Closing - product.MainStoreUnits;
                if (diff == 0 && string.IsNullOrWhiteSpace(line.Remarks)) continue;

                product.MainStoreUnits = line.Closing;
                product.UpdatedAt = now;
                _db.BarStockMovements.Add(new BarStockMovement
                {
                    BusinessUnitId = unit,
                    BarProductId = product.Id,
                    LocationId = product.LocationId,
                    MovementType = BarStockMovementType.BlindAuditVariance,
                    DeltaMainStoreUnits = diff,
                    BalanceMainStoreAfter = product.MainStoreUnits,
                    BalanceFrontBarAfter = product.FrontBarUnits,
                    BalanceOpenMlAfter = product.FrontBarOpenMl,
                    UnitCostTzs = product.CostPriceTzs,
                    PerformedByUserId = actor.Id,
                    ReferenceCode = $"SHT-{now:yyyyMMddHHmm}",
                    Notes = string.IsNullOrWhiteSpace(line.Remarks) ? "Stock sheet closing count (Main Store)" : line.Remarks.Trim(),
                    CreatedAt = now
                });
                adjusted++;
            }
            else if (stationGuid.HasValue)
            {
                var pBals = stationBalances.Where(b => b.BarProductId == product.Id).ToList();
                var bal = pBals.FirstOrDefault(b => b.BarStationId == stationGuid.Value);
                var currentSealed = bal?.SealedUnits ?? 0;
                var diff = line.Closing - currentSealed;
                if (diff == 0 && string.IsNullOrWhiteSpace(line.Remarks)) continue;

                if (bal == null)
                {
                    bal = new StationStockBalance
                    {
                        BusinessUnitId = unit,
                        BarStationId = stationGuid.Value,
                        BarProductId = product.Id,
                        SealedUnits = line.Closing,
                        MinReorderPoint = product.MinReorderPoint,
                        UpdatedAt = now
                    };
                    _db.StationStockBalances.Add(bal);
                    stationBalances.Add(bal);
                }
                else
                {
                    bal.SealedUnits = line.Closing;
                    bal.UpdatedAt = now;
                }

                var newFrontTotal = stationBalances.Where(b => b.BarProductId == product.Id).Sum(b => b.SealedUnits);
                var frontDelta = newFrontTotal - product.FrontBarUnits;
                product.FrontBarUnits = newFrontTotal;
                product.UpdatedAt = now;

                _db.BarStockMovements.Add(new BarStockMovement
                {
                    BusinessUnitId = unit,
                    BarProductId = product.Id,
                    LocationId = product.LocationId,
                    MovementType = BarStockMovementType.BlindAuditVariance,
                    DeltaFrontBarUnits = frontDelta,
                    BalanceMainStoreAfter = product.MainStoreUnits,
                    BalanceFrontBarAfter = product.FrontBarUnits,
                    BalanceOpenMlAfter = product.FrontBarOpenMl,
                    UnitCostTzs = product.CostPriceTzs,
                    PerformedByUserId = actor.Id,
                    ReferenceCode = $"SHT-{now:yyyyMMddHHmm}",
                    Notes = string.IsNullOrWhiteSpace(line.Remarks) ? "Stock sheet closing count" : line.Remarks.Trim(),
                    CreatedAt = now
                });
                adjusted++;
            }
        }

        await _db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return Ok(new { adjusted, finished = request.Finish, savedAtUtc = now });
    }
}
