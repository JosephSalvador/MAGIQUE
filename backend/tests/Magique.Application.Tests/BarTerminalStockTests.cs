using Magique.Application.Features.Bar;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Tests;

public class BarTerminalStockTests
{
    [Fact]
    public async Task UnreservedDeficitSurvivesSaveAndDelivery()
    {
        await using var db = Database();
        var stock = new StationStockBalance();
        db.StationStockBalances.Add(stock);
        stock.DeductWholeUnits(3);
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();
        stock = await db.StationStockBalances.SingleAsync();
        Assert.Equal(-3,stock.SealedUnits);
        stock.SealedUnits += 10;
        await db.SaveChangesAsync();
        Assert.Equal(7,stock.SealedUnits);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(2)]
    public async Task OfflineSalesAllowMissingOrExhaustedAllocationAndDeductStock(int allocated)
    {
        await using var db = Database();
        var unit = Guid.NewGuid();
        var station = Guid.NewGuid();
        var product = new BarProduct { BusinessUnitId = unit, Name = "Beer", DefaultStationId = station };
        var balance = new StationStockBalance { BusinessUnitId = unit, BarStationId = station,
            BarProductId = product.Id, SealedUnits = allocated, ReservedUnits = allocated };
        db.BarProducts.Add(product);
        db.StationStockBalances.Add(balance);
        if (allocated > 0) db.BarTerminalStockAllocations.Add(new BarTerminalStockAllocation {
            BusinessUnitId = unit, DeviceId = "A", BarProductId = product.Id,
            StationStockBalanceId = balance.Id, RemainingUnits = allocated });
        await db.SaveChangesAsync();
        var line = new BarOrderItem { BarProductId = product.Id, BarStationId = station,
            Quantity = 5, SaleMode = BarOrderItemSaleMode.WholeUnit };
        await BarTerminalStock.ConsumeAsync(db, unit, "A", line, "SALE", Guid.NewGuid(), default);
        await db.SaveChangesAsync();
        Assert.Equal(allocated - 5, balance.SealedUnits);
        Assert.Equal(0, balance.ReservedUnits);
        Assert.Equal(-5, (await db.BarStockMovements.SingleAsync()).DeltaFrontBarUnits);
        await BarTerminalStock.ConsumeAsync(db, unit, "A", line, "SALE", Guid.NewGuid(), default);
        Assert.Equal(allocated - 5, balance.SealedUnits);
        balance.SealedUnits += 10;
        await db.SaveChangesAsync();
        Assert.Equal(allocated + 5, balance.SealedUnits);
    }

    [Theory]
    [InlineData(0, 0, 1, false, true)]
    [InlineData(0, 0, 1, true, true)]
    [InlineData(3, 2, 2, true, true)]
    [InlineData(3, 2, 1, false, true)]
    [InlineData(-5, 8, 10, false, true)]
    [InlineData(0, 0, 0, false, false)]
    public void StockPolicyAllowsPositiveSaleAtAnyBalance(int total, int reserved, int required, bool emergency, bool expected)
        => Assert.Equal(expected, BarStockPolicy.CanSell(total, reserved, required, emergency));

    [Fact]
    public async Task MenuUsesConfiguredMeasuredSource()
    {
        await using var db = Database();
        var unit = Guid.NewGuid();
        var source = new BarProduct { BusinessUnitId = unit, Name = "Mbuzi", Category = "Malighafi", UnitType = "G" };
        var menu = new BarProduct { BusinessUnitId = unit, Name = "Mbuzi Choma", TrackingMode = BarProductTrackingMode.PortionOrService };
        db.BarProducts.AddRange(source, menu);
        db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Key = "bar.kitchen.link." + menu.Id,
            Value = System.Text.Json.JsonSerializer.Serialize(new BarStockPolicy.SourceLink(source.Id, 250)) });
        await db.SaveChangesAsync();
        var needs = await BarTerminalStock.NeedsAsync(db, new BarOrderItem { BarProductId = menu.Id, Quantity = 2 }, default);
        Assert.Equal((source.Id, 500m), Assert.Single(needs));
    }

    private static MagiqueDbContext Database(string? name = null) => new(new DbContextOptionsBuilder<MagiqueDbContext>()
        .UseInMemoryDatabase(name ?? Guid.NewGuid().ToString()).Options);

    [Fact]
    public async Task TwoTerminalsCannotSpendEachOthersAllocationAndReplayDoesNotDeductTwice()
    {
        await using var db = Database();
        var unit = Guid.NewGuid();
        var station = Guid.NewGuid();
        var product = new BarProduct { BusinessUnitId = unit, Name = "Beer", DefaultStationId = station, TotsPerBottle = 25 };
        var balance = new StationStockBalance { BusinessUnitId = unit, BarStationId = station, BarProductId = product.Id,
            SealedUnits = 10, ReservedUnits = 10 };
        db.BarProducts.Add(product);
        db.StationStockBalances.Add(balance);
        db.BarTerminalStockAllocations.AddRange(
            new BarTerminalStockAllocation { BusinessUnitId = unit, DeviceId = "A", BarProductId = product.Id, StationStockBalanceId = balance.Id, RemainingUnits = 4 },
            new BarTerminalStockAllocation { BusinessUnitId = unit, DeviceId = "B", BarProductId = product.Id, StationStockBalanceId = balance.Id, RemainingUnits = 6 });
        await db.SaveChangesAsync();
        var item = new BarOrderItem { BarProductId = product.Id, BarStationId = station, Quantity = 4, SaleMode = BarOrderItemSaleMode.WholeUnit };
        await BarTerminalStock.ConsumeAsync(db, unit, "A", item, "ORDER-A", Guid.NewGuid(), default);
        await db.SaveChangesAsync();
        Assert.Equal(6, balance.SealedUnits);
        Assert.Equal(6m, balance.ReservedUnits);
        await BarTerminalStock.ConsumeAsync(db, unit, "A", item, "ORDER-A", Guid.NewGuid(), default);
        Assert.Equal(6, balance.SealedUnits);
        await BarTerminalStock.ConsumeAsync(db, unit, "A",
            new BarOrderItem { BarProductId = product.Id, BarStationId = station, Quantity = 8 }, "ORDER-A2", Guid.NewGuid(), default);
        await db.SaveChangesAsync();
        Assert.Equal(-2, balance.SealedUnits);
        Assert.Equal(6, balance.ReservedUnits);
        Assert.Equal(2, await db.BarStockMovements.CountAsync());
        Assert.Equal(6m, (await db.BarTerminalStockAllocations.SingleAsync(a => a.DeviceId == "B")).RemainingUnits);
    }

    [Fact]
    public async Task ConcurrentReservationWritesCannotOverwriteEachOther()
    {
        var name = Guid.NewGuid().ToString();
        await using var first = Database(name);
        var balance = new StationStockBalance { SealedUnits = 10 };
        first.StationStockBalances.Add(balance);
        await first.SaveChangesAsync();
        await using var second = Database(name);
        var competing = await second.StationStockBalances.SingleAsync();
        balance.ReservedUnits = 7;
        competing.ReservedUnits = 7;
        await first.SaveChangesAsync();
        await Assert.ThrowsAsync<DbUpdateConcurrencyException>(() => second.SaveChangesAsync());
    }

    [Fact]
    public async Task NegativeStockCanCoexistWithAnotherDevicesReservation()
    {
        await using var db = Database();
        var balance = new StationStockBalance { SealedUnits = 10, ReservedUnits = 8 };
        db.StationStockBalances.Add(balance);
        await db.SaveChangesAsync();
        balance.SealedUnits = -3;
        await db.SaveChangesAsync();
        Assert.Equal(8, balance.ReservedUnits);
        balance.ReservedUnits = -1;
        await Assert.ThrowsAsync<InvalidOperationException>(() => db.SaveChangesAsync());
    }

    [Fact]
    public void TotSalesPreserveAnotherTerminalsWholeBottles()
    {
        var balance = new StationStockBalance { SealedUnits = 3, ReservedUnits = 2 };
        balance.DeductTotFraction(25, 25);
        Assert.Equal(2, balance.SealedUnits);
        balance.DeductTotFraction(76, 25);
        Assert.Equal(-1.04m, balance.TotalEquivalentUnits);
        Assert.Equal(2, balance.ReservedUnits);
    }

    [Fact]
    public async Task KitchenSalesConsumeOnlyOwnedPortions()
    {
        await using var db = Database();
        var unit = Guid.NewGuid();
        var product = new BarProduct { BusinessUnitId = unit, Category = "Food", TrackingMode = BarProductTrackingMode.PortionOrService };
        var batch = new KitchenBatch { BusinessUnitId = unit, BarProductId = product.Id, RemainingPortions = 10, ReservedPortions = 8 };
        db.BarProducts.Add(product);
        db.KitchenBatches.Add(batch);
        db.BarTerminalStockAllocations.Add(new BarTerminalStockAllocation { BusinessUnitId = unit, DeviceId = "A",
            BarProductId = product.Id, KitchenBatchId = batch.Id, RemainingUnits = 3 });
        db.BarTerminalStockAllocations.Add(new BarTerminalStockAllocation { BusinessUnitId = unit, DeviceId = "B",
            BarProductId = product.Id, KitchenBatchId = batch.Id, RemainingUnits = 5 });
        await db.SaveChangesAsync();
        var item = new BarOrderItem { BarProductId = product.Id, BarStationId = Guid.NewGuid(), Quantity = 3 };
        await BarTerminalStock.ConsumeAsync(db, unit, "A", item, "KITCHEN-A", Guid.NewGuid(), default);
        await db.SaveChangesAsync();
        Assert.Equal(7, batch.RemainingPortions);
        Assert.Equal(5, batch.ReservedPortions);
        Assert.Equal(3, (await db.KitchenPortionAllocations.SingleAsync()).Portions);
    }

    [Fact]
    public async Task LegacyAggregateDepletionCannotBypassStationReservation()
    {
        await using var db = Database();
        var product = new BarProduct { FrontBarUnits = 10 };
        db.BarProducts.Add(product);
        db.StationStockBalances.Add(new StationStockBalance { BarProductId = product.Id, SealedUnits = 10, ReservedUnits = 10 });
        await db.SaveChangesAsync();
        product.FrontBarUnits--;
        await Assert.ThrowsAsync<InvalidOperationException>(() => db.SaveChangesAsync());
    }
}
