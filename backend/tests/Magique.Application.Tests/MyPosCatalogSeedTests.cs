using Magique.Api.Services;
using Magique.Application.Common.Sync;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Sync;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Tests;

public class MyPosCatalogSeedTests
{
    private static MagiqueDbContext CreateDb(string name)
    {
        var syncOpts = new SyncOptions { Enabled = true, NodeId = "online-hub", NodeRole = SyncNodeRoles.OnlineHub };
        var opts = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(name)
            .AddInterceptors(new SyncOutboxSaveChangesInterceptor(syncOpts))
            .Options;
        return new MagiqueDbContext(opts);
    }

    [Fact]
    public async Task SeedAsync_MatchesByName_NoDuplicates_EmitsOutbox_AndIsIdempotent()
    {
        await using var db = CreateDb(nameof(SeedAsync_MatchesByName_NoDuplicates_EmitsOutbox_AndIsIdempotent));

        var bu = new BusinessUnit { Code = "MQ-MAGICA", Name = "Magical Lounge", Category = "HospitalityBar", IsActive = true };
        var mainBar = new BarStation { BusinessUnitId = bu.Id, Code = "MAIN-BAR", Name = "Main Bar", StationType = BarStationType.LocalBeerAndSoda, TracksStock = true, IsActive = true };
        var spiritsBar = new BarStation { BusinessUnitId = bu.Id, Code = "SPIRITS-BAR", Name = "Spirits", StationType = BarStationType.Spirits, TracksStock = true, IsActive = true };
        var kitchen = new BarStation { BusinessUnitId = bu.Id, Code = "STN-401282", Name = "JIKONI", StationType = BarStationType.Kitchen, TracksStock = false, IsActive = true };
        db.BusinessUnits.Add(bu);
        db.BarStations.AddRange(mainBar, spiritsBar, kitchen);

        // Existing product with MGL code that does NOT correspond to MyPOS ID 20
        var existingBeer = new BarProduct
        {
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            Code = "MGL-0999",
            Name = "Castle Lite 350 ml",
            Category = "BEERS LOCAL",
            DefaultStationId = mainBar.Id,
            PriceTzs = 2500m,
            CostPriceTzs = 0m,
            MainStoreUnits = 0,
            FrontBarUnits = 0,
            MinReorderPoint = 0,
            IsActive = true
        };
        db.BarProducts.Add(existingBeer);
        await db.SaveChangesAsync();

        var items = new List<MyPosSeedItem>
        {
            new(20, "castle lite 350 ml", "BEERS LOCAL", "UNIT", 24, 1650m, 2500m, 30, 780, 204, false, false),
            new(38, "Hennessy vs 700mls", "BRANDY & COGNACS", "UNIT", 1, 140000m, 200000m, 5, 0, 12, false, false),
            new(250, "Chips", "SIDES", "PLATE", 1, 0m, 3000m, 0, 0, 99, true, true),
        };

        var seeder = new MyPosCatalogSeedService(db);

        // First real run
        var result1 = await seeder.SeedAsync(bu.Id, items, dryRun: false, CancellationToken.None);
        Assert.Equal(1, result1.MatchedExisting);
        Assert.Equal(2, result1.InsertedNew);
        Assert.Equal(1, result1.MetadataUpdated);
        Assert.Equal(2, result1.StockSeededProducts);
        Assert.True(result1.OutboxEventsCreated > 0);

        var products = await db.BarProducts.Where(p => p.BusinessUnitId == bu.Id).ToListAsync();
        Assert.Equal(3, products.Count); // Zero duplicates!

        var beer = products.Single(p => p.Id == existingBeer.Id);
        Assert.Equal(1650m, beer.CostPriceTzs);
        Assert.Equal(780, beer.MainStoreUnits);
        Assert.Equal(204, beer.FrontBarUnits);
        Assert.Equal(30, beer.MinReorderPoint);
        Assert.Equal(24, beer.UnitsPerCrate);

        var beerBal = await db.StationStockBalances.SingleAsync(b => b.BarProductId == beer.Id && b.BarStationId == mainBar.Id);
        Assert.Equal(204, beerBal.SealedUnits);

        var chips = products.Single(p => p.Name == "Chips");
        Assert.Equal(0, chips.FrontBarUnits); // Kitchen stock clamped to 0
        Assert.Equal(kitchen.Id, chips.DefaultStationId);
        Assert.Equal(BarProductTrackingMode.PortionOrService, chips.TrackingMode);

        var hennessy = products.Single(p => p.Name == "Hennessy vs 700mls");
        Assert.Equal(spiritsBar.Id, hennessy.DefaultStationId);
        Assert.Equal(12, hennessy.FrontBarUnits);

        // Verify MYPOS-SEED-OPENING movement exists
        var seedMoves = await db.BarStockMovements.Where(m => m.ReferenceCode == MyPosCatalogSeedService.OpeningSeedReference).ToListAsync();
        Assert.Equal(2, seedMoves.Count);

        // Verify outbox contains delta for beer
        var outbox = await db.SyncOutboxEvents.Where(e => e.EntityId == beer.Id.ToString() && e.Operation == SyncOperations.Update).ToListAsync();
        Assert.Contains(outbox, e => e.DeltaJson != null && e.DeltaJson.Contains("\"DeltaMainStoreUnits\":780"));

        // Simulate subsequent live sale
        beer.FrontBarUnits = 200;
        beerBal.SealedUnits = 200;
        await db.SaveChangesAsync();

        // Second run must be completely idempotent and NOT overwrite live sale!
        var result2 = await seeder.SeedAsync(bu.Id, items, dryRun: false, CancellationToken.None);
        Assert.Equal(3, result2.MatchedExisting);
        Assert.Equal(0, result2.InsertedNew);
        Assert.Equal(0, result2.StockSeededProducts);

        var beerAfter = await db.BarProducts.SingleAsync(p => p.Id == existingBeer.Id);
        Assert.Equal(200, beerAfter.FrontBarUnits);
    }
}
