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
using Microsoft.AspNetCore.Mvc.Abstractions;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.Mvc.Infrastructure;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace Magique.Application.Tests;

public sealed class OwnerWorkflowTests
{
    private sealed class DummyPins : IStepUpPinVerifier
    {
        public Task<EmployeeUser> VerifyAndAuditAsync(Guid actorUserId, string? plainPin, string action, string category,
            string resource, string resourceId, string? reason = null, Dictionary<string, object>? metadata = null,
            CancellationToken cancellationToken = default) => throw new NotSupportedException();
    }

    private sealed class DummyMediator : IMediator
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
        public BusinessUnit Branch1 { get; } = new() { Code = "MQ-DAR", Name = "Magical Lounge Dar", OfficeLocation = "Dar es Salaam", IsActive = true };
        public BusinessUnit Branch2 { get; } = new() { Code = "MQ-DOD", Name = "Magique Garden Dodoma", OfficeLocation = "Dodoma", IsActive = true };
        public EmployeeUser Owner { get; private set; } = null!;
        public EmployeeUser Manager { get; private set; } = null!;
        public EmployeeUser Waiter { get; private set; } = null!;

        public Fixture() => Db = new(new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning)).Options);

        public async Task Initialize()
        {
            Db.BusinessUnits.AddRange(Branch1, Branch2);
            EmployeeUser User(UserRole role, string code, Guid? unitId, UserScope scope = UserScope.BusinessUnit) => new()
            {
                EmployeeCode = code,
                FullName = code,
                Email = code.ToLowerInvariant() + "@owner.test",
                Role = role,
                BusinessUnitId = unitId,
                Scope = scope,
                AccountStatus = AccountStatus.Active
            };
            Owner = User(UserRole.ExecutiveOwner, "Owner", null, UserScope.Global);
            Manager = User(UserRole.BarOperationsManager, "Daniel", Branch1.Id);
            Waiter = User(UserRole.WaiterFloorStaff, "Neema", Branch1.Id);
            Db.Users.AddRange(Owner, Manager, Waiter);

            var p1 = new BarProduct { BusinessUnitId = Branch1.Id, Code = "P01", Name = "Safari Lager", Category = "Beer", CostPriceTzs = 2500, PriceTzs = 3500, MainStoreUnits = 5, MinReorderPoint = 24, IsActive = true };
            var p2 = new BarProduct { BusinessUnitId = Branch2.Id, Code = "P02", Name = "Chips Kuku", Category = "Food", CostPriceTzs = 0, PriceTzs = 10000, MainStoreUnits = 50, MinReorderPoint = 10, IsActive = true };
            Db.BarProducts.AddRange(p1, p2);

            var o1 = new BarOrder { BusinessUnitId = Branch1.Id, WaiterUserId = Waiter.Id, WaiterName = Waiter.FullName, OrderNumber = "B1", TotalAmountTzs = 35000, Status = BarOrderStatus.Open, PaymentStatus = BarPaymentStatus.Unpaid, PaymentMode = BarPaymentMode.OpenTab };
            o1.Items.Add(new BarOrderItem { BarOrderId = o1.Id, BarProductId = p1.Id, ItemName = p1.Name, Quantity = 10, UnitPriceTzs = 3500, LineTotalTzs = 35000 });
            var o2 = new BarOrder { BusinessUnitId = Branch2.Id, WaiterUserId = Waiter.Id, WaiterName = Waiter.FullName, OrderNumber = "B2", TotalAmountTzs = 20000, Status = BarOrderStatus.Open, PaymentStatus = BarPaymentStatus.Unpaid, PaymentMode = BarPaymentMode.OpenTab };
            o2.Items.Add(new BarOrderItem { BarOrderId = o2.Id, BarProductId = p2.Id, ItemName = p2.Name, Quantity = 2, UnitPriceTzs = 10000, LineTotalTzs = 20000 });
            Db.BarOrders.AddRange(o1, o2);
            await Db.SaveChangesAsync();
        }

        public BarController Controller(EmployeeUser? actor = null)
        {
            actor ??= Owner;
            return new BarController(new DummyMediator(), Db, new DummyPins())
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

        public ValueTask DisposeAsync() => Db.DisposeAsync();
    }

    private static JsonElement Json(IActionResult result) => JsonSerializer.SerializeToElement(
        Assert.IsType<OkObjectResult>(result).Value,
        new JsonSerializerOptions(JsonSerializerDefaults.Web));

    [Fact]
    public async Task OwnerWorkspace_AggregatesMultipleBranches_5Charts_ProfitReadiness_AndAlerts()
    {
        await using var f = new Fixture();
        await f.Initialize();

        var ws = Json(await f.Controller().OwnerWorkspace(f.Branch1.Id, new BarController.OwnerWorkspaceQuery(), default));
        Assert.Equal(2, ws.GetProperty("branches").GetArrayLength());
        Assert.Equal(55000m, ws.GetProperty("overview").GetProperty("totalSales").GetDecimal());
        Assert.Equal(2, ws.GetProperty("overview").GetProperty("branchComparison").GetArrayLength());
        Assert.Equal(24, ws.GetProperty("overview").GetProperty("hourlySales").GetArrayLength());
        Assert.True(ws.GetProperty("overview").GetProperty("categoryMix").GetArrayLength() >= 2);
        // 1 item has cost (p1) and 1 item misses cost (p2) -> 50% honest readiness!
        var gp = ws.GetProperty("performance").GetProperty("grossProfit");
        Assert.Equal(50.0m, gp.GetProperty("readinessPct").GetDecimal());
        Assert.Equal(1, gp.GetProperty("itemsWithCostCount").GetInt32());
        Assert.Equal(1, gp.GetProperty("itemsMissingCostCount").GetInt32());
        Assert.Equal(6, ws.GetProperty("governance").GetProperty("rolesMatrix").GetArrayLength());
    }

    [Fact]
    public async Task OwnerWorkspace_ForbidsNonExecutiveRoles_AndRejectsDailyOperationalApprovals()
    {
        await using var f = new Fixture();
        await f.Initialize();

        Assert.IsType<ForbidResult>(await f.Controller(f.Manager).OwnerWorkspace(f.Branch1.Id, null, default));
        Assert.IsType<ForbidResult>(await f.Controller(f.Waiter).OwnerExecute(f.Branch1.Id, new BarController.OwnerCommand(Guid.NewGuid(), "SavePolicies"), default));
        Assert.IsType<BadRequestObjectResult>(await f.Controller(f.Owner).OwnerExecute(f.Branch1.Id, new BarController.OwnerCommand(Guid.NewGuid(), "ApproveDailyOrder"), default));
    }

    [Fact]
    public async Task OwnerGovernance_CreateAndEditBranch_CreateEditAndDisableUserWithReason_LogsOwnerAudit()
    {
        await using var f = new Fixture();
        await f.Initialize();

        var bId = Guid.NewGuid();
        Assert.True(Json(await f.Controller().OwnerExecute(f.Branch1.Id, new BarController.OwnerCommand(
            bId, "CreateBranch", Code: "MQ-ARUSHA", Name: "Magique Arusha", OfficeLocation: "Arusha"), default)).GetProperty("success").GetBoolean());
        await f.Controller().OwnerExecute(f.Branch1.Id, new BarController.OwnerCommand(
            Guid.NewGuid(), "UpdateBranch", BranchId: bId, Name: "Magique Arusha Lounge", IsActive: true), default);
        Assert.Equal("Magique Arusha Lounge", (await f.Db.BusinessUnits.FindAsync(bId))!.Name);

        var uId = Guid.NewGuid();
        await f.Controller().OwnerExecute(f.Branch1.Id, new BarController.OwnerCommand(
            uId, "CreateUser", EmployeeCode: "EMP-99", FullName: "Asha M", Email: "asha99@owner.test", Role: "BarCashier", BranchId: bId), default);
        Assert.True((await f.Db.Users.FindAsync(uId))!.PinResetDue);

        // Disable without reason -> 400 BadRequest
        Assert.IsType<BadRequestObjectResult>(await f.Controller().OwnerExecute(f.Branch1.Id, new BarController.OwnerCommand(
            Guid.NewGuid(), "DisableUser", UserId: uId, Reason: ""), default));
        // Disable with reason -> succeeds and logs Owner audit
        await f.Controller().OwnerExecute(f.Branch1.Id, new BarController.OwnerCommand(
            Guid.NewGuid(), "DisableUser", UserId: uId, Reason: "Contract ended"), default);
        Assert.Equal(AccountStatus.Deactivated, (await f.Db.Users.FindAsync(uId))!.AccountStatus);

        var govState = JsonSerializer.Deserialize<OwnerGovernanceState>(
            f.Db.SystemSettings.Single(s => s.Key == "owner.governance.v1").Value)!;
        Assert.Equal(4, govState.Audit.Count);
    }

    [Fact]
    public async Task OwnerGovernance_SavePoliciesAndDelegation_PersistsAndAudits()
    {
        await using var f = new Fixture();
        await f.Initialize();

        await f.Controller().OwnerExecute(f.Branch1.Id, new BarController.OwnerCommand(
            Guid.NewGuid(), "SavePolicies",
            Policies: new OwnerBusinessPolicies { LowStockAlertUnits = 20, ShortageAlertTzs = 5000, HighExpenseAlertTzs = 80000, BranchStaleMinutes = 30 }), default);
        await f.Controller().OwnerExecute(f.Branch1.Id, new BarController.OwnerCommand(
            Guid.NewGuid(), "SaveDelegation",
            Delegation: new OwnerDelegationSettings { AdminCanManageBranches = true, AdminCanManageUsers = true, Notes = "Interim admin" }), default);

        var govState = JsonSerializer.Deserialize<OwnerGovernanceState>(
            f.Db.SystemSettings.Single(s => s.Key == "owner.governance.v1").Value)!;
        Assert.Equal(20, govState.Policies.LowStockAlertUnits);
        Assert.Equal(5000m, govState.Policies.ShortageAlertTzs);
        Assert.True(govState.Delegation.AdminCanManageBranches);
        Assert.Equal("Interim admin", govState.Delegation.Notes);
    }

    [Fact]
    public async Task OwnerWorkspace_GlobalOwnerAcceptsGuidEmptyAnchor()
    {
        await using var f = new Fixture();
        await f.Initialize();

        var ws = Json(await f.Controller(f.Owner).OwnerWorkspace(Guid.Empty, new BarController.OwnerWorkspaceQuery(), default));
        Assert.Equal(2, ws.GetProperty("branches").GetArrayLength());
        Assert.Equal(55000m, ws.GetProperty("overview").GetProperty("totalSales").GetDecimal());
    }

    [Fact]
    public async Task OwnerGovernance_CreateUser_HashesPasswordAndPin_AndKeepsRawSecretsOutOfAudit()
    {
        await using var f = new Fixture();
        await f.Initialize();

        var uId = Guid.NewGuid();
        var created = Json(await f.Controller(f.Owner).OwnerExecute(Guid.Empty, new BarController.OwnerCommand(
            uId, "CreateUser", EmployeeCode: "EMP-101", FullName: "Khadija Said", Email: "khadija@owner.test",
            Role: "BarCashier", BranchId: f.Branch1.Id), default));

        var initialPassword = created.GetProperty("initialPassword").GetString();
        var initialPin = created.GetProperty("initialPin").GetString();
        Assert.False(string.IsNullOrWhiteSpace(initialPassword));
        Assert.True(initialPin is { Length: 4 } && initialPin.All(char.IsDigit));

        var dbUser = (await f.Db.Users.FindAsync(uId))!;
        Assert.False(string.IsNullOrWhiteSpace(dbUser.PasswordHash));
        Assert.False(string.IsNullOrWhiteSpace(dbUser.PasswordSalt));
        Assert.False(string.IsNullOrWhiteSpace(dbUser.PinHash));
        Assert.False(string.IsNullOrWhiteSpace(dbUser.PinSalt));
        Assert.True(dbUser.MustChangePassword);
        Assert.True(dbUser.PinResetDue);

        var govState = JsonSerializer.Deserialize<OwnerGovernanceState>(
            f.Db.SystemSettings.Single(s => s.Key == "owner.governance.v1").Value)!;
        var entry = Assert.Single(govState.Audit);
        Assert.DoesNotContain(initialPassword!, entry.AfterSummary);
        Assert.DoesNotContain(initialPin!, entry.AfterSummary);
        Assert.DoesNotContain(initialPassword!, entry.Reason);
        Assert.DoesNotContain(initialPin!, entry.Reason);
    }

    [Fact]
    public async Task BarController_ActionFilter_AllowsOwnerOnOwnerRoutes_ForbidsCashierCommand()
    {
        await using var f = new Fixture();
        await f.Initialize();

        async Task<ActionExecutingContext> RunFilter(string path)
        {
            var ctrl = f.Controller(f.Owner);
            ctrl.ControllerContext.HttpContext.Request.Method = HttpMethods.Post;
            ctrl.ControllerContext.HttpContext.Request.Path = path;
            var actionCtx = new ActionContext(
                ctrl.ControllerContext.HttpContext,
                new RouteData(),
                new ActionDescriptor());
            var executing = new ActionExecutingContext(actionCtx, [], new Dictionary<string, object?>(), ctrl);
            await ctrl.OnActionExecutionAsync(executing, () => Task.FromResult(
                new ActionExecutedContext(actionCtx, [], ctrl)));
            return executing;
        }

        var wsCtx = await RunFilter($"/api/v1/bar/controls/{f.Branch1.Id}/owner/workspace");
        Assert.Null(wsCtx.Result);

        var cmdCtx = await RunFilter($"/api/v1/bar/controls/{f.Branch1.Id}/owner/command");
        Assert.Null(cmdCtx.Result);

        var cashierCtx = await RunFilter($"/api/v1/bar/controls/{f.Branch1.Id}/cashier/command");
        Assert.IsType<ForbidResult>(cashierCtx.Result);
    }

    [Fact]
    public void AllApiControllers_BuildMvcActionDescriptors_WithoutBindingErrors()
    {
        var services = new ServiceCollection();
        services.AddLogging();
        services.AddControllers().AddApplicationPart(typeof(BarController).Assembly);
        using var provider = services.BuildServiceProvider();

        var descriptorProvider = provider.GetRequiredService<IActionDescriptorCollectionProvider>();
        var items = descriptorProvider.ActionDescriptors.Items;

        Assert.NotEmpty(items);
        Assert.DoesNotContain(items, d =>
            d.DisplayName != null &&
            d.DisplayName.Contains("OnActionExecutionAsync", StringComparison.Ordinal));
    }
}
