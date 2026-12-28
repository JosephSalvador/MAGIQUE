using System.Security.Claims;
using System.Text.Json;
using Magique.Api.Controllers;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Bar;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using MediatR;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace Magique.Application.Tests;

public sealed class StorekeeperWorkflowTests
{
    private sealed class Pins(MagiqueDbContext db) : IStepUpPinVerifier
    {
        public async Task<EmployeeUser> VerifyAndAuditAsync(Guid actorUserId, string? plainPin, string action, string category,
            string resource, string resourceId, string? reason = null, Dictionary<string, object>? metadata = null,
            CancellationToken cancellationToken = default)
        {
            if (plainPin != "1234") throw new UnauthorizedAccessException("Invalid PIN");
            return await db.Users.SingleAsync(u => u.Id == actorUserId, cancellationToken);
        }
    }

    private sealed class NullMediator : IMediator
    {
        public Task<TResponse> Send<TResponse>(IRequest<TResponse> request, CancellationToken cancellationToken = default) => throw new NotSupportedException();
        public Task Send<TRequest>(TRequest request, CancellationToken cancellationToken = default) where TRequest : IRequest => throw new NotSupportedException();
        public Task<object?> Send(object request, CancellationToken cancellationToken = default) => throw new NotSupportedException();
        public Task Publish(object notification, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public Task Publish<TNotification>(TNotification notification, CancellationToken cancellationToken = default) where TNotification : INotification => Task.CompletedTask;
        public IAsyncEnumerable<TResponse> CreateStream<TResponse>(IStreamRequest<TResponse> request, CancellationToken cancellationToken = default) => throw new NotSupportedException();
        public IAsyncEnumerable<object?> CreateStream(object request, CancellationToken cancellationToken = default) => throw new NotSupportedException();
    }

    private sealed class Fixture : IAsyncDisposable
    {
        public MagiqueDbContext Db { get; }
        public BusinessUnit Unit { get; } = new() { Name = "Test Lounge", Code = "STK" };
        public EmployeeUser Storekeeper { get; private set; } = null!;
        public EmployeeUser Manager { get; private set; } = null!;
        public EmployeeUser Waiter { get; private set; } = null!;
        public BarStation Kitchen { get; private set; } = null!;
        public BarStation FrontBar { get; private set; } = null!;
        public BarProduct Safari { get; private set; } = null!;
        public BarProduct Eggs { get; private set; } = null!;

        public Fixture() => Db = new(new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning)).Options);

        public async Task Initialize()
        {
            Db.BusinessUnits.Add(Unit);
            EmployeeUser User(UserRole role) => new()
            {
                EmployeeCode = role.ToString(),
                FullName = role.ToString(),
                Email = role + "@store.test",
                Role = role,
                BusinessUnitId = Unit.Id,
                Scope = UserScope.BusinessUnit,
                AccountStatus = AccountStatus.Active
            };
            Storekeeper = User(UserRole.MainStoreManager);
            Manager = User(UserRole.BarOperationsManager);
            Waiter = User(UserRole.WaiterFloorStaff);
            Db.Users.AddRange(Storekeeper, Manager, Waiter);

            Kitchen = new BarStation { BusinessUnitId = Unit.Id, Code = "KIT", Name = "Jikoni", StationType = BarStationType.Kitchen, IsActive = true };
            FrontBar = new BarStation { BusinessUnitId = Unit.Id, Code = "BAR1", Name = "Bar 1", StationType = BarStationType.LocalBeerAndSoda, IsActive = true };
            Db.BarStations.AddRange(Kitchen, FrontBar);

            Safari = new BarProduct
            {
                BusinessUnitId = Unit.Id,
                Code = "P0001",
                Name = "Safari Lager",
                Category = "Beer",
                UnitType = "BTL",
                UnitsPerCrate = 24,
                CostPriceTzs = 2400,
                PriceTzs = 3500,
                MainStoreUnits = 100,
                FrontBarUnits = 20,
                MinReorderPoint = 24,
                IsActive = true
            };
            Eggs = new BarProduct
            {
                BusinessUnitId = Unit.Id,
                Code = "P0006",
                Name = "Mayai",
                Category = "Food",
                UnitType = "PIECE",
                UnitsPerCrate = 30,
                CostPriceTzs = 400,
                PriceTzs = 1000,
                MainStoreUnits = 60,
                FrontBarUnits = 0,
                MinReorderPoint = 30,
                IsActive = true
            };
            Db.BarProducts.AddRange(Safari, Eggs);
            await Db.SaveChangesAsync();
        }

        public BarController Controller(EmployeeUser? actor = null)
        {
            actor ??= Storekeeper;
            return new BarController(new NullMediator(), Db, new Pins(Db))
            {
                ControllerContext = new ControllerContext
                {
                    HttpContext = new DefaultHttpContext
                    {
                        User = new ClaimsPrincipal(new ClaimsIdentity([
                            new Claim(ClaimTypes.NameIdentifier, actor.Id.ToString()),
                            new Claim(ClaimTypes.Role, actor.Role.ToString())
                        ], "test"))
                    }
                }
            };
        }

        public Task<IActionResult> Exec(BarController.StorekeeperCommand cmd, EmployeeUser? actor = null) =>
            Controller(actor).StorekeeperExecute(Unit.Id, cmd, default);

        public StorekeeperWorkflow State => JsonSerializer.Deserialize<StorekeeperWorkflow>(
            Db.SystemSettings.Single(s => s.Key == "bar.storekeeper-workflow.v1").Value)!;

        public ValueTask DisposeAsync() => Db.DisposeAsync();
    }

    private static JsonElement Json(IActionResult result) => JsonSerializer.SerializeToElement(
        Assert.IsType<OkObjectResult>(result).Value,
        new JsonSerializerOptions(JsonSerializerDefaults.Web));

    [Fact]
    public async Task ReceiveStock_ConvertsCratesToBaseUnits_RemainsPendingUntilManagerApproves_AndTracksPriceAndExpiry()
    {
        await using var f = new Fixture();
        await f.Initialize();

        var rcvReqId = Guid.NewGuid();
        var submit = await f.Exec(new BarController.StorekeeperCommand(
            rcvReqId,
            "SubmitReceiving",
            SupplierName: "TBL Depot",
            LocationId: StorekeeperRules.MainStoreId,
            Lines: [new BarController.StoreLineInput(f.Safari.Id, "Crate 24", PackFactor: 24, Quantity: 2, UnitBuyCostTzs: 60000, ExpiryDate: "2027-06-30")]));
        var body = Json(submit);
        Assert.True(body.GetProperty("success").GetBoolean());
        Assert.Equal("Pending", body.GetProperty("receiving").GetProperty("status").GetString());
        Assert.Equal(48, body.GetProperty("receiving").GetProperty("totalBaseUnits").GetInt32());
        Assert.Equal(120000m, body.GetProperty("receiving").GetProperty("totalCostTzs").GetDecimal());
        // Stock must NOT increase before manager approval!
        Assert.Equal(100, f.Safari.MainStoreUnits);

        // Storekeeper cannot approve own submission
        var selfApprove = await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "Decide", ResourceId: rcvReqId, Approve: true, Decision: "Self", Pin: "1234"), f.Storekeeper);
        Assert.IsType<ForbidResult>(selfApprove);

        // Independent Manager approves with PIN
        var approved = await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "Decide", ResourceId: rcvReqId, Approve: true, Decision: "Verified delivery note", Pin: "1234"), f.Manager);
        Assert.True(Json(approved).GetProperty("success").GetBoolean());
        Assert.Equal(148, f.Safari.MainStoreUnits);
        Assert.Equal(2500m, f.Safari.CostPriceTzs); // 60,000 / 24 = 2,500
        Assert.Single(f.State.PriceChanges);
        Assert.Equal(2400m, f.State.PriceChanges[0].PreviousCostTzs);
        Assert.Equal(2500m, f.State.PriceChanges[0].NewCostTzs);
        Assert.Single(f.State.ExpiryBatches);
        Assert.Equal("2027-06-30", f.State.ExpiryBatches[0].ExpiryDate);
    }

    [Fact]
    public async Task OneWayTransfer_PostsImmediately_DeductsMainStoreAndAddsDestination_IsIdempotent_AndBlocksInsufficientStock()
    {
        await using var f = new Fixture();
        await f.Initialize();

        // Over-transfer must be rejected with 409 Conflict
        var tooMuch = await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(),
            "PostTransfer",
            FromLocationId: StorekeeperRules.MainStoreId,
            ToLocationId: f.Kitchen.Id.ToString(),
            Lines: [new BarController.StoreLineInput(f.Safari.Id, "Crate 24", PackFactor: 24, Quantity: 5)]));
        Assert.IsType<ConflictObjectResult>(tooMuch);
        Assert.Equal(100, f.Safari.MainStoreUnits);

        // Valid transfer posts immediately (no manager approval or receiver confirmation)
        var reqId = Guid.NewGuid();
        var cmd = new BarController.StorekeeperCommand(
            reqId,
            "PostTransfer",
            FromLocationId: StorekeeperRules.MainStoreId,
            ToLocationId: f.Kitchen.Id.ToString(),
            ReceivedByName: "Chef Musa",
            Lines: [new BarController.StoreLineInput(f.Eggs.Id, "Tray 30", PackFactor: 30, Quantity: 1)]);
        var posted = Json(await f.Exec(cmd));
        Assert.Equal("Posted", posted.GetProperty("transfer").GetProperty("status").GetString());
        Assert.Equal(30, f.Eggs.MainStoreUnits);
        var kitchenBal = await f.Db.StationStockBalances.SingleAsync(b => b.BarStationId == f.Kitchen.Id && b.BarProductId == f.Eggs.Id);
        Assert.Equal(30, kitchenBal.SealedUnits);

        // Retry with same RequestId is idempotent
        await f.Exec(cmd);
        Assert.Equal(30, f.Eggs.MainStoreUnits);
        Assert.Single(f.State.Transfers);

        // Kitchen transfer must NOT be treated as ingredient consumption
        var ws = Json(await f.Controller().StorekeeperWorkspace(f.Unit.Id, default));
        Assert.Equal(0, ws.GetProperty("ingredientConsumption").GetArrayLength());
    }

    [Fact]
    public async Task StockCount_ComputesDifferenceAutomatically_RequiresReason_AndUpdatesStockOnlyOnManagerApproval()
    {
        await using var f = new Fixture();
        await f.Initialize();

        // Missing reason when shortage exists -> 400 BadRequest
        var noReason = await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(),
            "SubmitStockCount",
            LocationId: StorekeeperRules.MainStoreId,
            CountLines: [new BarController.StoreCountLineInput(f.Safari.Id, 95)]));
        Assert.IsType<BadRequestObjectResult>(noReason);

        var cntId = Guid.NewGuid();
        var submitted = Json(await f.Exec(new BarController.StorekeeperCommand(
            cntId,
            "SubmitStockCount",
            LocationId: StorekeeperRules.MainStoreId,
            Reason: "5 bottles missing during count",
            CountLines: [
                new BarController.StoreCountLineInput(f.Safari.Id, 95),
                new BarController.StoreCountLineInput(f.Eggs.Id, 63),
            ])));
        Assert.Equal("Pending", submitted.GetProperty("stockCount").GetProperty("status").GetString());
        Assert.Equal(5, submitted.GetProperty("stockCount").GetProperty("totalShortageUnits").GetInt32());
        Assert.Equal(3, submitted.GetProperty("stockCount").GetProperty("totalExcessUnits").GetInt32());
        // Stock unchanged while pending
        Assert.Equal(100, f.Safari.MainStoreUnits);
        Assert.Equal(60, f.Eggs.MainStoreUnits);

        // Manager approves -> balances adjusted
        await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "Decide", ResourceId: cntId, Approve: true, Decision: "Recount confirmed", Pin: "1234"), f.Manager);
        Assert.Equal(95, f.Safari.MainStoreUnits);
        Assert.Equal(63, f.Eggs.MainStoreUnits);
    }

    [Fact]
    public async Task DamageWastage_PendingUntilManagerApproval_AndWaiterForbidden()
    {
        await using var f = new Fixture();
        await f.Initialize();

        // Waiter cannot access storekeeper workspace or commands
        Assert.IsType<ForbidResult>(await f.Controller(f.Waiter).StorekeeperWorkspace(f.Unit.Id, default));

        var dmgId = Guid.NewGuid();
        var submitted = Json(await f.Exec(new BarController.StorekeeperCommand(
            dmgId,
            "SubmitDamage",
            LocationId: StorekeeperRules.MainStoreId,
            ProductId: f.Eggs.Id,
            Quantity: 6,
            Category: "Breakage",
            Reason: "Tray dropped while shelving")));
        Assert.Equal("Pending", submitted.GetProperty("damage").GetProperty("status").GetString());
        Assert.Equal(60, f.Eggs.MainStoreUnits);

        // Manager approves
        await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "Decide", ResourceId: dmgId, Approve: true, Decision: "Confirmed broken eggs", Pin: "1234"), f.Manager);
        Assert.Equal(54, f.Eggs.MainStoreUnits);
    }

    [Fact]
    public async Task Drafts_AndNameOnlySuppliers_WorkCleanly()
    {
        await using var f = new Fixture();
        await f.Initialize();

        var sup = Json(await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "CreateSupplier", SupplierName: "Kariakoo Wholesalers")));
        var supId = sup.GetProperty("supplier").GetProperty("id").GetGuid();

        var d1 = Guid.NewGuid();
        var d2 = Guid.NewGuid();
        await f.Exec(new BarController.StorekeeperCommand(
            d1, "SaveDraft", Kind: "Receiving", SupplierId: supId,
            Lines: [new BarController.StoreLineInput(f.Safari.Id, "Crate 24", 24, 1, 60000)]));
        await f.Exec(new BarController.StorekeeperCommand(
            d2, "SaveDraft", Kind: "Receiving", SupplierName: StorekeeperRules.GeneralSupplierName,
            Lines: [new BarController.StoreLineInput(f.Eggs.Id, "Tray 30", 30, 1, 12000)]));
        Assert.Equal(2, f.State.Drafts.Count);

        // Submitting d1 removes d1 while preserving d2
        await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "SubmitReceiving", DraftId: d1, SupplierId: supId,
            Lines: [new BarController.StoreLineInput(f.Safari.Id, "Crate 24", 24, 1, 60000)]));
        Assert.Single(f.State.Drafts);
        Assert.Equal(d2, f.State.Drafts[0].Id);
    }

    [Fact]
    public async Task ProductAndCategory_RegisterAndEditWithoutApproval_IngredientHidesSellPrice_AndNeverAddsStock()
    {
        await using var f = new Fixture();
        await f.Initialize();

        var catRes = Json(await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "CreateCategory", CategoryName: "Snacks", DefaultStationId: f.Kitchen.Id)));
        Assert.True(catRes.GetProperty("success").GetBoolean());

        var prodReqId = Guid.NewGuid();
        var prodRes = Json(await f.Exec(new BarController.StorekeeperCommand(
            prodReqId, "CreateProduct", Name: "Karanga Pack", CategoryName: "Snacks",
            UnitType: "PIECE", IsIngredient: false, SellingPriceTzs: 2000, UnitsPerCrate: 12, MinReorderPoint: 10)));
        Assert.True(prodRes.GetProperty("success").GetBoolean());
        var created = await f.Db.BarProducts.SingleAsync(p => p.Id == prodReqId);
        Assert.Equal(0, created.MainStoreUnits); // Registration does NOT add stock
        Assert.Equal(2000m, created.PriceTzs);
        Assert.Equal(f.Kitchen.Id, created.DefaultStationId); // Inherited from category

        var ingId = Guid.NewGuid();
        await f.Exec(new BarController.StorekeeperCommand(
            ingId, "CreateProduct", Name: "Mafuta ya kupikia", CategoryName: "Ingredients",
            UnitType: "LITRE", IsIngredient: true, SellingPriceTzs: 9999));
        var ing = await f.Db.BarProducts.SingleAsync(p => p.Id == ingId);
        Assert.Equal(0m, ing.PriceTzs); // Ingredient has no selling price
        Assert.False(ing.AllowWholeBottleSale);

        // Storekeeper can edit product & rename category immediately without approval
        await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "UpdateProduct", ProductId: prodReqId, Name: "Karanga Roasted",
            CategoryName: "Snacks", SellingPriceTzs: 2500));
        Assert.Equal("Karanga Roasted", created.Name);
        Assert.Equal(2500m, created.PriceTzs);

        await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "UpdateCategory", TargetCategoryName: "Snacks", CategoryName: "Bites"));
        Assert.Equal("Bites", created.Category);
    }

    [Fact]
    public async Task ProductAndCategoryDeletion_RequiresManagerApproval_ReassignsProducts_AndPreservesHistory()
    {
        await using var f = new Fixture();
        await f.Initialize();

        // Request product deletion -> stays Active while pending
        var delProdId = Guid.NewGuid();
        var delProdRes = Json(await f.Exec(new BarController.StorekeeperCommand(
            delProdId, "RequestDeleteProduct", ProductId: f.Safari.Id, Reason: "Discontinued bottle size")));
        Assert.Equal("Pending", delProdRes.GetProperty("deletionRequest").GetProperty("status").GetString());
        Assert.True(f.Safari.IsActive);

        // Storekeeper cannot approve own deletion request
        Assert.IsType<ForbidResult>(await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "Decide", ResourceId: delProdId, Approve: true, Decision: "Self", Pin: "1234"), f.Storekeeper));

        // Manager approves -> soft-deactivated, row still exists in DB (history preserved)
        await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "Decide", ResourceId: delProdId, Approve: true, Decision: "Confirmed removal", Pin: "1234"), f.Manager);
        Assert.False(f.Safari.IsActive);
        Assert.NotNull(await f.Db.BarProducts.FindAsync(f.Safari.Id));

        // Category deletion with active products MUST require destination category
        var badCatDel = await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "RequestDeleteCategory", TargetCategoryName: "Food", Reason: "Merge categories"));
        Assert.IsType<BadRequestObjectResult>(badCatDel);

        var delCatId = Guid.NewGuid();
        await f.Exec(new BarController.StorekeeperCommand(
            delCatId, "RequestDeleteCategory", TargetCategoryName: "Food",
            ReassignToCategoryName: "Vyakula", Reason: "Standardize Swahili category name"));
        Assert.Equal("Food", f.Eggs.Category); // Unchanged while pending

        // Manager approves -> Eggs moves to Vyakula
        await f.Exec(new BarController.StorekeeperCommand(
            Guid.NewGuid(), "Decide", ResourceId: delCatId, Approve: true, Decision: "Merged", Pin: "1234"), f.Manager);
        Assert.Equal("Vyakula", f.Eggs.Category);
    }
}
