using System.Text.RegularExpressions;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Services;

public sealed record MyPosSeedItem(
    int MyPosId,
    string Name,
    string Category,
    string UnitType,
    int UnitsPerCrate,
    decimal CostPriceTzs,
    decimal SellingPriceTzs,
    int MinReorderPoint,
    int MainStoreUnits,
    int FrontBarUnits,
    bool IsKitchen,
    bool IsService
);

public sealed record MyPosSeedResult(
    bool DryRun,
    Guid BusinessUnitId,
    string BusinessUnitCode,
    int InputItems,
    int MatchedExisting,
    int InsertedNew,
    int MetadataUpdated,
    int StockSeededProducts,
    int MainStoreStockSetCount,
    int FrontBarStockSetCount,
    int SkippedAlreadySeeded,
    int OutboxEventsCreated,
    int PriceDiffWarnings,
    IReadOnlyList<string> SamplePriceDiffs
);

public sealed class MyPosCatalogSeedService
{
    public const string OpeningSeedReference = "MYPOS-SEED-OPENING";

    private readonly MagiqueDbContext _db;

    public MyPosCatalogSeedService(MagiqueDbContext db)
    {
        _db = db;
    }

    public static string CatalogKey(string name) =>
        Regex.Replace((name ?? string.Empty).ToUpperInvariant(), "[^A-Z0-9]", string.Empty);

    public async Task<MyPosSeedResult> SeedAsync(
        Guid businessUnitId,
        IReadOnlyList<MyPosSeedItem> items,
        bool dryRun,
        CancellationToken ct)
    {
        var bu = await _db.BusinessUnits.AsNoTracking()
            .Where(b => b.Id == businessUnitId && !b.IsDeleted)
            .Select(b => new { b.Id, b.Code, b.Name, b.OfficeLocation })
            .SingleOrDefaultAsync(ct)
            ?? throw new InvalidOperationException($"BusinessUnit '{businessUnitId}' not found.");

        var isRelational = _db.Database.IsRelational();
        await using var tx = isRelational ? await _db.Database.BeginTransactionAsync(ct) : null;

        try
        {
            var outboxBefore = await _db.SyncOutboxEvents.AsNoTracking().CountAsync(ct);

            var stations = await _db.BarStations.AsNoTracking()
                .Where(s => s.BusinessUnitId == bu.Id && s.IsActive)
                .OrderBy(s => s.Code).ThenBy(s => s.Name).ThenBy(s => s.Id)
                .ToListAsync(ct);

            var stationById = stations.ToDictionary(s => s.Id);

            BarStation ResolveStation(MyPosSeedItem item)
            {
                if (item.IsKitchen)
                {
                    return stations.FirstOrDefault(s => s.StationType == BarStationType.Kitchen)
                        ?? stations.FirstOrDefault()
                        ?? throw new InvalidOperationException($"No active station configured for BU {bu.Code}.");
                }

                var isMainBarCat = item.Category.ToUpperInvariant() is
                    "BEERS LOCAL" or "BEERS IMPORTED" or "SOFT DRINKS" or "CIGARRETES" or "POOL TABLE";
                if (!isMainBarCat && item.Category.Equals("JUICE ZONE", StringComparison.OrdinalIgnoreCase) && !item.IsService)
                {
                    isMainBarCat = true;
                }

                if (isMainBarCat)
                {
                    return stations.FirstOrDefault(s => s.StationType == BarStationType.LocalBeerAndSoda && s.TracksStock)
                        ?? stations.FirstOrDefault(s => s.TracksStock)
                        ?? stations.First();
                }

                return stations.FirstOrDefault(s => s.StationType == BarStationType.Spirits && s.TracksStock)
                    ?? stations.FirstOrDefault(s => s.StationType == BarStationType.VipBar && s.TracksStock)
                    ?? stations.FirstOrDefault(s => s.StationType == BarStationType.LocalBeerAndSoda && s.TracksStock)
                    ?? stations.FirstOrDefault(s => s.TracksStock)
                    ?? stations.First();
            }

            var existingProducts = await _db.BarProducts
                .Where(p => p.BusinessUnitId == bu.Id && !p.IsDeleted)
                .ToListAsync(ct);

            var usedCodes = (await _db.BarProducts.IgnoreQueryFilters().AsNoTracking()
                .Where(p => p.BusinessUnitId == bu.Id)
                .Select(p => p.Code)
                .ToListAsync(ct))
                .ToHashSet(StringComparer.OrdinalIgnoreCase);

            var productByKey = existingProducts
                .GroupBy(p => CatalogKey(p.Name))
                .Where(g => !string.IsNullOrEmpty(g.Key))
                .ToDictionary(
                    g => g.Key,
                    g => g.OrderByDescending(p => p.IsActive).ThenBy(p => p.Code, StringComparer.OrdinalIgnoreCase).First(),
                    StringComparer.Ordinal);

            var balances = await _db.StationStockBalances
                .Where(b => b.BusinessUnitId == bu.Id)
                .ToListAsync(ct);

            var balancesByProduct = balances
                .GroupBy(b => b.BarProductId)
                .ToDictionary(g => g.Key, g => g.ToList());

            var alreadySeededProductIds = (await _db.BarStockMovements.AsNoTracking()
                .Where(m => m.BusinessUnitId == bu.Id && m.ReferenceCode == OpeningSeedReference)
                .Select(m => m.BarProductId)
                .Distinct()
                .ToListAsync(ct))
                .ToHashSet();

            var seenKeys = new HashSet<string>(StringComparer.Ordinal);
            int matchedExisting = 0;
            int insertedNew = 0;
            int metadataUpdated = 0;
            int stockSeededProducts = 0;
            int mainStoreStockSetCount = 0;
            int frontBarStockSetCount = 0;
            int skippedAlreadySeeded = 0;
            int priceDiffWarnings = 0;
            var samplePriceDiffs = new List<string>();
            var now = DateTime.UtcNow;

            foreach (var item in items)
            {
                var key = CatalogKey(item.Name);
                if (string.IsNullOrEmpty(key) || !seenKeys.Add(key))
                {
                    continue;
                }

                var targetStation = ResolveStation(item);
                var safeMainStore = Math.Max(0, item.MainStoreUnits);
                var safeFrontBar = item.IsKitchen ? 0 : Math.Max(0, item.FrontBarUnits);

                if (productByKey.TryGetValue(key, out var existing))
                {
                    matchedExisting++;
                    var metaChanged = false;

                    if (existing.CostPriceTzs <= 0 && item.CostPriceTzs > 0)
                    {
                        existing.CostPriceTzs = item.CostPriceTzs;
                        metaChanged = true;
                    }

                    if (existing.PriceTzs <= 0 && item.SellingPriceTzs > 0)
                    {
                        existing.PriceTzs = item.SellingPriceTzs;
                        metaChanged = true;
                    }
                    else if (item.SellingPriceTzs > 0 && Math.Abs(existing.PriceTzs - item.SellingPriceTzs) > 1m)
                    {
                        priceDiffWarnings++;
                        if (samplePriceDiffs.Count < 15)
                        {
                            samplePriceDiffs.Add($"{existing.Code} ({existing.Name}): DB={existing.PriceTzs:0} vs MyPOS={item.SellingPriceTzs:0}");
                        }
                    }

                    if (existing.MinReorderPoint == 0 && item.MinReorderPoint > 0)
                    {
                        existing.MinReorderPoint = item.MinReorderPoint;
                        metaChanged = true;
                    }

                    if (existing.UnitsPerCrate <= 1 && item.UnitsPerCrate > 1)
                    {
                        existing.UnitsPerCrate = item.UnitsPerCrate;
                        metaChanged = true;
                    }

                    if (metaChanged)
                    {
                        existing.UpdatedAt = now;
                        metadataUpdated++;
                    }

                    var alreadySeeded = alreadySeededProductIds.Contains(existing.Id);
                    if (alreadySeeded)
                    {
                        skippedAlreadySeeded++;
                        continue;
                    }

                    var deltaMain = 0;
                    var deltaBar = 0;
                    var didSeedStock = false;

                    if (safeMainStore > 0 && existing.MainStoreUnits != safeMainStore)
                    {
                        deltaMain = safeMainStore - existing.MainStoreUnits;
                        existing.MainStoreUnits = safeMainStore;
                        existing.UpdatedAt = now;
                        mainStoreStockSetCount++;
                        didSeedStock = true;
                    }

                    if (!item.IsKitchen && safeFrontBar > 0)
                    {
                        var barStation = existing.DefaultStationId.HasValue
                            && stationById.TryGetValue(existing.DefaultStationId.Value, out var ds)
                            && ds.TracksStock
                            ? ds
                            : (targetStation.TracksStock ? targetStation : null);

                        if (barStation != null)
                        {
                            if (!balancesByProduct.TryGetValue(existing.Id, out var pBals))
                            {
                                pBals = [];
                                balancesByProduct[existing.Id] = pBals;
                            }

                            var bal = pBals.FirstOrDefault(b => b.BarStationId == barStation.Id);
                            if (bal == null)
                            {
                                bal = new StationStockBalance
                                {
                                    BusinessUnitId = bu.Id,
                                    BarStationId = barStation.Id,
                                    BarProductId = existing.Id,
                                    SealedUnits = safeFrontBar,
                                    MinReorderPoint = existing.MinReorderPoint,
                                    UpdatedAt = now
                                };
                                _db.StationStockBalances.Add(bal);
                                pBals.Add(bal);
                            }
                            else if (bal.SealedUnits != safeFrontBar)
                            {
                                bal.SealedUnits = safeFrontBar;
                                bal.UpdatedAt = now;
                            }

                            var newTotalBar = pBals.Sum(b => b.SealedUnits);
                            if (existing.FrontBarUnits != newTotalBar)
                            {
                                deltaBar = newTotalBar - existing.FrontBarUnits;
                                existing.FrontBarUnits = newTotalBar;
                                existing.UpdatedAt = now;
                            }

                            frontBarStockSetCount++;
                            didSeedStock = true;
                        }
                    }

                    if (didSeedStock)
                    {
                        stockSeededProducts++;
                        _db.BarStockMovements.Add(new BarStockMovement
                        {
                            BusinessUnitId = bu.Id,
                            BarProductId = existing.Id,
                            LocationId = existing.LocationId,
                            MovementType = BarStockMovementType.InitialStock,
                            DeltaMainStoreUnits = deltaMain,
                            DeltaFrontBarUnits = deltaBar,
                            BalanceMainStoreAfter = existing.MainStoreUnits,
                            BalanceFrontBarAfter = existing.FrontBarUnits,
                            BalanceOpenMlAfter = existing.FrontBarOpenMl,
                            UnitCostTzs = existing.CostPriceTzs,
                            ReferenceCode = OpeningSeedReference,
                            Notes = "MyPOS v5.8 opening stock import",
                            CreatedAt = now
                        });
                        alreadySeededProductIds.Add(existing.Id);
                    }

                    continue;
                }

                // New product — generate unique code
                var baseCode = $"MYP-{item.MyPosId:D4}";
                var code = baseCode;
                var suffix = 2;
                while (usedCodes.Contains(code))
                {
                    code = $"{baseCode}-{suffix++}";
                }
                usedCodes.Add(code);

                var trackingMode = item.IsService
                    ? BarProductTrackingMode.PortionOrService
                    : BarProductTrackingMode.CrateAndUnit;

                var product = new BarProduct
                {
                    BusinessUnitId = bu.Id,
                    BusinessUnitName = bu.Name,
                    OfficeLocation = bu.OfficeLocation,
                    LocationId = targetStation.LocationId,
                    DefaultStationId = targetStation.Id,
                    Code = code,
                    Name = item.Name.Trim(),
                    Category = item.Category.Trim(),
                    UnitType = string.IsNullOrWhiteSpace(item.UnitType) ? "UNIT" : item.UnitType.Trim().ToUpperInvariant(),
                    TrackingMode = trackingMode,
                    VolumeMl = item.IsService ? 0 : 750,
                    UnitsPerCrate = Math.Max(1, item.UnitsPerCrate),
                    CostPriceTzs = Math.Max(0, item.CostPriceTzs),
                    PriceTzs = Math.Max(0, item.SellingPriceTzs),
                    MinReorderPoint = Math.Max(0, item.MinReorderPoint),
                    MainStoreUnits = safeMainStore,
                    FrontBarUnits = safeFrontBar,
                    FrontBarOpenMl = 0,
                    RequiresEmptyBottleReturn = false,
                    IsActive = true,
                    IsDeleted = false,
                    CreatedAt = now,
                    UpdatedAt = now
                };

                _db.BarProducts.Add(product);
                productByKey[key] = product;
                insertedNew++;

                if (!item.IsKitchen && targetStation.TracksStock)
                {
                    var bal = new StationStockBalance
                    {
                        BusinessUnitId = bu.Id,
                        BarStationId = targetStation.Id,
                        BarProductId = product.Id,
                        SealedUnits = safeFrontBar,
                        MinReorderPoint = product.MinReorderPoint,
                        UpdatedAt = now
                    };
                    _db.StationStockBalances.Add(bal);
                    if (safeFrontBar > 0) frontBarStockSetCount++;
                }

                if (safeMainStore > 0) mainStoreStockSetCount++;

                if (safeMainStore > 0 || safeFrontBar > 0)
                {
                    stockSeededProducts++;
                    _db.BarStockMovements.Add(new BarStockMovement
                    {
                        BusinessUnitId = bu.Id,
                        BarProductId = product.Id,
                        LocationId = product.LocationId,
                        MovementType = BarStockMovementType.InitialStock,
                        DeltaMainStoreUnits = safeMainStore,
                        DeltaFrontBarUnits = safeFrontBar,
                        BalanceMainStoreAfter = product.MainStoreUnits,
                        BalanceFrontBarAfter = product.FrontBarUnits,
                        BalanceOpenMlAfter = 0,
                        UnitCostTzs = product.CostPriceTzs,
                        ReferenceCode = OpeningSeedReference,
                        Notes = "MyPOS v5.8 opening stock import",
                        CreatedAt = now
                    });
                    alreadySeededProductIds.Add(product.Id);
                }
            }

            await _db.SaveChangesAsync(ct);

            var outboxAfter = await _db.SyncOutboxEvents.AsNoTracking().CountAsync(ct);
            var outboxCreated = Math.Max(0, outboxAfter - outboxBefore);

            if (dryRun)
            {
                if (tx != null) await tx.RollbackAsync(ct);
            }
            else
            {
                if (tx != null) await tx.CommitAsync(ct);
            }

            return new MyPosSeedResult(
                DryRun: dryRun,
                BusinessUnitId: bu.Id,
                BusinessUnitCode: bu.Code,
                InputItems: items.Count,
                MatchedExisting: matchedExisting,
                InsertedNew: insertedNew,
                MetadataUpdated: metadataUpdated,
                StockSeededProducts: stockSeededProducts,
                MainStoreStockSetCount: mainStoreStockSetCount,
                FrontBarStockSetCount: frontBarStockSetCount,
                SkippedAlreadySeeded: skippedAlreadySeeded,
                OutboxEventsCreated: outboxCreated,
                PriceDiffWarnings: priceDiffWarnings,
                SamplePriceDiffs: samplePriceDiffs
            );
        }
        catch
        {
            if (tx != null) await tx.RollbackAsync(ct);
            throw;
        }
    }
}
