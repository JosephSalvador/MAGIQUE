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
    [Fact]
    public async Task CashierBalanceDirectoryIncludesStaffEvenWithoutOpenBills()
    {
        await using var db = CreateDb();
        var seed = await SeedLoungeAsync(db);
        seed.manager.Role = UserRole.BarCashier;
        await db.SaveChangesAsync();
        var ctl = new Magique.Api.Controllers.BarController(null!, db, null!);
        ctl.ControllerContext = new Microsoft.AspNetCore.Mvc.ControllerContext { HttpContext = new DefaultHttpContext {
            User = new System.Security.Claims.ClaimsPrincipal(new System.Security.Claims.ClaimsIdentity(new[] {
                new System.Security.Claims.Claim(System.Security.Claims.ClaimTypes.NameIdentifier, seed.manager.Id.ToString()) }, "test")) } };
        var result = Assert.IsType<Microsoft.AspNetCore.Mvc.OkObjectResult>(await ctl.TillBalances(seed.buId, CancellationToken.None));
        var json = System.Text.Json.JsonSerializer.Serialize(result.Value);
        Assert.Contains(seed.manager.FullName, json);
        Assert.Contains("staff", json);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task StockReceiptValidatesSuppliedPinForPrimaryAndSecondaryStoreManagers(bool secondary)
    {
        await using var db = CreateDb();
        var seed = await SeedLoungeAsync(db);
        seed.manager.Role = secondary ? UserRole.BarCashier : UserRole.MainStoreManager;
        seed.manager.SetSecondaryRoles(secondary ? new[] { UserRole.MainStoreManager } : Array.Empty<UserRole>());
        await db.SaveChangesAsync();
        var receipt = await new SubmitBarGrnCommandHandler(db).Handle(
            new(seed.kili.Id, "QA Supplier", null, 0, 5, 1000m, null, seed.manager.Id), CancellationToken.None);
        var verifier = new ReceiptPinVerifier(seed.manager);
        var handler = new ApproveBarGrnCommandHandler(db, CreateAudit(db), verifier);
        var before = seed.kili.MainStoreUnits;
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() => handler.Handle(
            new(receipt.Id, true, "0000", seed.manager.Id), CancellationToken.None));
        Assert.Equal(before, seed.kili.MainStoreUnits);
        Assert.Equal(BarGrnStatus.Pending, (await db.BarGrnReceipts.SingleAsync()).Status);
        var approved = await handler.Handle(new(receipt.Id, true, "2468", seed.manager.Id), CancellationToken.None);
        Assert.Equal("Approved", approved.Status);
        Assert.Equal(before + 5, seed.kili.MainStoreUnits);
        Assert.Equal(2, verifier.Calls);
    }

    private sealed class ReceiptPinVerifier(EmployeeUser actor) : Magique.Application.Common.Interfaces.IStepUpPinVerifier
    {
        public int Calls { get; private set; }
        public Task<EmployeeUser> VerifyAndAuditAsync(Guid actorUserId, string? pin, string actionName,
            string category, string resource, string resourceId, string? notes = null,
            Dictionary<string, object>? additionalMetadata = null, CancellationToken cancellationToken = default)
        {
            Calls++;
            Assert.Equal(actor.Id, actorUserId);
            if (pin != "2468") throw new UnauthorizedAccessException("Invalid PIN");
            return Task.FromResult(actor);
        }
    }

    private static MagiqueDbContext CreateDb()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options;
        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task LockedCompanyRejectsNewStockChangesAndRestoresAccess()
    {
        await using var db = CreateDb();
        var seed = await SeedLoungeAsync(db);
        var company = await db.BusinessUnits.SingleAsync(x => x.Id == seed.buId);
        company.IsActive = false;
        await db.SaveChangesAsync();
        seed.mainTable.Capacity++;
        await Assert.ThrowsAsync<InvalidOperationException>(() => db.SaveChangesAsync());
        db.Entry(seed.mainTable).State = EntityState.Unchanged;
        company.IsActive = true;
        await db.SaveChangesAsync();
        seed.mainTable.Capacity++;
        await db.SaveChangesAsync();
    }

    [Fact]
    public async Task FirstTicketOfNextDayDoesNotRepeatYesterday()
    {
        using var db = CreateDb();
        var seed = await SeedLoungeAsync(db);
        var handler = new CreateBarOrderCommandHandler(db);
        var input = new CreateBarOrderCommand(seed.buId, seed.mainTable.Id, "T01", null,
            new List<CreateBarOrderItemInput>{new(seed.kili.Id,null,"WholeUnit",1)},seed.manager.Id);
        await handler.Handle(input, CancellationToken.None);
        var first = await db.BarStationTickets.SingleAsync();
        first.CreatedAt = DateTime.UtcNow.AddDays(-1);
        await db.SaveChangesAsync();
        await handler.Handle(input, CancellationToken.None);
        Assert.Equal(2, await db.BarStationTickets.Select(t=>t.TicketNumber).Distinct().CountAsync());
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
        var stnJiko = new BarStation { BusinessUnitId = bu.Id, Code = "STN-JIKO", Name = "Jiko", StationType = BarStationType.Kitchen, IsIndependentSettlement = true, OperatorOrVendorName = "Kitchen Ops", TracksStock = true };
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
        await db.KitchenBatches.AddRangeAsync(
            new KitchenBatch { BusinessUnitId = bu.Id, BarProductId = kuku.Id, ProducedPortions = 100, RemainingPortions = 100 },
            new KitchenBatch { BusinessUnitId = bu.Id, BarProductId = shisha.Id, ProducedPortions = 100, RemainingPortions = 100 });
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
        Assert.Contains(order.Items, i => i.ItemName == kuku.Name && i.Quantity == 1);
        Assert.DoesNotContain(db.BarStockMovements.Local, m => m.BarProductId == kuku.Id);
        Assert.DoesNotContain(db.StationStockBalances.Local, b => b.BarProductId == kuku.Id);

        // 2. Counter tries to issue Beer ticket BEFORE payment -> MUST BE BLOCKED!
        var beerTicket = order.Tickets.First(t => t.BarStationId == stnBeer.Id);
        var issueHandler = new IssueStationTicketCommandHandler(db);
        var ex = await Assert.ThrowsAsync<InvalidOperationException>(() =>
            issueHandler.Handle(new IssueStationTicketCommand(beerTicket.Id, manager.Id), CancellationToken.None));
        Assert.Contains("PAY-FIRST LOCK", ex.Message);

        // 3. Cashier confirms M-Pesa payment -> ALL 4 tickets unlock to Queued!
        var payHandler = new RecordBarOrderPaymentCommandHandler(db);
        foreach (var attempt in new[] {
            new RecordBarOrderPaymentCommand(order.Id, 124001m, "Cash", null, manager.Id),
            new RecordBarOrderPaymentCommand(order.Id, 100m, "M-Pesa", "BAD REF", manager.Id),
            new RecordBarOrderPaymentCommand(order.Id, 100m, "Unknown", null, manager.Id)
        })
            await Assert.ThrowsAsync<InvalidOperationException>(() => payHandler.Handle(attempt, CancellationToken.None));

        var paidOrder = await payHandler.Handle(new RecordBarOrderPaymentCommand(
            order.Id, 124000m, "M-Pesa", "MPESA-99182", manager.Id), CancellationToken.None);

        await Assert.ThrowsAsync<InvalidOperationException>(() => payHandler.Handle(
            new RecordBarOrderPaymentCommand(order.Id, 1m, "Cash", null, manager.Id), CancellationToken.None));
        Assert.Equal("Paid", paidOrder.PaymentStatus);
        Assert.All(paidOrder.Tickets, t => Assert.Equal("Queued", t.Status));

        var staff = new EmployeeUser { Role=UserRole.KitchenChef, BusinessUnitId=buId,AccountStatus=AccountStatus.Active,FullName="Test",EmployeeCode="TEST",Email="test@example.test" };
        db.Users.Add(staff);
        var ctl=new Magique.Api.Controllers.BarController(null!,db,null!);
        ctl.ControllerContext=new Microsoft.AspNetCore.Mvc.ControllerContext { HttpContext=new DefaultHttpContext {User=new System.Security.Claims.ClaimsPrincipal(new System.Security.Claims.ClaimsIdentity(new[]{new System.Security.Claims.Claim(System.Security.Claims.ClaimTypes.NameIdentifier,staff.Id.ToString())},"test"))}};
        await db.SaveChangesAsync();
        var input=new Magique.Api.Controllers.BarController.TillAction(stnBeer.Id,null,null,null,null,null);
        Assert.IsType<Microsoft.AspNetCore.Mvc.OkObjectResult>(await ctl.TillActionAsync(buId,"claim",input,default));
        db.BarDuties.Add(new BarDuty{StationId=stnBeer.Id,EmployeeId=staff.Id,ManagerId=manager.Id,BusinessUnitId=buId,AcceptedAt=DateTime.UtcNow,FromUtc=DateTime.UtcNow.AddHours(-1),UntilUtc=DateTime.UtcNow.AddHours(1)});
        await db.SaveChangesAsync();
        Assert.IsType<Microsoft.AspNetCore.Mvc.OkObjectResult>(await ctl.TillActionAsync(buId,"queue",input,default));
        // 4. Counters issue tickets -> Beer deducts 4 whole bottles, Spirits deducts 2/23 tot fraction!
        foreach (var t in paidOrder.Tickets)
        {
            var issued = await issueHandler.Handle(new IssueStationTicketCommand(t.Id, manager.Id), CancellationToken.None);
            var stored = await db.BarStationTickets.SingleAsync(x => x.Id == t.Id);
            Assert.Equal(0, stored.PrintedCount);
            if(t.BarStationId==stnBeer.Id){
                await ctl.TillActionAsync(buId,"claim",input,default);
                Assert.NotNull(stored.PrintToken);
                var token=stored.PrintToken;
                await ctl.TillActionAsync(buId,"claim",input,default);
                Assert.Equal(token,stored.PrintToken);
                await ctl.TillActionAsync(buId,"ack",input with { TicketId=t.Id,Token=token },default);
                Assert.Equal(1,stored.PrintedCount);
                Assert.Null(stored.PrintToken);
                await ctl.TillActionAsync(buId,"claim",input,default);
                Assert.Null(stored.PrintToken);
            }
            using var bill = System.Text.Json.JsonDocument.Parse(stored.BillSnapshot!);
            Assert.True(bill.RootElement.GetProperty("paid").GetBoolean());
            Assert.Equal(0m, bill.RootElement.GetProperty("balance").GetDecimal());
            Assert.NotEmpty(bill.RootElement.GetProperty("items").EnumerateArray());
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                issueHandler.Handle(new IssueStationTicketCommand(t.Id, manager.Id), CancellationToken.None));
            Assert.Equal("Issued", issued.Status);
        }

        // Kitchen stock configuration must never decrement food, even when enabled by mistake.
        Assert.DoesNotContain(db.BarStockMovements.Local, m => m.BarProductId == kuku.Id);
        Assert.DoesNotContain(db.StationStockBalances.Local, b => b.BarProductId == kuku.Id);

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
        Assert.Equal("Received", dispatched.Status);
        Assert.Equal(20, dispatched.EmptyBottlesReturned);
        Assert.Equal(78, (await db.BarProducts.FirstAsync(p => p.Id == kili.Id)).MainStoreUnits);
        // Direct transfers credit the counter immediately.
        Assert.Equal(48, (await db.StationStockBalances.FirstAsync(b => b.BarProductId == kili.Id)).SealedUnits);

        var receive = new ConfirmBarRestockReceiptCommandHandler(db);
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            receive.Handle(new ConfirmBarRestockReceiptCommand(req.Id, null, manager.Id), CancellationToken.None));

        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            receive.Handle(new ConfirmBarRestockReceiptCommand(req.Id, null, bartender.Id), CancellationToken.None));
        Assert.Equal(78, (await db.BarProducts.FirstAsync(p => p.Id == kili.Id)).MainStoreUnits);
        Assert.Equal(48, (await db.StationStockBalances.FirstAsync(b => b.BarProductId == kili.Id)).SealedUnits);
    }

    [Fact]
    public async Task ActiveShiftClosingPersistsReplacementPhysicalCountLines()
    {
        using var db = CreateDb();
        var (_, manager, station, _, _, _, _, _, product, _, _, _) = await SeedLoungeAsync(db);
        var opening = await new OpenBarShiftCommandHandler(db, CreateAudit(db)).Handle(
            new OpenBarShiftCommand(station.Id, 50000m, [new(product.Id, 48)], null, null, manager.Id), CancellationToken.None);
        db.ChangeTracker.Clear();
        var closing = await new CompleteBlindShiftHandoverCommandHandler(db, CreateAudit(db)).Handle(
            new CompleteBlindShiftHandoverCommand(station.Id, [new(product.Id, 47, 0, "None", null, null)],
                "Next counter", null, null, manager.Id), CancellationToken.None);
        Assert.Equal(opening.Id, closing.Id);
        Assert.Equal("ClosedWithVariance", closing.Status);
        db.ChangeTracker.Clear();
        var saved = await db.BarShiftCountLines.SingleAsync(l => l.BarShiftId == opening.Id);
        Assert.Equal(47, saved.CountedSealedUnits);
        Assert.Equal(-1m, saved.VarianceUnits);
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
        var duplicate = new BlindShiftLineInput(hennessy.Id, 3, 0, "VisualSlider", 0m, null);
        await Assert.ThrowsAsync<InvalidOperationException>(() => handoverHandler.Handle(
            new CompleteBlindShiftHandoverCommand(stnSpirits.Id, [duplicate, duplicate], null, null, null, manager.Id),
            CancellationToken.None));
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

    [Fact]
    public async Task WalkIn_TableFree_MultiTab_AppendRound_And_MoveTable_KeepBillsSeparate()
    {
        using var db = CreateDb();
        var (buId, manager, _, _, _, _, _, vipTable1, kili, _, kuku, _) = await SeedLoungeAsync(db);

        // Add VIP-02 to the same VIP zone using 1-tap AddSingleVenueTableCommand
        var addTbl = new AddSingleVenueTableCommandHandler(db);
        var vipTable2 = await addTbl.Handle(new AddSingleVenueTableCommand(vipTable1.VenueZoneId, "VIP-02", 6, manager.Id), CancellationToken.None);
        Assert.Equal("VIP-02", vipTable2.Label);

        var createOrder = new CreateBarOrderCommandHandler(db);

        // 1. Regular Table-Free Walk-In order (VenueTableId == null)
        var walkIn = await createOrder.Handle(new CreateBarOrderCommand(
            buId, null, "Juma Walk-In", "PayFirst",
            new List<CreateBarOrderItemInput> { new(kili.Id, null, "WholeUnit", 2) },
            manager.Id), CancellationToken.None);
        Assert.Null(walkIn.VenueTableId);
        Assert.Equal("Juma Walk-In", walkIn.TableOrTabLabel);

        // 2. Friend A opens a tab on VIP-02, Guest B opens a tab on VIP-01
        var friendATab = await createOrder.Handle(new CreateBarOrderCommand(
            buId, vipTable2.Id, "Friend A", null,
            new List<CreateBarOrderItemInput> { new(kili.Id, null, "WholeUnit", 3) },
            manager.Id), CancellationToken.None);

        var guestBTab = await createOrder.Handle(new CreateBarOrderCommand(
            buId, vipTable1.Id, "Guest B", null,
            new List<CreateBarOrderItemInput> { new(kuku.Id, null, "Portion", 1) },
            manager.Id), CancellationToken.None);

        // 3. Guest B appends another round to their existing tab
        var appended = await createOrder.Handle(new CreateBarOrderCommand(
            buId, vipTable1.Id, null, null,
            new List<CreateBarOrderItemInput> { new(kili.Id, null, "WholeUnit", 2) },
            manager.Id,
            ActiveOrderId: guestBTab.Id), CancellationToken.None);
        Assert.Equal(guestBTab.Id, appended.Id);
        Assert.Equal(47000m, appended.TotalAmountTzs); // 35,000 + 2*6,000

        // 4. Guest B moves to sit with Friend A at VIP-02 -> Move Tab keeps BOTH tabs separate on VIP-02!
        var moveHandler = new MoveBarOrderTableCommandHandler(db);
        var moved = await moveHandler.Handle(new MoveBarOrderTableCommand(guestBTab.Id, vipTable2.Id, "Guest B", manager.Id), CancellationToken.None);
        Assert.Equal(vipTable2.Id, moved.VenueTableId);

        var ws = await new GetBarWorkspaceQueryHandler(db).Handle(new GetBarWorkspaceQuery(buId), CancellationToken.None);
        var vip2Dto = ws.Zones.SelectMany(z => z.Tables).First(t => t.Id == vipTable2.Id);
        var vip1Dto = ws.Zones.SelectMany(z => z.Tables).First(t => t.Id == vipTable1.Id);
        Assert.Equal(2, vip2Dto.ActiveTabs!.Count);
        Assert.Equal(18000m + 47000m, vip2Dto.ActiveTabTotalTzs);
        Assert.Empty(vip1Dto.ActiveTabs!);
        Assert.Equal("Free", vip1Dto.FloorStatus);
    }

    [Fact]
    public async Task GuestQrHub_BillLookup_StandaloneBarGuestCrm_And_VoucherRedemption_WorkWithoutInvoices()
    {
        using var db = CreateDb();
        var (buId, manager, stnBeer, _, _, _, _, vipTable, kili, _, _, _) = await SeedLoungeAsync(db);

        // Configure venue Wi-Fi, Lipa Namba & Loyalty
        var cfgHandler = new UpsertBarVenueGuestConfigCommandHandler(db);
        var cfg = await cfgHandler.Handle(new UpsertBarVenueGuestConfigCommand(
            buId, "Magique VIP Lounge", "Magique_5G", "lounge2026", "551122", "Magique Lounge",
            "https://g.page/r/magique/review", 9, "Free Beer", false), CancellationToken.None);

        // Guest joins Loyalty via General Venue QR (works even in table-free area)
        var upsertGuest = new UpsertBarGuestCommandHandler(db);
        var guest = await upsertGuest.Handle(new UpsertBarGuestCommand(
            buId, "Asha Ramadhani", "+255 712 345 678", "asha@example.com", 12, 15, true), CancellationToken.None);
        Assert.Equal("+255712345678", guest.PhoneNumber);

        // Guest opens hub from VIP table QR, pings waiter, and submits emoji feedback
        var hub = await new GetGuestHubQueryHandler(db).Handle(new GetGuestHubQuery(vipTable.QrToken), CancellationToken.None);
        Assert.Equal("VIP-01", hub.TableLabel);
        Assert.Equal("Magique_5G", hub.WifiSsid);
        await new SubmitGuestServicePingCommandHandler(db).Handle(new SubmitGuestServicePingCommand(vipTable.QrToken, "CallWaiter"), CancellationToken.None);
        Assert.True((await db.VenueTables.FirstAsync(t => t.Id == vipTable.Id)).WaiterCallRequested);
        await new SubmitGuestFeedbackCommandHandler(db).Handle(new SubmitGuestFeedbackCommand(vipTable.QrToken, 1, "Music too loud"), CancellationToken.None);
        Assert.Single(db.BarGuestFeedbacks);

        // Create an Open Tab attached to Asha on VIP-01
        var order = await new CreateBarOrderCommandHandler(db).Handle(new CreateBarOrderCommand(
            buId, vipTable.Id, "VIP-01", null,
            new List<CreateBarOrderItemInput> { new(kili.Id, null, "WholeUnit", 4) },
            manager.Id, BarGuestProfileId: guest.Id), CancellationToken.None);

        // Issue a 5,000 TZS Birthday Voucher and redeem it at Cashier
        var voucher = await new CreateBarOfferVoucherCommandHandler(db).Handle(new CreateBarOfferVoucherCommand(
            buId, guest.Id, "BDAY-ASHA", "Birthday Treat", "FixedTzs", 5000m, 14), CancellationToken.None);
        var discountedOrder = await new RedeemBarOfferVoucherCommandHandler(db).Handle(
            new RedeemBarOfferVoucherCommand(order.Id, "BDAY-ASHA"), CancellationToken.None);
        Assert.Equal(5000m, discountedOrder.DiscountTzs);
        Assert.Equal(19000m, discountedOrder.BalanceDueTzs); // 24,000 - 5,000

        // Guest looks up their bill from General Venue QR using their phone number
        var foundBills = await new LookupGuestBillQueryHandler(db).Handle(
            new LookupGuestBillQuery(cfg.VenueQrToken, "0712345678".Replace("0712", "+255712")), CancellationToken.None);
        Assert.Single(foundBills);
        Assert.Equal(order.OrderNumber, foundBills[0].OrderNumber);
        Assert.Equal(19000m, foundBills[0].BalanceDueTzs);

        // Pay order -> table moves to NeedsClearing, guest stamps & spend update, and voucher cannot be reused
        await new RecordBarOrderPaymentCommandHandler(db).Handle(new RecordBarOrderPaymentCommand(
            order.Id, 19000m, "M-Pesa", "MP-771", manager.Id), CancellationToken.None);

        var updatedTable = await db.VenueTables.FirstAsync(t => t.Id == vipTable.Id);
        Assert.Equal(VenueTableFloorStatus.NeedsClearing, updatedTable.FloorStatus);

        var updatedGuest = await db.BarGuestProfiles.FirstAsync(g => g.Id == guest.Id);
        Assert.Equal(1, updatedGuest.TotalVisits);
        Assert.Equal(1, updatedGuest.StampCount);
        Assert.Equal(19000m, updatedGuest.TotalSpentTzs);
        Assert.Equal("Beer", updatedGuest.FavoriteCategory);

        // Verify zero Finance/ClientProfile rows were touched
        Assert.Empty(db.ClientProfiles);
        Assert.Empty(db.Invoices);

        // Reports include hourly breakdown
        var rep = await new GetBarReportsQueryHandler(db).Handle(new GetBarReportsQuery(buId), CancellationToken.None);
        Assert.Equal(24, rep.HourlyBreakdown!.Count);
        Assert.True(rep.HourlyBreakdown.Sum(h => h.OrderCount) >= 1);
    }

    [Fact]
    public async Task CashBatch_RequiresIndependentCount_ReservesShortage_AndCannotReplay()
    {
        await using var db = CreateDb();
        var seed = await SeedLoungeAsync(db);
        var ct = CancellationToken.None;
        var collectorUser = new EmployeeUser
        {
            EmployeeCode = "EMP-COL1",
            FullName = "Collector Waiter",
            Email = "collector@example.test",
            Role = UserRole.WaiterFloorStaff,
            BusinessUnitId = seed.buId,
            AccountStatus = AccountStatus.Active
        };
        db.Users.Add(collectorUser);
        await db.SaveChangesAsync();
        var collector = collectorUser.Id;
        var batch = Guid.NewGuid();
        var create = new CreateBarOrderCommandHandler(db);
        var lines = new List<BarCashCustody>();
        for (var i = 0; i < 2; i++)
        {
            var result = await create.Handle(new(seed.buId, null, $"Customer {i}", "PayFirst",
                [new(seed.kili.Id, null, "WholeUnit", 1)], collector), ct);
            var order = await db.BarOrders.SingleAsync(x => x.Id == result.Id);
            order.CashInTransitTzs = 6000;
            var line = new BarCashCustody { BusinessUnitId = seed.buId, CollectorId = collector,
                BatchId = batch, OrderId = result.Id, Amount = 6000, SubmittedAt = DateTime.UtcNow };
            lines.Add(line);
            db.BarCashCustodies.Add(line);
        }
        await db.SaveChangesAsync();
        await Assert.ThrowsAsync<InvalidOperationException>(() => new RecordBarOrderPaymentCommandHandler(db)
            .Handle(new(lines[0].OrderId, 6000, "Cash", null, seed.manager.Id), ct));
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            BarCounterRules.ReceiveAsync(db, seed.buId, batch, collector, 12000, null, ct));
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            BarCounterRules.ReceiveAsync(db, seed.buId, batch, seed.manager.Id, 10000, null, ct));
        Assert.Empty(db.BarOrderPayments);
        await BarCounterRules.ReceiveAsync(db, seed.buId, batch, seed.manager.Id, 10000,
            new() { [lines[0].Id] = 6000, [lines[1].Id] = 4000 }, ct);
        db.ChangeTracker.Clear();
        Assert.Equal(10000, await db.BarOrderPayments.SumAsync(x => x.AmountTzs));
        Assert.Equal(2000, await db.BarOrders.SumAsync(x => x.CashInTransitTzs));
        Assert.Equal(BarTicketStatus.Queued, (await db.BarStationTickets.SingleAsync(x => x.BarOrderId == lines[0].OrderId)).Status);
        Assert.Equal(BarTicketStatus.AwaitingPayment, (await db.BarStationTickets.SingleAsync(x => x.BarOrderId == lines[1].OrderId)).Status);
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            BarCounterRules.ReceiveAsync(db, seed.buId, batch, seed.manager.Id, 12000, null, ct));
    }

    [Fact]
    public async Task CreditPolicy_GuestIdentityAloneCannotReleaseTicket()
    {
        await using var db = CreateDb();
        var seed = await SeedLoungeAsync(db);
        var guest = new BarGuestProfile { BusinessUnitId = seed.buId, FullName = "Credit guest", PhoneNumber = "0700000000" };
        db.BarGuestProfiles.Add(guest);
        db.BarCounterPolicies.Add(new BarCounterPolicy
        {
            StationId = seed.stnBeer.Id, Mode = "AuthorizedCreditOnly",
            ManagerId = seed.manager.Id, FromUtc = DateTime.UtcNow.AddHours(-1)
        });
        await db.SaveChangesAsync();
        var order = await new CreateBarOrderCommandHandler(db).Handle(
            new(seed.buId, null, "Credit", null, [new(seed.kili.Id, null, "WholeUnit", 1)],
                seed.manager.Id, BarGuestProfileId: guest.Id), CancellationToken.None);
        var ticket = await db.BarStationTickets.SingleAsync(t => t.BarOrderId == order.Id);
        Assert.True(ticket.RequiresCreditApproval);
        Assert.Equal(BarTicketStatus.AwaitingPayment, ticket.Status);
        Assert.Null(ticket.CreditApprovedBy);
    }

    [Fact]
    public async Task DepositPolicy_ReleasesOnlyAfterRequiredAmount()
    {
        await using var db = CreateDb();
        var seed = await SeedLoungeAsync(db);
        var ct = CancellationToken.None;
        db.BarCounterPolicies.Add(new BarCounterPolicy
        {
            StationId = seed.stnBeer.Id, Mode = "DepositFirst", DepositMinPercent = 50,
            ManagerId = seed.manager.Id, FromUtc = DateTime.UtcNow.AddHours(-1),
            UntilUtc = DateTime.UtcNow.AddHours(2)
        });
        await db.SaveChangesAsync(ct);
        var order = await new CreateBarOrderCommandHandler(db).Handle(new(seed.buId, null, "Counter", null,
            [new(seed.kili.Id, null, "WholeUnit", 1)], seed.manager.Id), ct);
        var ticket = await db.BarStationTickets.SingleAsync(t => t.BarOrderId == order.Id, ct);
        var required = ticket.RequiredPaymentTzs;
        Assert.True(required > 0);
        var payments = new RecordBarOrderPaymentCommandHandler(db);
        await payments.Handle(new(order.Id, required - 1, "Cash", null, seed.manager.Id), ct);
        Assert.Equal(BarTicketStatus.AwaitingPayment, ticket.Status);
        await payments.Handle(new(order.Id, 1, "Cash", null, seed.manager.Id), ct);
        Assert.Equal(BarTicketStatus.Queued, ticket.Status);
    }

    [Fact]
    public async Task TemporaryCounterRule_ResistsClientDowngrade_AndExpires()
    {
        await using var db = CreateDb();
        var seed = await SeedLoungeAsync(db);
        var ct = CancellationToken.None;
        var rule = new BarCounterPolicy { StationId = seed.stnBeer.Id, Mode = "PayFirst",
            ManagerId = seed.manager.Id, FromUtc = DateTime.UtcNow.AddHours(-2), UntilUtc = DateTime.UtcNow.AddHours(2) };
        db.BarCounterPolicies.Add(rule);
        await db.SaveChangesAsync();
        var handler = new CreateBarOrderCommandHandler(db);
        var order = await handler.Handle(new(seed.buId, null, "Counter", "OpenTab",
            [new(seed.kili.Id, null, "WholeUnit", 1)], seed.manager.Id), ct);
        Assert.Equal("AwaitingPayment", Assert.Single(order.Tickets).Status);
        rule.UntilUtc = DateTime.UtcNow.AddMinutes(-1);
        await db.SaveChangesAsync();
        var modes = await BarCounterRules.ModesAsync(db, [seed.stnBeer], ct);
        Assert.Equal(seed.stnBeer.DefaultPaymentMode, modes[seed.stnBeer.Id]);
    }

    [Fact]
    public async Task VenueZone_CanAddMoreTables_SafelyMinimizeIdleTables_AndReactivate()
    {
        await using var db = CreateDb();
        var seed = await SeedLoungeAsync(db);
        var audit = CreateAudit(db);
        var ct = CancellationToken.None;
        var zoneId = seed.mainTable.VenueZoneId;

        // 1. Add 3 more tables to existing Main Floor zone
        var addHandler = new AddBatchVenueTablesCommandHandler(db, audit);
        var added = await addHandler.Handle(new AddBatchVenueTablesCommand(zoneId, 3, "T", 4, seed.manager.Id), ct);
        Assert.Equal(3, added.Count);

        var activeAfterAdd = await db.VenueTables.Where(t => t.VenueZoneId == zoneId && t.IsActive).ToListAsync(ct);
        Assert.Equal(4, activeAfterAdd.Count); // 1 seeded + 3 added

        // 2. Open an unpaid tab on seed.mainTable so it cannot be minimized
        await new CreateBarOrderCommandHandler(db).Handle(
            new(seed.buId, seed.mainTable.Id, seed.mainTable.Label, "OpenTab",
                [new(seed.kili.Id, null, "WholeUnit", 1)], seed.manager.Id), ct);

        // Trying to explicitly remove the occupied table must throw
        var reduceHandler = new ReduceVenueTablesCommandHandler(db, audit);
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            reduceHandler.Handle(new ReduceVenueTablesCommand(zoneId, null, [seed.mainTable.Id], seed.manager.Id), ct));

        // Trying to minimize more than the 3 idle tables must throw
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            reduceHandler.Handle(new ReduceVenueTablesCommand(zoneId, 4, null, seed.manager.Id), ct));

        // 3. Minimize 2 idle tables safely (removes highest-numbered idle tables)
        var reduced = await reduceHandler.Handle(new ReduceVenueTablesCommand(zoneId, 2, null, seed.manager.Id), ct);
        Assert.Equal(2, reduced.RemovedCount);
        Assert.Equal(2, reduced.RemainingCount);

        var activeAfterReduce = await db.VenueTables.Where(t => t.VenueZoneId == zoneId && t.IsActive).ToListAsync(ct);
        Assert.Equal(2, activeAfterReduce.Count);
        Assert.Contains(activeAfterReduce, t => t.Id == seed.mainTable.Id);

        // 4. Adding 2 tables back cleanly reactivates the minimized slots without duplicate-label collisions
        var readded = await addHandler.Handle(new AddBatchVenueTablesCommand(zoneId, 2, "T", 6, seed.manager.Id), ct);
        Assert.Equal(2, readded.Count);
        Assert.All(readded, t => Assert.Equal(6, t.Capacity));
        var activeFinal = await db.VenueTables.Where(t => t.VenueZoneId == zoneId && t.IsActive).CountAsync(ct);
        Assert.Equal(4, activeFinal);
    }
}
