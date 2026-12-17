using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Bar;
using Magique.Domain.Common;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace Magique.Application.Tests;

public class BarEnterpriseBlueprintAcceptanceTests
{
    private static MagiqueDbContext CreateDb() =>
        new(new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase($"BarEnterprise_{Guid.NewGuid()}")
            .Options);

    [Fact]
    public void SixDigitPersonalPin_AcceptsSecure_AndRejectsTrivial()
    {
        Assert.True(PasswordValidator.ValidatePin("849271").IsValid);
        Assert.True(PasswordValidator.ValidatePin("5182").IsValid);
        Assert.False(PasswordValidator.ValidatePin("000000").IsValid);
        Assert.False(PasswordValidator.ValidatePin("123456").IsValid);
        Assert.False(PasswordValidator.ValidatePin("654321").IsValid);
        Assert.False(PasswordValidator.ValidatePin("12345").IsValid);
    }

    [Fact]
    public async Task PolicyPrecedence_GroupMandatory_OverridesLocalCounterPolicy()
    {
        await using var db = CreateDb();
        var buId = Guid.NewGuid();
        var st = new BarStation { BusinessUnitId = buId, Code = "STN-B", Name = "Counter B", DefaultPaymentMode = BarPaymentMode.OpenTab };
        db.BarStations.Add(st);
        db.BarCounterPolicies.AddRange(
            new BarCounterPolicy
            {
                BusinessUnitId = buId,
                StationId = st.Id,
                ManagerId = Guid.NewGuid(),
                Scope = BarPolicyScope.CounterTemporary,
                Mode = "OpenTab",
                Reason = "Local temp",
                FromUtc = DateTime.UtcNow.AddMinutes(-10),
                UntilUtc = DateTime.UtcNow.AddHours(4)
            },
            new BarCounterPolicy
            {
                BusinessUnitId = buId,
                StationId = Guid.Empty,
                ManagerId = Guid.NewGuid(),
                Scope = BarPolicyScope.GroupMandatory,
                Mode = "PayFirst",
                Reason = "Group holiday restriction",
                FromUtc = DateTime.UtcNow.AddMinutes(-5),
                UntilUtc = DateTime.UtcNow.AddHours(8)
            });
        await db.SaveChangesAsync();

        var modes = await BarCounterRules.ModesAsync(db, [st], default);
        Assert.Equal(BarPaymentMode.PayFirst, modes[st.Id]);
    }

    [Fact]
    public async Task PartialHandover_CreatesInvestigation_AndNotifiesSupervisors()
    {
        await using var db = CreateDb();
        var buId = Guid.NewGuid();
        var waiter = new EmployeeUser { FullName = "Juma Waiter", Role = UserRole.WaiterFloorStaff, BusinessUnitId = buId, AccountStatus = AccountStatus.Active };
        var cashier = new EmployeeUser { FullName = "Neema Cashier", Role = UserRole.BarCashier, BusinessUnitId = buId, AccountStatus = AccountStatus.Active };
        var supervisor = new EmployeeUser { FullName = "Asha Supervisor", Role = UserRole.BarSupervisor, BusinessUnitId = buId, AccountStatus = AccountStatus.Active };
        var order = new BarOrder
        {
            BusinessUnitId = buId,
            OrderNumber = "BAR-TEST-001",
            WaiterUserId = waiter.Id,
            WaiterName = waiter.FullName,
            PaymentMode = BarPaymentMode.PayFirst,
            PaymentStatus = BarPaymentStatus.Unpaid,
            Status = BarOrderStatus.Open,
            TotalAmountTzs = 200_000m,
            CashInTransitTzs = 200_000m
        };
        var batchId = Guid.NewGuid();
        var custody = new BarCashCustody
        {
            BusinessUnitId = buId,
            OrderId = order.Id,
            CollectorId = waiter.Id,
            Amount = 200_000m,
            BatchId = batchId,
            SubmittedAt = DateTime.UtcNow,
            Status = BarCashCustodyStatus.Submitted
        };
        db.Users.AddRange(waiter, cashier, supervisor);
        db.BarOrders.Add(order);
        db.BarCashCustodies.Add(custody);
        await db.SaveChangesAsync();

        await BarCounterRules.ReceiveAsync(db, buId, batchId, cashier.Id, 190_000m,
            new Dictionary<Guid, decimal> { [custody.Id] = 190_000m }, default);

        var reloadedCustody = await db.BarCashCustodies.SingleAsync(c => c.Id == custody.Id);
        Assert.Equal(BarCashCustodyStatus.PartiallyConfirmed, reloadedCustody.Status);
        Assert.Equal(10_000m, reloadedCustody.DiscrepancyAmount);

        var inv = await db.BarRevenueInvestigations.SingleAsync(i => i.BusinessUnitId == buId);
        Assert.Equal("PARTIAL_HANDOVER", inv.RuleCode);
        Assert.Equal(10_000m, inv.AmountImpactTzs);

        var notif = await db.Notifications.SingleAsync(n => n.RecipientUserId == supervisor.Id);
        Assert.Equal("BAR_CASH_DISCREPANCY", notif.Type);
    }

    [Fact]
    public async Task UnresolvedCashAtShiftClose_BlocksHandover_AndEscalates()
    {
        await using var db = CreateDb();
        var buId = Guid.NewGuid();
        var staff = new EmployeeUser { FullName = "Peter Bartender", Role = UserRole.FrontBarBartender, BusinessUnitId = buId, AccountStatus = AccountStatus.Active };
        var station = new BarStation { BusinessUnitId = buId, Code = "STN-A", Name = "Counter A" };
        var product = new BarProduct { BusinessUnitId = buId, Code = "SER", Name = "Serengeti", Category = "Beer", UnitType = "Bottle", PriceTzs = 3000m, CostPriceTzs = 2000m, DefaultStationId = station.Id };
        var order = new BarOrder { BusinessUnitId = buId, OrderNumber = "BAR-002", WaiterUserId = staff.Id, TotalAmountTzs = 30_000m, CashInTransitTzs = 30_000m, Status = BarOrderStatus.Open };
        db.Users.Add(staff);
        db.BarStations.Add(station);
        db.BarProducts.Add(product);
        db.BarOrders.Add(order);
        db.BarCashCustodies.Add(new BarCashCustody { BusinessUnitId = buId, OrderId = order.Id, CollectorId = staff.Id, Amount = 30_000m, Received = 0m, Status = BarCashCustodyStatus.Collected });
        await db.SaveChangesAsync();

        var handler = new CompleteBlindShiftHandoverCommandHandler(db, new NoopAuditService());

        await Assert.ThrowsAsync<InvalidOperationException>(() => handler.Handle(
            new CompleteBlindShiftHandoverCommand(station.Id, [new BlindShiftLineInput(product.Id, 10, 0, "None", null, null)], "Next", "849271", null, staff.Id),
            default));

        var esc = await db.BarRevenueInvestigations.SingleAsync(i => i.RuleCode == "UNRESOLVED_CASH_AT_SHIFT_CLOSE");
        Assert.Equal(BarAlertSeverity.Critical, esc.Severity);
        Assert.Equal(30_000m, esc.AmountImpactTzs);
    }

    [Fact]
    public async Task GroupManager_VenueIsolation_AndExecutiveConsolidatedFigures_PreventDoubleCounting()
    {
        await using var db = CreateDb();
        var buA = new BusinessUnit { Code = "BAR-A", Name = "Bar A", BusinessType = "Hospitality", IsActive = true };
        var buB = new BusinessUnit { Code = "BAR-B", Name = "Bar B", BusinessType = "Hospitality", IsActive = true };
        var groupMgr = new EmployeeUser { FullName = "Group Mgr A", Role = UserRole.GroupBarManager, Scope = UserScope.BusinessUnit, BusinessUnitId = buA.Id, AccountStatus = AccountStatus.Active };
        var owner = new EmployeeUser { FullName = "Executive Owner", Role = UserRole.ExecutiveOwner, Scope = UserScope.Global, AccountStatus = AccountStatus.Active };
        var orderA = new BarOrder { BusinessUnitId = buA.Id, OrderNumber = "A-1", TotalAmountTzs = 100_000m, PaidAmountTzs = 60_000m, CashInTransitTzs = 40_000m, Status = BarOrderStatus.Open, PaymentStatus = BarPaymentStatus.PartiallyPaid };
        var orderB = new BarOrder { BusinessUnitId = buB.Id, OrderNumber = "B-1", TotalAmountTzs = 200_000m, PaidAmountTzs = 200_000m, Status = BarOrderStatus.Completed, PaymentStatus = BarPaymentStatus.Paid };

        db.BusinessUnits.AddRange(buA, buB);
        db.Users.AddRange(groupMgr, owner);
        db.BarOrders.AddRange(orderA, orderB);
        db.BarOrderPayments.AddRange(
            new BarOrderPayment { BusinessUnitId = buA.Id, BarOrderId = orderA.Id, PaymentMethod = "Cash", AmountTzs = 60_000m, CashierUserId = owner.Id, CashierName = "Cashier" },
            new BarOrderPayment { BusinessUnitId = buB.Id, BarOrderId = orderB.Id, PaymentMethod = "M-Pesa", AmountTzs = 200_000m, CashierUserId = owner.Id, CashierName = "Cashier" });
        db.BarCashCustodies.Add(new BarCashCustody { BusinessUnitId = buA.Id, OrderId = orderA.Id, CollectorId = groupMgr.Id, Amount = 40_000m, Received = 0m, Status = BarCashCustodyStatus.Collected });
        await db.SaveChangesAsync();

        var handler = new GetHospitalityExecutiveOverviewQueryHandler(db);

        // Group Manager A only sees Bar A, never unassigned Bar B
        var gmOverview = await handler.Handle(new GetHospitalityExecutiveOverviewQuery(groupMgr.Id), default);
        Assert.Single(gmOverview.Venues);
        Assert.Equal(buA.Id, gmOverview.Venues[0].BusinessUnitId);
        Assert.Equal(60_000m, gmOverview.CashConfirmedTzs);
        Assert.Equal(40_000m, gmOverview.CashWithStaffTzs);

        // Executive Owner sees consolidated totals across both venues without double-counting
        var execOverview = await handler.Handle(new GetHospitalityExecutiveOverviewQuery(owner.Id), default);
        Assert.Equal(2, execOverview.TotalVenues);
        Assert.Equal(300_000m, execOverview.TodaySalesTzs);
        Assert.Equal(60_000m, execOverview.CashConfirmedTzs);
        Assert.Equal(200_000m, execOverview.MobileConfirmedTzs);
        Assert.Equal(40_000m, execOverview.CashWithStaffTzs);
    }

    [Fact]
    public async Task OfflineSync_SynchronizesExactlyOnce_AndIgnoresDuplicateRetry()
    {
        await using var db = CreateDb();
        var buId = Guid.NewGuid();
        var waiter = new EmployeeUser { FullName = "Offline Waiter", Role = UserRole.WaiterFloorStaff, BusinessUnitId = buId, AccountStatus = AccountStatus.Active };
        var order = new BarOrder { BusinessUnitId = buId, OrderNumber = "OFF-1", WaiterUserId = waiter.Id, TotalAmountTzs = 50_000m, Status = BarOrderStatus.Open };
        db.Users.Add(waiter);
        db.BarOrders.Add(order);
        await db.SaveChangesAsync();

        var handler = new SyncOfflineBarTransactionsCommandHandler(db, new NoopMediator());
        var tx = new OfflineBarTransactionInput(
            ClientTransactionId: "TILL-01-TX-999",
            DeviceId: "TILL-01",
            StationId: null,
            OperationType: "CashCollect",
            ClientTimestampUtc: DateTime.UtcNow,
            OrderId: order.Id,
            AmountTzs: 25_000m);

        var first = await handler.Handle(new SyncOfflineBarTransactionsCommand(buId, waiter.Id, [tx]), default);
        Assert.Equal("Applied", first.Single().Status);

        var second = await handler.Handle(new SyncOfflineBarTransactionsCommand(buId, waiter.Id, [tx]), default);
        Assert.Equal("AlreadySynced", second.Single().Status);

        Assert.Equal(1, await db.BarCashCustodies.CountAsync());
        Assert.Equal(25_000m, (await db.BarOrders.SingleAsync(o => o.Id == order.Id)).CashInTransitTzs);
    }

    [Fact]
    public async Task RevenueProtectionScan_DetectsCashLimit_AndDuplicatePaymentRef()
    {
        await using var db = CreateDb();
        var buId = Guid.NewGuid();
        var waiter = new EmployeeUser { FullName = "Heavy Cash Waiter", Role = UserRole.WaiterFloorStaff, BusinessUnitId = buId, AccountStatus = AccountStatus.Active };
        var order = new BarOrder { BusinessUnitId = buId, OrderNumber = "RP-1", WaiterUserId = waiter.Id, TotalAmountTzs = 250_000m, Status = BarOrderStatus.Open };
        db.Users.Add(waiter);
        db.BarOrders.Add(order);
        db.BarCashCustodies.Add(new BarCashCustody { BusinessUnitId = buId, OrderId = order.Id, CollectorId = waiter.Id, Amount = 220_000m, Received = 0m });
        db.BarOrderPayments.AddRange(
            new BarOrderPayment { BusinessUnitId = buId, BarOrderId = order.Id, PaymentMethod = "M-Pesa", ReferenceCode = "MPESA-DUP-777", AmountTzs = 10_000m, CashierUserId = waiter.Id },
            new BarOrderPayment { BusinessUnitId = buId, BarOrderId = order.Id, PaymentMethod = "M-Pesa", ReferenceCode = "MPESA-DUP-777", AmountTzs = 10_000m, CashierUserId = waiter.Id });
        await db.SaveChangesAsync();

        var scanHandler = new RunRevenueProtectionScanCommandHandler(db);
        int created = await scanHandler.Handle(new RunRevenueProtectionScanCommand(buId), default);

        Assert.Equal(2, created);
        var rules = await db.BarRevenueInvestigations.Select(i => i.RuleCode).ToListAsync();
        Assert.Contains("CASH_LIMIT_EXCEEDED", rules);
        Assert.Contains("DUPLICATE_PAYMENT_REF", rules);
    }

    private sealed class NoopAuditService : ISecurityAuditService
    {
        public Task LogAsync(string action, string category, string resource, string? resourceId = null,
            Guid? actorUserId = null, string? actorEmployeeCode = null, string? actorName = null,
            Guid? businessUnitId = null, string? businessUnitName = null, bool isSuccess = true,
            string? failureReason = null, string? metadataJson = null, CancellationToken cancellationToken = default) =>
            Task.CompletedTask;
    }

    private sealed class NoopMediator : IMediator
    {
        public Task<TResponse> Send<TResponse>(IRequest<TResponse> request, CancellationToken cancellationToken = default) =>
            Task.FromResult(default(TResponse)!);
        public Task Send<TRequest>(TRequest request, CancellationToken cancellationToken = default) where TRequest : IRequest =>
            Task.CompletedTask;
        public Task<object?> Send(object request, CancellationToken cancellationToken = default) =>
            Task.FromResult<object?>(null);
        public IAsyncEnumerable<TResponse> CreateStream<TResponse>(IStreamRequest<TResponse> request, CancellationToken cancellationToken = default) =>
            throw new NotImplementedException();
        public IAsyncEnumerable<object?> CreateStream(object request, CancellationToken cancellationToken = default) =>
            throw new NotImplementedException();
        public Task Publish(object notification, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public Task Publish<TNotification>(TNotification notification, CancellationToken cancellationToken = default) where TNotification : INotification =>
            Task.CompletedTask;
    }
}
