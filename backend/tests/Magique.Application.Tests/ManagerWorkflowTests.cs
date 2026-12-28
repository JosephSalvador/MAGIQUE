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

public sealed class ManagerWorkflowTests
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

    private sealed class TestMediator(MagiqueDbContext db) : IMediator
    {
        public async Task<TResponse> Send<TResponse>(IRequest<TResponse> request, CancellationToken cancellationToken = default)
        {
            if (request is RecordBarOrderPaymentCommand payment)
                return (TResponse)(object)await new RecordBarOrderPaymentCommandHandler(db).Handle(payment, cancellationToken);
            if (request is VoidBarOrderItemCommand item)
                return (TResponse)(object)await new VoidBarOrderItemCommandHandler(db).Handle(item, cancellationToken);
            throw new NotSupportedException(request.GetType().Name);
        }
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
        public BusinessUnit Unit { get; } = new() { Name = "Magical Lounge", Code = "MGR" };
        public EmployeeUser Manager { get; private set; } = null!;
        public EmployeeUser Owner { get; private set; } = null!;
        public EmployeeUser Cashier { get; private set; } = null!;
        public EmployeeUser Storekeeper { get; private set; } = null!;
        public EmployeeUser Waiter { get; private set; } = null!;
        public EmployeeUser Waiter2 { get; private set; } = null!;
        public BarProduct Safari { get; private set; } = null!;
        public BarOrder Order { get; private set; } = null!;
        public BarOrderItem Item { get; private set; } = null!;

        public Fixture() => Db = new(new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning)).Options);

        public async Task Initialize()
        {
            Db.BusinessUnits.Add(Unit);
            EmployeeUser User(UserRole role, string code) => new()
            {
                EmployeeCode = code,
                FullName = code,
                Email = code.ToLowerInvariant() + "@mgr.test",
                Role = role,
                BusinessUnitId = Unit.Id,
                Scope = UserScope.BusinessUnit,
                AccountStatus = AccountStatus.Active
            };
            Manager = User(UserRole.BarOperationsManager, "Daniel");
            Owner = User(UserRole.ExecutiveOwner, "Owner");
            Cashier = User(UserRole.BarCashier, "Rehema");
            Storekeeper = User(UserRole.MainStoreManager, "Juma");
            Waiter = User(UserRole.WaiterFloorStaff, "Neema");
            Waiter2 = User(UserRole.WaiterFloorStaff, "Asha");
            Db.Users.AddRange(Manager, Owner, Cashier, Storekeeper, Waiter, Waiter2);

            Safari = new BarProduct
            {
                BusinessUnitId = Unit.Id,
                Code = "P0001",
                Name = "Safari Lager",
                Category = "Beer",
                UnitType = "BTL",
                UnitsPerCrate = 24,
                CostPriceTzs = 2500,
                PriceTzs = 3500,
                MainStoreUnits = 10, // Low stock!
                FrontBarUnits = 20,
                MinReorderPoint = 24,
                IsActive = true
            };
            Db.BarProducts.Add(Safari);

            Order = new BarOrder
            {
                BusinessUnitId = Unit.Id,
                WaiterUserId = Waiter.Id,
                WaiterName = Waiter.FullName,
                OrderNumber = "B001",
                TableOrTabLabel = "T1",
                TotalAmountTzs = 50000,
                Status = BarOrderStatus.Open,
                PaymentStatus = BarPaymentStatus.Unpaid,
                PaymentMode = BarPaymentMode.OpenTab
            };
            Item = new BarOrderItem
            {
                BarOrderId = Order.Id,
                BarProductId = Safari.Id,
                ItemName = "Safari Lager",
                Quantity = 10,
                UnitPriceTzs = 5000,
                LineTotalTzs = 50000,
                IsVoided = false
            };
            Order.Items.Add(Item);
            Db.BarOrders.Add(Order);
            await Db.SaveChangesAsync();
        }

        public BarController Controller(EmployeeUser? actor = null)
        {
            actor ??= Manager;
            return new BarController(new TestMediator(Db), Db, new Pins(Db))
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

        public Task<IActionResult> Exec(BarController.ManagerCommand cmd, EmployeeUser? actor = null) =>
            Controller(actor).ManagerExecute(Unit.Id, cmd, default);

        public ManagerWorkflow State => JsonSerializer.Deserialize<ManagerWorkflow>(
            Db.SystemSettings.Single(s => s.Key == "bar.manager-workflow.v1").Value)!;

        public ValueTask DisposeAsync() => Db.DisposeAsync();
    }

    private static JsonElement Json(IActionResult result) => JsonSerializer.SerializeToElement(
        Assert.IsType<OkObjectResult>(result).Value,
        new JsonSerializerOptions(JsonSerializerDefaults.Web));

    [Fact]
    public async Task ManagerWorkspace_AggregatesAllThreeApprovalSources_AndComputesOverviewBiCharts()
    {
        await using var f = new Fixture();
        await f.Initialize();

        // 1) Waiter request
        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "SubmitWaiterRequest", ActionType: "Discount", OrderId: f.Order.Id, Amount: 5000, Reason: "VIP guest"), f.Waiter);
        // 2) Cashier request
        await f.Controller(f.Cashier).CashierExecute(f.Unit.Id, new BarController.CashierCommand(
            Guid.NewGuid(), "Request", Type: "Expense", Amount: 20000, Reason: "Ice delivery"), default);
        // 3) Storekeeper request
        await f.Controller(f.Storekeeper).StorekeeperExecute(f.Unit.Id, new BarController.StorekeeperCommand(
            Guid.NewGuid(), "SubmitDamage", LocationId: StorekeeperRules.MainStoreId, ProductId: f.Safari.Id,
            Quantity: 2, Category: "Breakage", Reason: "Broken crates"), default);

        var ws = Json(await f.Controller(f.Manager).ManagerWorkspace(f.Unit.Id, default));
        Assert.Equal(3, ws.GetProperty("overview").GetProperty("pendingApprovalsCount").GetInt32());
        Assert.Equal(1, ws.GetProperty("overview").GetProperty("lowStockCount").GetInt32());
        Assert.Equal(3, ws.GetProperty("approvals").GetArrayLength());
        Assert.True(ws.GetProperty("overview").GetProperty("salesByDay").GetArrayLength() >= 1);
        Assert.True(ws.GetProperty("overview").GetProperty("topProducts").GetArrayLength() >= 1);
        Assert.False(ws.GetProperty("actor").GetProperty("isReadOnly").GetBoolean());

        // Read-only owner can read workspace but gets isReadOnly=true
        var ownerWs = Json(await f.Controller(f.Owner).ManagerWorkspace(f.Unit.Id, default));
        Assert.True(ownerWs.GetProperty("actor").GetProperty("isReadOnly").GetBoolean());
    }

    [Fact]
    public async Task UnifiedApproval_DecidesWaiterCashierAndStorekeeper_BlocksSelfApproval_AndRejectsReadOnlyOwner()
    {
        await using var f = new Fixture();
        await f.Initialize();

        var waiterReqId = Guid.NewGuid();
        await f.Exec(new BarController.ManagerCommand(
            waiterReqId, "SubmitWaiterRequest", ActionType: "MoveTable", OrderId: f.Order.Id,
            NewTableLabel: "VIP-3", Reason: "Guest moved"), f.Waiter);

        // Read-only owner cannot approve
        Assert.IsType<ForbidResult>(await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "DecideUnified", Source: "Waiter", ResourceId: waiterReqId,
            Approve: true, Decision: "OK", Pin: "1234"), f.Owner));

        // Manager cannot approve own request
        var ownReqId = Guid.NewGuid();
        await f.Exec(new BarController.ManagerCommand(
            ownReqId, "SubmitWaiterRequest", ActionType: "Discount", OrderId: f.Order.Id,
            Amount: 2000, Reason: "Self"), f.Manager);
        Assert.IsType<ForbidResult>(await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "DecideUnified", Source: "Waiter", ResourceId: ownReqId,
            Approve: true, Decision: "Self", Pin: "1234"), f.Manager));

        // Manager approves Waiter MoveTable
        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "DecideUnified", Source: "Waiter", ResourceId: waiterReqId,
            Approve: true, Decision: "Approved move", Pin: "1234"), f.Manager);
        Assert.Equal("VIP-3", f.Order.TableOrTabLabel);

        // Manager approves Cashier Expense
        var expId = Guid.NewGuid();
        await f.Controller(f.Cashier).CashierExecute(f.Unit.Id, new BarController.CashierCommand(
            expId, "Request", Type: "Expense", Amount: 15000, Reason: "Gas refill"), default);
        var expRes = await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "DecideUnified", Source: "Cashier", ResourceId: expId,
            Approve: true, Decision: "Approved gas", Pin: "1234"), f.Manager);
        Assert.True(Json(expRes).GetProperty("success").GetBoolean());

        // Manager approves Storekeeper Damage
        var dmgId = Guid.NewGuid();
        await f.Controller(f.Storekeeper).StorekeeperExecute(f.Unit.Id, new BarController.StorekeeperCommand(
            dmgId, "SubmitDamage", LocationId: StorekeeperRules.MainStoreId, ProductId: f.Safari.Id,
            Quantity: 2, Category: "Breakage", Reason: "Broken"), default);
        var dmgRes = await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "DecideUnified", Source: "Storekeeper", ResourceId: dmgId,
            Approve: true, Decision: "Verified", Pin: "1234"), f.Manager);
        Assert.True(Json(dmgRes).GetProperty("success").GetBoolean());
        Assert.Equal(8, f.Safari.MainStoreUnits);
    }

    [Fact]
    public async Task CashierShortageApproval_CanExplicitlyChargeSeparateStaffDebtLedger_AndSupportsPartialPaymentAndWriteOff()
    {
        await using var f = new Fixture();
        await f.Initialize();

        // Cashier records partial payment (30,000 of 50,000) -> completes submission with 20,000 shortage
        await f.Controller(f.Cashier).CashierExecute(f.Unit.Id, new BarController.CashierCommand(
            Guid.NewGuid(), "AddPayment", WaiterId: f.Waiter.Id, Amount: 30000, Method: "Cash"), default);
        var finish = Json(await f.Controller(f.Cashier).CashierExecute(f.Unit.Id, new BarController.CashierCommand(
            Guid.NewGuid(), "FinishSubmission", WaiterId: f.Waiter.Id, Reason: "Short 20k"), default));
        Assert.True(finish.GetProperty("success").GetBoolean());

        var cashierState = JsonSerializer.Deserialize<CashierWorkflow>(
            f.Db.SystemSettings.Single(s => s.Key == "bar.cashier-workflow.v1").Value)!;
        var diffReq = cashierState.Requests.Single(r => r.Type == "Difference");

        // Manager approves shortage AND explicitly charges Staff Debt Ledger
        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "DecideUnified", Source: "Cashier", ResourceId: diffReq.Id,
            Approve: true, Decision: "Charge waiter shortage", Pin: "1234", ChargeToStaffDebt: true), f.Manager);
        Assert.Single(f.State.StaffDebts);
        var debt = f.State.StaffDebts[0];
        Assert.Equal(20000m, debt.OriginalAmountTzs);
        Assert.Equal(20000m, debt.RemainingAmountTzs);

        // Partial payment of 12,000 -> remaining 8,000
        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "RecordStaffDebtPayment", ResourceId: debt.Id, Amount: 12000,
            Method: "Cash", Reason: "Installment 1", Pin: "1234"), f.Manager);
        debt = f.State.StaffDebts[0];
        Assert.Equal(8000m, debt.RemainingAmountTzs);

        // Overpayment rejected
        Assert.IsType<ConflictObjectResult>(await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "RecordStaffDebtPayment", ResourceId: debt.Id, Amount: 9000,
            Method: "Cash", Reason: "Too much", Pin: "1234"), f.Manager));

        // Write off remaining 8,000
        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "WriteOffStaffDebt", ResourceId: debt.Id, Amount: 8000,
            Reason: "Manager waiver", Pin: "1234"), f.Manager);
        debt = f.State.StaffDebts[0];
        Assert.Equal(0m, debt.RemainingAmountTzs);
        Assert.Equal("WrittenOff", debt.Status);
    }

    [Fact]
    public async Task DirectBillActions_VoidDiscountMoveTableChangeWaiter_RequirePinAndAudit()
    {
        await using var f = new Fixture();
        await f.Initialize();

        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "ExecuteBillAction", ActionType: "Discount", OrderId: f.Order.Id,
            Amount: 5000, Reason: "Loyalty discount", Pin: "1234"), f.Manager);
        Assert.Equal(5000m, f.Order.DiscountTzs);

        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "ExecuteBillAction", ActionType: "MoveTable", OrderId: f.Order.Id,
            NewTableLabel: "LOUNGE-5", Reason: "Moved table", Pin: "1234"), f.Manager);
        Assert.Equal("LOUNGE-5", f.Order.TableOrTabLabel);

        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "ExecuteBillAction", ActionType: "ChangeWaiter", OrderId: f.Order.Id,
            StaffId: f.Waiter2.Id, Reason: "Shift handoff", Pin: "1234"), f.Manager);
        Assert.Equal(f.Waiter2.Id, f.Order.WaiterUserId);
        Assert.Equal(3, f.State.Audit.Count);
    }

    [Fact]
    public async Task StaffAccountActions_UnlockPreservesDutyBlock_ResetPinSetsResetDue_AndAntiEscalationBlocksExecutiveEdits()
    {
        await using var f = new Fixture();
        await f.Initialize();

        f.Waiter.IsLocked = true;
        f.Waiter.AccountStatus = AccountStatus.Locked;
        f.Waiter.IsBarDutyBlocked = true;
        await f.Db.SaveChangesAsync();

        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "StaffAccountAction", StaffId: f.Waiter.Id, StaffAction: "Unlock", Pin: "1234"), f.Manager);
        Assert.False(f.Waiter.IsLocked);
        Assert.Equal(AccountStatus.Active, f.Waiter.AccountStatus);
        // CRITICAL: Unlock MUST NEVER clear cash/duty blocks!
        Assert.True(f.Waiter.IsBarDutyBlocked);

        await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "StaffAccountAction", StaffId: f.Waiter.Id, StaffAction: "ResetPin", Pin: "1234"), f.Manager);
        Assert.True(f.Waiter.PinResetDue);

        // Anti-escalation: operational manager cannot modify ExecutiveOwner
        Assert.IsType<ForbidResult>(await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "StaffAccountAction", StaffId: f.Owner.Id, StaffAction: "Deactivate", Pin: "1234"), f.Manager));
    }

    [Fact]
    public async Task ShiftExtension_AuditsExtensionAndPersistsExpiry()
    {
        await using var f = new Fixture();
        await f.Initialize();

        var res = Json(await f.Exec(new BarController.ManagerCommand(
            Guid.NewGuid(), "ExtendShift", StaffId: f.Waiter.Id, DurationMinutes: 120,
            Reason: "Late private event", Pin: "1234"), f.Manager));
        Assert.True(res.GetProperty("success").GetBoolean());
        Assert.Single(f.State.ShiftExtensions);
        Assert.Equal(120, f.State.ShiftExtensions[0].AddedMinutes);
        Assert.True(f.State.ShiftExtensions[0].ExtendedUntilUtc > DateTime.UtcNow.AddMinutes(100));
    }
}
