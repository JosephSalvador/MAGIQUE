using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Magique.Application.Features.Bar;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Persistence.Services;
using Magique.Infrastructure.Security;
using Xunit;

namespace Magique.Application.Tests;

public class MultiCounterBarHospitalityTests
{
    private static MagiqueDbContext CreateDb()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options;
        return new MagiqueDbContext(options);
    }

    private static SecurityAuditService CreateAudit(MagiqueDbContext db) =>
        new(db, new HttpContextAccessor(), NullLogger<SecurityAuditService>.Instance);

    private static async Task<(Guid buId, EmployeeUser manager, BarStation stnBeer, BarStation stnSpirits, BarStation stnJiko, BarStation stnShisha, VenueTable mainTable, VenueTable vipTable, BarProduct kili, BarProduct hennessy, BarProduct kuku, BarProduct shisha)> SeedLoungeAsync(MagiqueDbContext db)
    {
        var bu = new BusinessUnit { Code = "MQ-LNG", Name = "Magique Luxury Lounge Ltd", BusinessType = "Hospitality" };
        var manager = new EmployeeUser
        {
            EmployeeCode = "EMP-201",
            FullName = "Baraka Mushi",
            Email = "baraka@magique.co.tz",
            Role = UserRole.BarOperationsManager,
            AccountStatus = AccountStatus.Active,
            BusinessUnitId = bu.Id
        };

        var stnBeer = new BarStation { BusinessUnitId = bu.Id, Code = "STN-BEER", Name = "Local Beer & Soda", StationType = BarStationType.LocalBeerAndSoda, TracksStock = true };
        var stnSpirits = new BarStation { BusinessUnitId = bu.Id, Code = "STN-SPIRITS", Name = "Pombe Kali", StationType = BarStationType.Spirits, TracksStock = true };
        var stnJiko = new BarStation { BusinessUnitId = bu.Id, Code = "STN-JIKO", Name = "Jiko", StationType = BarStationType.Kitchen, IsIndependentSettlement = true, OperatorOrVendorName = "Kitchen Ops", TracksStock = false };
        var stnShisha = new BarStation { BusinessUnitId = bu.Id, Code = "STN-SHISHA", Name = "Shisha VIP", StationType = BarStationType.Shisha, IsIndependentSettlement = true, OperatorOrVendorName = "Shisha Partner", TracksStock = false };

        var mainZone = new VenueZone { BusinessUnitId = bu.Id, Code = "ZN-MAIN", Name = "Main Floor", PaymentMode = BarPaymentMode.PayFirst };
        var vipZone = new VenueZone { BusinessUnitId = bu.Id, Code = "ZN-VIP", Name = "VIP Lounge", PaymentMode = BarPaymentMode.OpenTab, MaxTabLimitTzs = 1_000_000m };
        var mainTable = new VenueTable { BusinessUnitId = bu.Id, VenueZoneId = mainZone.Id, Label = "T-01" };
        var vipTable = new VenueTable { BusinessUnitId = bu.Id, VenueZoneId = vipZone.Id, Label = "VIP-01" };

        var kili = new BarProduct
        {
            BusinessUnitId = bu.Id, DefaultStationId = stnBeer.Id, Code = "BEV-KIL", Name = "Kilimanjaro Lager 500ml",
            Category = "Beer", UnitType = "BTL", TrackingMode = BarProductTrackingMode.CrateAndUnit,
            UnitsPerCrate = 24, CostPriceTzs = 3500m, PriceTzs = 6000m, MainStoreUnits = 48, FrontBarUnits = 24, MinReorderPoint = 12
        };
        var hennessy = new BarProduct
        {
            BusinessUnitId = bu.Id, DefaultStationId = stnSpirits.Id, Code = "BEV-HEN", Name = "Hennessy VS 700ml",
            Category = "Cognac", UnitType = "BTL", TrackingMode = BarProductTrackingMode.BottleAndTot,
            VolumeMl = 700, UnitsPerCrate = 12, TotsPerBottle = 23, AllowWholeBottleSale = true, AllowTotSale = true,
            CostPriceTzs = 150000m, PriceTzs = 280000m, TotSellingPriceTzs = 15000m,
            EmptyBottleWeightGrams = 520, FullBottleWeightGrams = 1220, PourToleranceTots = 2.0m,
            MainStoreUnits = 12, FrontBarUnits = 4, MinReorderPoint = 2
        };
        var kuku = new BarProduct
        {
            BusinessUnitId = bu.Id, DefaultStationId = stnJiko.Id, Code = "FOD-KUK", Name = "Kuku Choma",
            Category = "Kitchen", UnitType = "PLATE", TrackingMode = BarProductTrackingMode.PortionOrService,
            CostPriceTzs = 18000m, PriceTzs = 35000m
        };
        var shisha = new BarProduct
        {
            BusinessUnitId = bu.Id, DefaultStationId = stnShisha.Id, Code = "SHS-MNT", Name = "Shisha Mint VIP",
            Category = "Shisha", UnitType = "POT", TrackingMode = BarProductTrackingMode.PortionOrService,
            CostPriceTzs = 10000m, PriceTzs = 35000m
        };

        await db.BusinessUnits.AddAsync(bu);
        await db.Users.AddAsync(manager);
        await db.BarStations.AddRangeAsync(stnBeer, stnSpirits, stnJiko, stnShisha);
        await db.VenueZones.AddRangeAsync(mainZone, vipZone);
        await db.VenueTables.AddRangeAsync(mainTable, vipTable);
        await db.BarProducts.AddRangeAsync(kili, hennessy, kuku, shisha);
        await db.StationStockBalances.AddRangeAsync(
            new StationStockBalance { BusinessUnitId = bu.Id, BarStationId = stnBeer.Id, BarProductId = kili.Id, SealedUnits = 24, MinReorderPoint = 12 },
            new StationStockBalance { BusinessUnitId = bu.Id, BarStationId = stnSpirits.Id, BarProductId = hennessy.Id, SealedUnits = 4, OpenFraction = 0.50m, MinReorderPoint = 2 }
        );
        await db.SaveChangesAsync();

        return (bu.Id, manager, stnBeer, stnSpirits, stnJiko, stnShisha, mainTable, vipTable, kili, hennessy, kuku, shisha);
    }

    [Fact]
    public async Task PayFirst_MultiCounter_Order_AutoSplits_BlocksDispenseUntilPaid_AndDeductsStockOnIssue()
    {
        using var db = CreateDb();
        var (buId, manager, stnBeer, stnSpirits, stnJiko, stnShisha, mainTable, _, kili, hennessy, kuku, shisha) = await SeedLoungeAsync(db);

        // 1. Waiter submits ONE unified Pay-First order spanning 4 distinct counters!
        var createOrderHandler = new CreateBarOrderCommandHandler(db);
        var order = await createOrderHandler.Handle(new CreateBarOrderCommand(
            buId, mainTable.Id, "T-01", null,
            new List<CreateBarOrderItemInput>
            {
                new(kili.Id, null, "WholeUnit", 4),         // 4 x 6,000 = 24,000 (Beer Counter)
                new(hennessy.Id, null, "SingleTot", 2),     // 2 x 15,000 = 30,000 (Spirits Counter)
                new(kuku.Id, null, "Portion", 1),           // 1 x 35,000 = 35,000 (Jiko Counter)
                new(shisha.Id, null, "Portion", 1)          // 1 x 35,000 = 35,000 (Shisha Counter)
            },
            manager.Id), CancellationToken.None);

        Assert.Equal("PayFirst", order.PaymentMode);
        Assert.Equal("Unpaid", order.PaymentStatus);
        Assert.Equal(124000m, order.TotalAmountTzs);
        Assert.Equal(4, order.Tickets.Count); // Auto-split into 4 counter tickets!
        Assert.All(order.Tickets, t => Assert.Equal("AwaitingPayment", t.Status));

        // 2. Counter tries to issue Beer ticket BEFORE payment -> MUST BE BLOCKED!
        var beerTicket = order.Tickets.First(t => t.BarStationId == stnBeer.Id);
        var issueHandler = new IssueStationTicketCommandHandler(db);
        var ex = await Assert.ThrowsAsync<InvalidOperationException>(() =>
            issueHandler.Handle(new IssueStationTicketCommand(beerTicket.Id, manager.Id), CancellationToken.None));
        Assert.Contains("PAY-FIRST LOCK", ex.Message);

        // 3. Cashier confirms M-Pesa payment -> ALL 4 tickets unlock to Queued!
        var payHandler = new RecordBarOrderPaymentCommandHandler(db);
        var paidOrder = await payHandler.Handle(new RecordBarOrderPaymentCommand(
            order.Id, 124000m, "M-Pesa", "MPESA-99182", manager.Id), CancellationToken.None);

        Assert.Equal("Paid", paidOrder.PaymentStatus);
        Assert.All(paidOrder.Tickets, t => Assert.Equal("Queued", t.Status));

        // 4. Counters issue tickets -> Beer deducts 4 whole bottles, Spirits deducts 2/23 tot fraction!
        foreach (var t in paidOrder.Tickets)
        {
            var issued = await issueHandler.Handle(new IssueStationTicketCommand(t.Id, manager.Id), CancellationToken.None);
            Assert.Equal("Issued", issued.Status);
        }

        var beerBal = await db.StationStockBalances.FirstAsync(b => b.BarStationId == stnBeer.Id && b.BarProductId == kili.Id);
        var spiritBal = await db.StationStockBalances.FirstAsync(b => b.BarStationId == stnSpirits.Id && b.BarProductId == hennessy.Id);
        Assert.Equal(20, beerBal.SealedUnits); // 24 - 4 = 20
        Assert.Equal(4, spiritBal.SealedUnits);
        Assert.True(spiritBal.OpenFraction < 0.50m && spiritBal.OpenFraction > 0.40m); // 0.50 - (2/23) ≈ 0.413

        // 5. Z-Report & Independent Station Settlement splits Jiko & Shisha cleanly!
        var reportHandler = new GetBarReportsQueryHandler(db);
        var report = await reportHandler.Handle(new GetBarReportsQuery(buId), CancellationToken.None);
        Assert.Equal(124000m, report.TotalSalesTzs);
        Assert.Equal(124000m, report.TotalCollectedTzs);
        Assert.Single(report.PaymentBreakdown);
        Assert.Equal("M-Pesa", report.PaymentBreakdown[0].PaymentMethod);

        var jikoSettlement = report.StationSettlements.First(s => s.BarStationId == stnJiko.Id);
        var shishaSettlement = report.StationSettlements.First(s => s.BarStationId == stnShisha.Id);
        Assert.True(jikoSettlement.IsIndependentSettlement);
        Assert.Equal(35000m, jikoSettlement.GrossRevenueTzs);
        Assert.True(shishaSettlement.IsIndependentSettlement);
        Assert.Equal(35000m, shishaSettlement.GrossRevenueTzs);
    }

    [Fact]
    public async Task TwoTier_GRN_And_RestockTransfer_ConvertCratesAndExchangeEmpties()
    {
        using var db = CreateDb();
        var (buId, manager, stnBeer, _, _, _, _, _, kili, _, _, _) = await SeedLoungeAsync(db);

        // 1. Store Keeper submits GRN for 2 crates (48) + 6 loose = 54 bottles -> Pending (MainStore unchanged!)
        var submitGrn = new SubmitBarGrnCommandHandler(db);
        var grn = await submitGrn.Handle(new SubmitBarGrnCommand(
            kili.Id, "TBL Distributors", "INV-TBL-01", 2, 6, 3500m, "Morning crate delivery", manager.Id), CancellationToken.None);

        Assert.Equal("Pending", grn.Status);
        Assert.Equal(54, grn.TotalUnits);
        Assert.Equal(48, (await db.BarProducts.FirstAsync(p => p.Id == kili.Id)).MainStoreUnits);

        // 2. Manager approves GRN -> MainStore commits 48 + 54 = 102 bottles!
        var approveGrn = new ApproveBarGrnCommandHandler(db, CreateAudit(db));
        var approved = await approveGrn.Handle(new ApproveBarGrnCommand(grn.Id, true, null, manager.Id), CancellationToken.None);
        Assert.Equal("Approved", approved.Status);
        Assert.Equal(102, (await db.BarProducts.FirstAsync(p => p.Id == kili.Id)).MainStoreUnits);

        // 3. Restock Request -> Store Dispatch (Dispatched) -> Manager blocked from self-confirm -> Bartender confirms Receipt (Received)
        var bartender = new EmployeeUser
        {
            EmployeeCode = "EMP-204",
            FullName = "Joseph Mallya",
            Email = "bartender@magique.co.tz",
            Role = UserRole.FrontBarBartender,
            AccountStatus = AccountStatus.Active,
            BusinessUnitId = buId
        };
        await db.Users.AddAsync(bartender);
        await db.SaveChangesAsync();

        var createRestock = new CreateBarRestockCommandHandler(db);
        var req = await createRestock.Handle(new CreateBarRestockCommand(stnBeer.Id, kili.Id, 24, "Friday restock", manager.Id), CancellationToken.None);
        Assert.Equal("Pending", req.Status);

        var fulfill = new FulfillBarRestockCommandHandler(db);
        var dispatched = await fulfill.Handle(new FulfillBarRestockCommand(req.Id, 24, 20, null, manager.Id), CancellationToken.None);
        Assert.Equal("Dispatched", dispatched.Status);
        Assert.Equal(20, dispatched.EmptyBottlesReturned);
        Assert.Equal(78, (await db.BarProducts.FirstAsync(p => p.Id == kili.Id)).MainStoreUnits);
        // Counter balance must NOT credit until the Bartender accepts delivery
        Assert.Equal(24, (await db.StationStockBalances.FirstAsync(b => b.BarProductId == kili.Id)).SealedUnits);

        var receive = new ConfirmBarRestockReceiptCommandHandler(db);
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            receive.Handle(new ConfirmBarRestockReceiptCommand(req.Id, null, manager.Id), CancellationToken.None));

        var received = await receive.Handle(new ConfirmBarRestockReceiptCommand(req.Id, null, bartender.Id), CancellationToken.None);
        Assert.Equal("Received", received.Status);
        Assert.Equal(bartender.FullName, received.ReceivedByName);
        Assert.Equal(78, (await db.BarProducts.FirstAsync(p => p.Id == kili.Id)).MainStoreUnits);
        Assert.Equal(48, (await db.StationStockBalances.FirstAsync(b => b.BarProductId == kili.Id)).SealedUnits);
    }

    [Fact]
    public async Task BlindShiftHandover_SupportsGramScale_AppliesPourTolerance_AndFlagsRealShortage()
    {
        using var db = CreateDb();
        var (_, manager, _, stnSpirits, _, _, _, _, _, hennessy, _, _) = await SeedLoungeAsync(db);

        // Expected on Spirits Counter: 4 sealed bottles + 0.50 open bottle (Total = 4.50)
        // Hennessy Tare = 520g, Full = 1220g (span = 700g).
        // Physical scale reads 695g -> (695 - 520) / 700 = 0.25 open bottle!
        // Physical sealed counted = 3 bottles -> Total physical = 3.25 -> Shortage = -1.25 bottles!
        var sheetHandler = new GetBlindShiftSheetQueryHandler(db);
        var sheet = await sheetHandler.Handle(new GetBlindShiftSheetQuery(stnSpirits.Id), CancellationToken.None);
        Assert.Single(sheet);
        Assert.Equal(520, sheet[0].EmptyBottleWeightGrams);

        var handoverHandler = new CompleteBlindShiftHandoverCommandHandler(db, CreateAudit(db));
        var result = await handoverHandler.Handle(new CompleteBlindShiftHandoverCommand(
            stnSpirits.Id,
            new List<BlindShiftLineInput>
            {
                new(hennessy.Id, CountedSealedUnits: 3, CountedEmptyBottles: 1, MeasureMethod: "GramScale", VisualOpenFraction: null, OpenBottleGrams: 695)
            },
            "Amina Bakari", null, "2AM Friday handover", manager.Id), CancellationToken.None);

        Assert.Equal("ClosedWithVariance", result.Status);
        Assert.Single(result.Lines);
        Assert.Equal(0.25m, result.Lines[0].CountedOpenFraction);
        Assert.Equal(-1.25m, result.Lines[0].VarianceUnits);
        Assert.False(result.Lines[0].WithinTolerance);
        Assert.Equal(187500m, result.TotalVarianceCostTzs);   // 1.25 * 150,000
        Assert.Equal(350000m, result.TotalVarianceRetailTzs); // 1.25 * 280,000
    }
}
