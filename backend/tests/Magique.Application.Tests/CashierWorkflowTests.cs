using System.Security.Claims;
using System.Text.Json;
using Magique.Api.Controllers;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Bar;
using Magique.Domain.Entities;
using Magique.Domain.Constants;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using MediatR;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Npgsql;

namespace Magique.Application.Tests;

public sealed class CashierPostgresFactAttribute : FactAttribute
{
    public CashierPostgresFactAttribute()
    {
        if (string.IsNullOrWhiteSpace(Environment.GetEnvironmentVariable("MAGIQUE_TEST_POSTGRES")))
            Skip = "Set MAGIQUE_TEST_POSTGRES to an isolated local PostgreSQL test server.";
    }
}

public sealed class CashierWorkflowTests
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
    private sealed class PaymentMediator(MagiqueDbContext db) : IMediator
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
        public Fixture(DbContextOptions<MagiqueDbContext>? options = null) => Db = new(options ?? new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString()).ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning)).Options);
        public BusinessUnit Unit { get; } = new() { Name = "Test lounge", Code = "QA" };
        public EmployeeUser Cashier { get; private set; } = null!;
        public EmployeeUser Manager { get; private set; } = null!;
        public EmployeeUser Waiter { get; private set; } = null!;
        public List<BarOrder> Orders { get; } = [];
        public async Task Initialize()
        {
            Db.BusinessUnits.Add(Unit);
            EmployeeUser User(UserRole role) => new() { EmployeeCode = role.ToString(), FullName = role.ToString(), Email = role + "@cashier.test", Role = role,
                BusinessUnitId = Unit.Id, Scope = UserScope.BusinessUnit, AccountStatus = AccountStatus.Active };
            Cashier = User(UserRole.BarCashier); Manager = User(UserRole.BarOperationsManager); Waiter = User(UserRole.WaiterFloorStaff);
            Db.Users.AddRange(Cashier, Manager, Waiter);
            foreach (var amount in new[] { 60000m, 40000m })
            {
                var order = new BarOrder { BusinessUnitId = Unit.Id, WaiterUserId = Waiter.Id, WaiterName = Waiter.FullName,
                    OrderNumber = "B-" + Orders.Count, TotalAmountTzs = amount, Status = BarOrderStatus.Open,
                    PaymentStatus = BarPaymentStatus.Unpaid, PaymentMode = BarPaymentMode.OpenTab };
                Orders.Add(order); Db.BarOrders.Add(order);
            }
            await Db.SaveChangesAsync();
        }
        public BarController Controller(EmployeeUser? actor = null)
        {
            actor ??= Cashier;
            return new BarController(new PaymentMediator(Db), Db, new Pins(Db)) { ControllerContext = new ControllerContext {
                HttpContext = new DefaultHttpContext { User = new ClaimsPrincipal(new ClaimsIdentity([
                    new Claim(ClaimTypes.NameIdentifier, actor.Id.ToString()), new Claim(ClaimTypes.Role, actor.Role.ToString())], "test")) } } };
        }
        public Task<IActionResult> Execute(BarController.CashierCommand input, EmployeeUser? actor = null) => Controller(actor).CashierExecute(Unit.Id, input, default);
        public CashierWorkflow State => JsonSerializer.Deserialize<CashierWorkflow>(Db.SystemSettings.Single(s => s.Key == "bar.cashier-workflow.v1").Value)!;
        public ValueTask DisposeAsync() => Db.DisposeAsync();
    }
    private static JsonElement Json(IActionResult result) => JsonSerializer.SerializeToElement(Assert.IsType<OkObjectResult>(result).Value,
        new JsonSerializerOptions(JsonSerializerDefaults.Web));

    [Fact]
    public void CashierIsNotAnAccountant_AndCannotRunPayrollOrPaySupplierAccounts()
    {
        var permissions = RolePermissionMatrix.GetPermissions(UserRole.BarCashier);
        Assert.DoesNotContain(Permissions.FinancePayrollRun, permissions);
        Assert.DoesNotContain(Permissions.FinancePayrollRead, permissions);
        Assert.DoesNotContain(Permissions.FinanceApManage, permissions);
        Assert.DoesNotContain(Permissions.FinanceApPay, permissions);
        Assert.DoesNotContain(AppModule.FinanceAccounting, RolePermissionMatrix.GetAuthorizedModules(UserRole.BarCashier));
        Assert.Contains(Permissions.BarRead, permissions);
    }

    [Fact]
    public async Task CashAndMobileAllocateOldestFirst_ReferenceOptional_AndRetryIsIdempotent()
    {
        await using var f = new Fixture(); await f.Initialize();
        var request = new BarController.CashierCommand(Guid.NewGuid(), "AddPayment", f.Waiter.Id, 70000, "M-Pesa");
        Assert.True(Json(await f.Execute(request)).GetProperty("success").GetBoolean());
        Assert.Equal(60000, f.Orders[0].PaidAmountTzs); Assert.Equal(10000, f.Orders[1].PaidAmountTzs);
        var count = await f.Db.BarOrderPayments.CountAsync();
        Assert.True(Json(await f.Execute(request)).GetProperty("success").GetBoolean());
        Assert.Equal(count, await f.Db.BarOrderPayments.CountAsync());
        Assert.Single(f.State.Receipts);
        Assert.Null(f.State.Receipts[0].Reference);
    }
    [Fact]
    public async Task SignedBillsRequireManager_UpdateAccount_AndSupportPartialThenFullPayment()
    {
        await using var f = new Fixture(); await f.Initialize();
        await f.Execute(new(Guid.NewGuid(), "SignBills", f.Waiter.Id, AccountName: " ABC   Company ", OrderIds: f.Orders.Select(o => o.Id).ToList()));
        Assert.Empty(await BarDebtorCredits.LoadAsync(f.Db, f.Unit.Id, default));
        var request = f.State.Requests.Single();
        Assert.IsType<ForbidResult>(await f.Execute(new(Guid.NewGuid(), "Decide", ResourceId: request.Id, Approve: true, Decision: "Credit allowed", Pin: "1234")));
        await f.Execute(new(Guid.NewGuid(), "Decide", ResourceId: request.Id, Approve: true, Decision: "Credit allowed", Pin: "1234"), f.Manager);
        var account = f.State.Accounts.Single(); Assert.Equal("ABC Company", account.Name);
        Assert.Equal(100000, (await BarDebtorCredits.LoadAsync(f.Db, f.Unit.Id, default)).Values.Sum(c => c.Remaining));
        Assert.All(f.Orders, o => Assert.Equal(0, o.PaidAmountTzs)); // Credit is not money.
        await f.Execute(new(Guid.NewGuid(), "PayDebt", Amount: 30000, Method: "M-Pesa", AccountId: account.Id));
        Assert.Equal(70000, (await BarDebtorCredits.LoadAsync(f.Db, f.Unit.Id, default)).Values.Sum(c => c.Remaining));
        await f.Execute(new(Guid.NewGuid(), "PayDebt", Amount: 70000, Method: "Cash", AccountId: account.Id));
        Assert.Equal(0, (await BarDebtorCredits.LoadAsync(f.Db, f.Unit.Id, default)).Values.Sum(c => c.Remaining));
        Assert.Equal(2, await f.Db.BarOrders.CountAsync()); // No duplicate sale on debt collection.
        Assert.Equal(100000, f.Orders.Sum(o => o.PaidAmountTzs));
    }
    [Fact]
    public async Task FinalizationDetectsShortage_AndManagerDecisionDoesNotCreatePayment()
    {
        await using var f = new Fixture(); await f.Initialize();
        await f.Execute(new(Guid.NewGuid(), "AddPayment", f.Waiter.Id, 80000, "Cash"));
        var review = Json(await f.Execute(new(Guid.NewGuid(), "FinishSubmission", f.Waiter.Id)));
        Assert.True(review.GetProperty("requiresReason").GetBoolean()); Assert.Equal(20000, review.GetProperty("difference").GetDecimal());
        await f.Execute(new(Guid.NewGuid(), "FinishSubmission", f.Waiter.Id, Reason: "Missing cash"));
        var req = f.State.Requests.Single();
        await f.Execute(new(Guid.NewGuid(), "Decide", ResourceId: req.Id, Approve: true, Decision: "Investigate; recover balance", Pin: "1234"), f.Manager);
        Assert.Equal("ConfirmedWithDifference", f.State.Submissions.Single().Status);
        Assert.Equal(20000, f.State.Submissions.Single().Difference);
        Assert.Equal(80000, f.Orders.Sum(o => o.PaidAmountTzs));
    }
    [Fact]
    public async Task ExcessIsNotAppliedAsFictitiousSales_AndIsDetectedAutomatically()
    {
        await using var f = new Fixture(); await f.Initialize();
        await f.Execute(new(Guid.NewGuid(), "AddPayment", f.Waiter.Id, 110000, "Cash"));
        Assert.Equal(100000, f.Orders.Sum(o => o.PaidAmountTzs));
        Assert.Equal(10000, f.State.Receipts.Single().Unallocated);
        var result = Json(await f.Execute(new(Guid.NewGuid(), "FinishSubmission", f.Waiter.Id)));
        Assert.Equal(-10000, result.GetProperty("difference").GetDecimal());
    }
    [Fact]
    public async Task PendingSignedBillsAreReserved_AndCannotBeSubmittedTwice()
    {
        await using var f = new Fixture(); await f.Initialize();
        await f.Execute(new(Guid.NewGuid(), "SignBills", f.Waiter.Id, AccountName: "John", OrderIds: [f.Orders[0].Id]));
        Assert.IsType<ConflictObjectResult>(await f.Execute(new(Guid.NewGuid(), "SignBills", f.Waiter.Id, AccountName: "Other", OrderIds: [f.Orders[0].Id])));
        await f.Execute(new(Guid.NewGuid(), "AddPayment", f.Waiter.Id, 40000, "Cash"));
        Assert.Equal(0, f.Orders[0].PaidAmountTzs); Assert.Equal(40000, f.Orders[1].PaidAmountTzs);
        Assert.IsType<ConflictObjectResult>(await f.Execute(new(Guid.NewGuid(), "FinishSubmission", f.Waiter.Id)));
    }
    [Fact]
    public async Task ExpenseCannotBePaidBeforeApproval_OrPaidTwice()
    {
        await using var f = new Fixture(); await f.Initialize();
        await f.Execute(new(Guid.NewGuid(), "Request", Amount: 20000, Type: "Expense", Reason: "Ice / supplier"));
        var id = f.State.Requests.Single().Id;
        Assert.IsType<ConflictObjectResult>(await f.Execute(new(Guid.NewGuid(), "PayExpense", ResourceId: id, Method: "Cash")));
        await f.Execute(new(Guid.NewGuid(), "Decide", ResourceId: id, Approve: true, Decision: "Approved", Pin: "1234"), f.Manager);
        await f.Execute(new(Guid.NewGuid(), "PayExpense", ResourceId: id, Method: "Cash"));
        Assert.IsType<ConflictObjectResult>(await f.Execute(new(Guid.NewGuid(), "PayExpense", ResourceId: id, Method: "Cash")));
        Assert.Single(f.State.Receipts); Assert.Equal("Expense", f.State.Receipts[0].Kind);
        Assert.All(f.Orders, o => Assert.Equal(0, o.PaidAmountTzs));
    }
    [Fact]
    public async Task SelfApproval_AndOtherVenueAccess_AreRejected()
    {
        await using var f = new Fixture(); await f.Initialize();
        await f.Execute(new(Guid.NewGuid(), "Request", Amount: 5000, Type: "Expense", Reason: "Manager request"), f.Manager);
        Assert.IsType<ForbidResult>(await f.Execute(new(Guid.NewGuid(), "Decide", ResourceId: f.State.Requests.Single().Id,
            Approve: true, Decision: "Own request", Pin: "1234"), f.Manager));
        Assert.IsType<ForbidResult>(await f.Controller(f.Waiter).CashierWorkspace(f.Unit.Id, default));
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() => f.Controller().CashierWorkspace(Guid.NewGuid(), default));
    }
    [Fact]
    public async Task AccountOverpaymentIsRejected_AndDebtReversalRestoresAllocation()
    {
        await using var f = new Fixture(); await f.Initialize();
        await f.Execute(new(Guid.NewGuid(), "SignBills", f.Waiter.Id, AccountName: "John", OrderIds: [f.Orders[0].Id]));
        await f.Execute(new(Guid.NewGuid(), "Decide", ResourceId: f.State.Requests.Single().Id, Approve: true, Decision: "Allowed", Pin: "1234"), f.Manager);
        var account = f.State.Accounts.Single();
        Assert.IsType<ConflictObjectResult>(await f.Execute(new(Guid.NewGuid(), "PayDebt", Amount: 60001, Method: "Cash", AccountId: account.Id)));
        await f.Execute(new(Guid.NewGuid(), "PayDebt", Amount: 20000, Method: "Cash", AccountId: account.Id));
        var payment = await f.Db.BarOrderPayments.SingleAsync();
        await f.Execute(new(Guid.NewGuid(), "Request", Type: "PaymentReversal", ResourceId: payment.Id, Reason: "Wrong collection"));
        await f.Execute(new(Guid.NewGuid(), "Decide", ResourceId: f.State.Requests.Last().Id, Approve: true, Decision: "Reverse", Pin: "1234"), f.Manager);
        Assert.Equal(60000, (await BarDebtorCredits.LoadAsync(f.Db, f.Unit.Id, default)).Values.Sum(c => c.Remaining));
        Assert.Equal(0, f.Orders[0].PaidAmountTzs);
    }
    [Fact]
    public async Task ReloadedWorkspaceRetainsAccountsRequestsAndAmounts()
    {
        await using var f = new Fixture(); await f.Initialize();
        await f.Execute(new(Guid.NewGuid(), "CreateAccount", AccountName: "John"));
        await f.Execute(new(Guid.NewGuid(), "AddPayment", f.Waiter.Id, 10000, "Cash"));
        f.Db.ChangeTracker.Clear();
        var response = Json(await f.Controller().CashierWorkspace(f.Unit.Id, default));
        var accounts = response.GetProperty("accounts").EnumerateArray().ToList();
        Assert.Equal(4, accounts.Count); // 3 default bar staff (Manager, Cashier, Waiter) + John
        Assert.Contains(accounts, a => a.GetProperty("name").GetString() == "John" && !a.GetProperty("isStaff").GetBoolean());
        Assert.Contains(accounts, a => a.GetProperty("name").GetString() == f.Manager.FullName && a.GetProperty("isStaff").GetBoolean());
        Assert.Contains(accounts, a => a.GetProperty("name").GetString() == f.Cashier.FullName && a.GetProperty("isStaff").GetBoolean());
        Assert.Contains(accounts, a => a.GetProperty("name").GetString() == f.Waiter.FullName && a.GetProperty("isStaff").GetBoolean());
        Assert.Single(response.GetProperty("receipts").EnumerateArray());
        Assert.Equal(90000, response.GetProperty("waiters")[0].GetProperty("remaining").GetDecimal());
    }

    [Fact]
    public async Task BarStaffFromOwnerToWaiterHaveDefaultSignedBillAccounts_AndCanSignAndPayWithoutManualCreate()
    {
        await using var f = new Fixture(); await f.Initialize();
        EmployeeUser Add(UserRole role, string name, UserScope scope = UserScope.BusinessUnit)
        {
            var u = new EmployeeUser
            {
                EmployeeCode = role.ToString() + Guid.NewGuid().ToString("N")[..4],
                FullName = name,
                Email = Guid.NewGuid().ToString("N")[..8] + "@bar.test",
                Role = role,
                BusinessUnitId = scope == UserScope.Global ? null : f.Unit.Id,
                Scope = scope,
                AccountStatus = AccountStatus.Active
            };
            f.Db.Users.Add(u);
            return u;
        }
        var owner = Add(UserRole.ExecutiveOwner, "Boss Owner", UserScope.Global);
        var md = Add(UserRole.ManagingDirector, "MD Boss", UserScope.Global);
        var sup = Add(UserRole.BarSupervisor, "Bar Sup");
        var store = Add(UserRole.MainStoreManager, "Store Boss");
        var bartender = Add(UserRole.FrontBarBartender, "Main Bartender");
        var chef = Add(UserRole.KitchenChef, "Head Chef");
        await f.Db.SaveChangesAsync();

        var response = Json(await f.Controller().CashierWorkspace(f.Unit.Id, default));
        var accounts = response.GetProperty("accounts").EnumerateArray().ToList();
        Assert.Equal(9, accounts.Count);
        Assert.Equal(owner.FullName, accounts[0].GetProperty("name").GetString());
        Assert.Equal("Owner", accounts[0].GetProperty("roleLabel").GetString());
        Assert.Equal(md.FullName, accounts[1].GetProperty("name").GetString());
        Assert.Equal(f.Waiter.FullName, accounts[^1].GetProperty("name").GetString());
        Assert.All(accounts, a =>
        {
            Assert.True(a.GetProperty("isStaff").GetBoolean());
            Assert.False(string.IsNullOrWhiteSpace(a.GetProperty("roleLabel").GetString()));
        });
        foreach (var expected in new[] { sup, store, bartender, chef })
            Assert.Contains(accounts, a => a.GetProperty("id").GetGuid() == expected.Id);

        // Sign a bill directly to the ExecutiveOwner default account without calling CreateAccount first.
        await f.Execute(new(Guid.NewGuid(), "SignBills", f.Waiter.Id, AccountId: owner.Id, OrderIds: [f.Orders[0].Id]));
        var req = f.State.Requests.Single();
        await f.Execute(new(Guid.NewGuid(), "Decide", ResourceId: req.Id, Approve: true, Decision: "Boss signed", Pin: "1234"), f.Manager);
        Assert.Equal(60000, (await BarDebtorCredits.LoadAsync(f.Db, f.Unit.Id, default)).Values.Sum(c => c.Remaining));

        await f.Execute(new(Guid.NewGuid(), "PayDebt", Amount: 60000, Method: "Cash", AccountId: owner.Id));
        Assert.Equal(0, (await BarDebtorCredits.LoadAsync(f.Db, f.Unit.Id, default)).Values.Sum(c => c.Remaining));
    }

    [CashierPostgresFact]
    [Trait("Category", "PostgreSQL")]
    public async Task PostgreSql_MigrationsAndCashierTransactions_WorkOnAnIsolatedDatabase()
    {
        AppContext.SetSwitch("Npgsql.EnableLegacyTimestampBehavior", true);
        var name = "magique_cashier_test_" + Guid.NewGuid().ToString("N");
        var connection = new NpgsqlConnectionStringBuilder(Environment.GetEnvironmentVariable("MAGIQUE_TEST_POSTGRES")) { Database = "postgres" };
        await using var admin = new NpgsqlConnection(connection.ConnectionString);
        await admin.OpenAsync();
        await using (var create = new NpgsqlCommand($"CREATE DATABASE {name}", admin)) await create.ExecuteNonQueryAsync();
        try
        {
            connection.Database = name;
            var options = new DbContextOptionsBuilder<MagiqueDbContext>().UseNpgsql(connection.ConnectionString).Options;
            await using var f = new Fixture(options);
            await f.Db.Database.MigrateAsync();
            Assert.False(f.Db.Database.HasPendingModelChanges());
            var actualColumns = new HashSet<string>();
            await using (var inspect = new NpgsqlConnection(connection.ConnectionString))
            {
                await inspect.OpenAsync();
                await using var query = new NpgsqlCommand("SELECT table_schema, table_name, column_name FROM information_schema.columns", inspect);
                await using var reader = await query.ExecuteReaderAsync();
                while (await reader.ReadAsync()) actualColumns.Add($"{reader.GetString(0)}.{reader.GetString(1)}.{reader.GetString(2)}");
            }
            var missingColumns = f.Db.Model.GetRelationalModel().Tables.SelectMany(t => t.Columns
                .Where(c => c.Name != "xmin" && !actualColumns.Contains($"{t.Schema ?? "public"}.{t.Name}.{c.Name}"))
                .Select(c => $"{t.Schema}.{t.Name}.{c.Name} ({c.StoreType})")).ToList();
            Assert.True(missingColumns.Count == 0, "Missing migrated columns: " + string.Join(", ", missingColumns));
            await f.Initialize();
            var command = new BarController.CashierCommand(Guid.NewGuid(), "AddPayment", f.Waiter.Id, 30000, "M-Pesa");
            Assert.True(Json(await f.Execute(command)).GetProperty("success").GetBoolean());
            Assert.True(Json(await f.Execute(command)).GetProperty("success").GetBoolean());
            Assert.Equal(30000, await f.Db.BarOrderPayments.SumAsync(p => p.AmountTzs));
            Assert.Equal(70000, Json(await f.Controller().CashierWorkspace(f.Unit.Id, default)).GetProperty("waiters")[0].GetProperty("remaining").GetDecimal());
            var split = new BarSplitBill { BusinessUnitId = f.Unit.Id, BarOrderId = f.Orders[1].Id, Label = "Split", AmountTzs = 40000 };
            f.Db.BarSplitBills.Add(split); await f.Db.SaveChangesAsync();
            // First bill allocation succeeds, second fails: the outer transaction must roll back both.
            await Assert.ThrowsAsync<InvalidOperationException>(() => f.Execute(new(Guid.NewGuid(), "AddPayment", f.Waiter.Id, 35000, "Cash")));
            f.Db.ChangeTracker.Clear();
            Assert.Equal(30000, await f.Db.BarOrderPayments.SumAsync(p => p.AmountTzs));
            f.Db.BarSplitBills.Remove(await f.Db.BarSplitBills.SingleAsync()); await f.Db.SaveChangesAsync();
            await f.Execute(new(Guid.NewGuid(), "SignBills", f.Waiter.Id, AccountName: "ABC", OrderIds: [f.Orders[1].Id]));
            var id = f.State.Requests.Single().Id;
            await f.Execute(new(Guid.NewGuid(), "Decide", ResourceId: id, Approve: true, Decision: "Allowed", Pin: "1234"), f.Manager);
            await f.Execute(new(Guid.NewGuid(), "PayDebt", Amount: 15000, Method: "M-Pesa", AccountId: f.State.Accounts.Single().Id));
            Assert.Equal(25000, (await BarDebtorCredits.LoadAsync(f.Db, f.Unit.Id, default)).Values.Sum(c => c.Remaining));
        }
        finally
        {
            NpgsqlConnection.ClearAllPools();
            // Only the exact generated test database is ever removed.
            await using var drop = new NpgsqlCommand($"DROP DATABASE {name} WITH (FORCE)", admin);
            await drop.ExecuteNonQueryAsync();
        }
    }
}
