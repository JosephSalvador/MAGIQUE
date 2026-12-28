using System.Security.Claims;
using System.Text.Json;
using Magique.Api.Controllers;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Sync;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security;
using Magique.Infrastructure.Sync;
using MediatR;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Configuration;

namespace Magique.Application.Tests;

public class Phase3DesksTests
{
    private static MagiqueDbContext CreateDb(string name)
    {
        var syncOpts = new SyncOptions { Enabled = true, NodeId = "desktop-f0o5js3", NodeRole = SyncNodeRoles.OfficeNode };
        var opts = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(name)
            .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning))
            .AddInterceptors(new SyncOutboxSaveChangesInterceptor(syncOpts))
            .Options;
        return new MagiqueDbContext(opts);
    }

    private sealed class StubPinVerifier(MagiqueDbContext db, IPinHasher hasher) : IStepUpPinVerifier
    {
        public async Task<EmployeeUser> VerifyAndAuditAsync(
            Guid actorUserId, string? plainPin, string action, string category, string resource,
            string resourceId, string? reason = null, Dictionary<string, object>? metadata = null,
            CancellationToken cancellationToken = default)
        {
            var user = await db.Users.SingleAsync(u => u.Id == actorUserId, cancellationToken);
            if (!hasher.VerifyPin(plainPin ?? "", user.PinSalt, user.PinHash))
                throw new UnauthorizedAccessException("Invalid PIN");
            return user;
        }
    }

    private sealed class NoOpMediator : IMediator
    {
        public IAsyncEnumerable<TResponse> CreateStream<TResponse>(IStreamRequest<TResponse> request, CancellationToken cancellationToken = default) => throw new NotImplementedException();
        public IAsyncEnumerable<object?> CreateStream(object request, CancellationToken cancellationToken = default) => throw new NotImplementedException();
        public Task Publish(object notification, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public Task Publish<TNotification>(TNotification notification, CancellationToken cancellationToken = default) where TNotification : INotification => Task.CompletedTask;
        public Task<TResponse> Send<TResponse>(IRequest<TResponse> request, CancellationToken cancellationToken = default) => throw new NotImplementedException();
        public Task Send<TRequest>(TRequest request, CancellationToken cancellationToken = default) where TRequest : IRequest => Task.CompletedTask;
        public Task<object?> Send(object request, CancellationToken cancellationToken = default) => throw new NotImplementedException();
    }

    private static BarController CreateController(MagiqueDbContext db, EmployeeUser actor, IMediator? mediator = null)
    {
        var pins = new StubPinVerifier(db, new Argon2PinHasher());
        var med = mediator ?? new NoOpMediator();
        var ctrl = new BarController(med, db, pins);
        var claims = new List<Claim>
        {
            new(ClaimTypes.NameIdentifier, actor.Id.ToString()),
            new(ClaimTypes.Role, actor.Role.ToString())
        };
        ctrl.ControllerContext = new ControllerContext
        {
            HttpContext = new DefaultHttpContext { User = new ClaimsPrincipal(new ClaimsIdentity(claims, "test")) }
        };
        return ctrl;
    }

    private static void SetPin(EmployeeUser user, string pin)
    {
        var (hash, salt) = new Argon2PinHasher().HashPin(pin);
        user.PinHash = hash;
        user.PinSalt = salt;
    }

    [Fact]
    public async Task SignBill_AllowsGlobalOwner_AndControlsDirectoryIncludesBossFirst()
    {
        await using var db = CreateDb(nameof(SignBill_AllowsGlobalOwner_AndControlsDirectoryIncludesBossFirst));
        var bu = new BusinessUnit { Code = "MQ-MAGICA", Name = "Magical Lounge", Category = "HospitalityBar", IsActive = true };
        var otherBu = new BusinessUnit { Code = "MQ-HOLD", Name = "Magique Group Holding", Category = "Holding", IsActive = true };
        db.BusinessUnits.AddRange(bu, otherBu);

        var mgr = new EmployeeUser
        {
            EmployeeCode = "EMP-1001", FullName = "Grace Manager", Role = UserRole.BarOperationsManager,
            BusinessUnitId = bu.Id, AccountStatus = AccountStatus.Active, Scope = UserScope.BusinessUnit
        };
        SetPin(mgr, "1234");
        var owner = new EmployeeUser
        {
            EmployeeCode = "OWNER-001", FullName = "Group Owner", Role = UserRole.ExecutiveOwner,
            BusinessUnitId = otherBu.Id, AccountStatus = AccountStatus.Active, Scope = UserScope.Global
        };
        SetPin(owner, "9999");
        var waiter = new EmployeeUser
        {
            EmployeeCode = "EMP-1010", FullName = "Anna Waiter", Role = UserRole.WaiterFloorStaff,
            BusinessUnitId = bu.Id, AccountStatus = AccountStatus.Active, Scope = UserScope.BusinessUnit
        };
        db.Users.AddRange(mgr, owner, waiter);

        var order = new BarOrder
        {
            BusinessUnitId = bu.Id, OrderNumber = "ORD-100", TableOrTabLabel = "VIP-1",
            WaiterUserId = waiter.Id, WaiterName = waiter.FullName,
            TotalAmountTzs = 50000m, PaidAmountTzs = 0m, DiscountTzs = 0m,
            Status = BarOrderStatus.Open, PaymentStatus = BarPaymentStatus.Unpaid
        };
        db.BarOrders.Add(order);
        await db.SaveChangesAsync();

        var ctrl = CreateController(db, mgr);
        var controlsResult = Assert.IsType<OkObjectResult>(await ctrl.Controls(bu.Id));
        var json = JsonSerializer.Serialize(controlsResult.Value);
        using var doc = JsonDocument.Parse(json);
        var staffArr = doc.RootElement.GetProperty("staff").EnumerateArray().ToList();
        Assert.Equal("OWNER-001", staffArr.First().GetProperty("EmployeeCode").GetString());
        Assert.Contains(staffArr, s => s.GetProperty("EmployeeCode").GetString() == "EMP-1010");

        var signRes = await ctrl.SignBill(bu.Id, new BarController.SignedBillRequest(order.Id, owner.Id, "VIP Owner Tab", "1234"), CancellationToken.None);
        Assert.IsType<OkObjectResult>(signRes);

        var saved = await db.SystemSettings.SingleAsync(s => s.BusinessUnitId == bu.Id && s.Key == "signed-bill-" + order.Id);
        var entry = JsonSerializer.Deserialize<BarController.SignedBillEntry>(saved.Value);
        Assert.NotNull(entry);
        Assert.Equal(owner.Id, entry!.StaffId);
        Assert.False(entry.Released);
    }

    [Fact]
    public async Task Prepaids_DepositRefundAndRejectOverdraft()
    {
        await using var db = CreateDb(nameof(Prepaids_DepositRefundAndRejectOverdraft));
        var bu = new BusinessUnit { Code = "MQ-MAGICA", Name = "Magical Lounge", Category = "HospitalityBar", IsActive = true };
        var cashier = new EmployeeUser
        {
            EmployeeCode = "EMP-1005", FullName = "Grace Cashier", Role = UserRole.BarCashier,
            BusinessUnitId = bu.Id, AccountStatus = AccountStatus.Active
        };
        SetPin(cashier, "1234");
        db.BusinessUnits.Add(bu);
        db.Users.Add(cashier);
        await db.SaveChangesAsync();

        var ctrl = CreateController(db, cashier);
        var createRes = Assert.IsType<OkObjectResult>(
            await ctrl.CreatePrepaidCustomer(bu.Id, new BarController.CreatePrepaidCustomerRequest("James Mwakalinga", "0754000111", 100000m, "M-Pesa", "VIP Table Deposit", "1234"), CancellationToken.None));
        using var cDoc = JsonDocument.Parse(JsonSerializer.Serialize(createRes.Value));
        var accountId = cDoc.RootElement.GetProperty("account").GetProperty("Id").GetGuid();
        Assert.Equal(100000m, cDoc.RootElement.GetProperty("account").GetProperty("BalanceTzs").GetDecimal());

        var depRes = Assert.IsType<OkObjectResult>(
            await ctrl.PostPrepaidTransaction(bu.Id, new BarController.PrepaidTransactionRequest(accountId, "Deposit", 50000m, "Cash", "Top up", null, "1234"), CancellationToken.None));
        using var dDoc = JsonDocument.Parse(JsonSerializer.Serialize(depRes.Value));
        Assert.Equal(150000m, dDoc.RootElement.GetProperty("account").GetProperty("BalanceTzs").GetDecimal());

        var badRefund = await ctrl.PostPrepaidTransaction(bu.Id, new BarController.PrepaidTransactionRequest(accountId, "Refund", 200000m, "Cash", "Too much", null, "1234"), CancellationToken.None);
        Assert.IsType<ConflictObjectResult>(badRefund);

        var okRefund = Assert.IsType<OkObjectResult>(
            await ctrl.PostPrepaidTransaction(bu.Id, new BarController.PrepaidTransactionRequest(accountId, "Refund", 40000m, "Cash", "Balance return", null, "1234"), CancellationToken.None));
        using var rDoc = JsonDocument.Parse(JsonSerializer.Serialize(okRefund.Value));
        Assert.Equal(110000m, rDoc.RootElement.GetProperty("account").GetProperty("BalanceTzs").GetDecimal());
    }

    [Fact]
    public async Task SalesSwap_AtomicallyExchangesOrderItemAndStationStock()
    {
        await using var db = CreateDb(nameof(SalesSwap_AtomicallyExchangesOrderItemAndStationStock));
        var bu = new BusinessUnit { Code = "MQ-MAGICA", Name = "Magical Lounge", Category = "HospitalityBar", IsActive = true };
        var station = new BarStation { BusinessUnitId = bu.Id, Code = "MAIN-BAR", Name = "Main Bar", StationType = BarStationType.LocalBeerAndSoda, TracksStock = true, IsActive = true };
        var manager = new EmployeeUser
        {
            EmployeeCode = "EMP-1001", FullName = "Bar Manager", Role = UserRole.BarOperationsManager,
            BusinessUnitId = bu.Id, AccountStatus = AccountStatus.Active
        };
        SetPin(manager, "4321");
        var pWrong = new BarProduct { BusinessUnitId = bu.Id, Code = "P1", Name = "Kilimanjaro Lager", Category = "BEERS", DefaultStationId = station.Id, PriceTzs = 3000m, CostPriceTzs = 1800m, FrontBarUnits = 10 };
        var pRight = new BarProduct { BusinessUnitId = bu.Id, Code = "P2", Name = "Safari Lager", Category = "BEERS", DefaultStationId = station.Id, PriceTzs = 3000m, CostPriceTzs = 1800m, FrontBarUnits = 20 };
        var bWrong = new StationStockBalance { BusinessUnitId = bu.Id, BarStationId = station.Id, BarProductId = pWrong.Id, SealedUnits = 10 };
        var bRight = new StationStockBalance { BusinessUnitId = bu.Id, BarStationId = station.Id, BarProductId = pRight.Id, SealedUnits = 20 };
        var order = new BarOrder
        {
            BusinessUnitId = bu.Id, OrderNumber = "ORD-200", TableOrTabLabel = "T-02",
            TotalAmountTzs = 9000m, Status = BarOrderStatus.Open, PaymentStatus = BarPaymentStatus.Unpaid,
            Items = [new BarOrderItem { BarStationId = station.Id, BarProductId = pWrong.Id, ItemName = pWrong.Name, Quantity = 3, UnitPriceTzs = 3000m, LineTotalTzs = 9000m }]
        };
        db.BusinessUnits.Add(bu);
        db.BarStations.Add(station);
        db.Users.Add(manager);
        db.BarProducts.AddRange(pWrong, pRight);
        db.StationStockBalances.AddRange(bWrong, bRight);
        db.BarOrders.Add(order);
        await db.SaveChangesAsync();

        var ctrl = CreateController(db, manager);
        var swapRes = Assert.IsType<OkObjectResult>(await ctrl.ExecuteSalesSwap(
            new BarController.SalesSwapRequest(bu.Id, station.Id, [order.Items[0].Id], pWrong.Id, pRight.Id, "Waiter punched Kilimanjaro instead of Safari", "4321"), CancellationToken.None));

        var updatedItem = await db.BarOrderItems.SingleAsync(i => i.Id == order.Items[0].Id);
        Assert.Equal(pRight.Id, updatedItem.BarProductId);
        Assert.Equal("Safari Lager", updatedItem.ItemName);
        Assert.Equal(13, (await db.StationStockBalances.SingleAsync(b => b.Id == bWrong.Id)).SealedUnits);
        Assert.Equal(17, (await db.StationStockBalances.SingleAsync(b => b.Id == bRight.Id)).SealedUnits);
        Assert.Equal(13, (await db.BarProducts.SingleAsync(p => p.Id == pWrong.Id)).FrontBarUnits);
        Assert.Equal(17, (await db.BarProducts.SingleAsync(p => p.Id == pRight.Id)).FrontBarUnits);
        Assert.Equal(2, await db.BarStockMovements.CountAsync());
        Assert.True(await db.SecurityAuditLogs.AnyAsync(l => l.Action == "SALES_SWAP"));
    }

    [Fact]
    public async Task DiscountAndReportsCenter_ComputeProfitAndDiscountCorrectly()
    {
        await using var db = CreateDb(nameof(DiscountAndReportsCenter_ComputeProfitAndDiscountCorrectly));
        var bu = new BusinessUnit { Code = "MQ-MAGICA", Name = "Magical Lounge", Category = "HospitalityBar", IsActive = true };
        var station = new BarStation { BusinessUnitId = bu.Id, Code = "MAIN-BAR", Name = "Main Bar", StationType = BarStationType.LocalBeerAndSoda, TracksStock = true, IsActive = true };
        var mgr = new EmployeeUser
        {
            EmployeeCode = "EMP-1001", FullName = "Grace Manager", Role = UserRole.BarOperationsManager,
            BusinessUnitId = bu.Id, AccountStatus = AccountStatus.Active
        };
        SetPin(mgr, "1234");
        var prod = new BarProduct { BusinessUnitId = bu.Id, Code = "CL", Name = "Castle Lite", Category = "BEERS", DefaultStationId = station.Id, PriceTzs = 2500m, CostPriceTzs = 1500m, MainStoreUnits = 100, FrontBarUnits = 50 };
        var order = new BarOrder
        {
            BusinessUnitId = bu.Id, OrderNumber = "ORD-300", TableOrTabLabel = "T-05",
            WaiterName = "Anna", TotalAmountTzs = 10000m, PaidAmountTzs = 0m,
            Status = BarOrderStatus.Open, PaymentStatus = BarPaymentStatus.Unpaid,
            Items = [new BarOrderItem { BarStationId = station.Id, BarProductId = prod.Id, ItemName = prod.Name, Quantity = 4, UnitPriceTzs = 2500m, LineTotalTzs = 10000m }]
        };
        db.BusinessUnits.Add(bu);
        db.BarStations.Add(station);
        db.Users.Add(mgr);
        db.BarProducts.Add(prod);
        db.BarOrders.Add(order);
        await db.SaveChangesAsync();

        var ctrl = CreateController(db, mgr);
        var discRes = Assert.IsType<OkObjectResult>(await ctrl.ApplyOrderDiscount(order.Id, new BarController.OrderDiscountRequest(null, 10m, null, "VIP 10%", "1234"), CancellationToken.None));
        using var discDoc = JsonDocument.Parse(JsonSerializer.Serialize(discRes.Value));
        Assert.Equal(1000m, discDoc.RootElement.GetProperty("discountTzs").GetDecimal());
        Assert.Equal(9000m, discDoc.RootElement.GetProperty("balanceDueTzs").GetDecimal());

        var repRes = Assert.IsType<OkObjectResult>(await ctrl.ReportsCenter(bu.Id, DateTime.UtcNow.AddHours(-2), DateTime.UtcNow.AddHours(1), null, CancellationToken.None));
        using var repDoc = JsonDocument.Parse(JsonSerializer.Serialize(repRes.Value));
        var kpis = repDoc.RootElement.GetProperty("salesAndProfit").GetProperty("kpis");
        Assert.Equal(10000m, kpis.GetProperty("turnoverTzs").GetDecimal());
        Assert.Equal(6000m, kpis.GetProperty("cogsTzs").GetDecimal());
        Assert.Equal(4000m, kpis.GetProperty("grossProfitTzs").GetDecimal());
        Assert.Equal(40m, kpis.GetProperty("marginPercent").GetDecimal());
    }

    private sealed class CapturingMediator : IMediator
    {
        public object? LastRequest { get; private set; }
        public IAsyncEnumerable<TResponse> CreateStream<TResponse>(IStreamRequest<TResponse> request, CancellationToken cancellationToken = default) => throw new NotImplementedException();
        public IAsyncEnumerable<object?> CreateStream(object request, CancellationToken cancellationToken = default) => throw new NotImplementedException();
        public Task Publish(object notification, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public Task Publish<TNotification>(TNotification notification, CancellationToken cancellationToken = default) where TNotification : INotification => Task.CompletedTask;
        public Task<TResponse> Send<TResponse>(IRequest<TResponse> request, CancellationToken cancellationToken = default)
        {
            LastRequest = request;
            return Task.FromResult(default(TResponse)!);
        }
        public Task Send<TRequest>(TRequest request, CancellationToken cancellationToken = default) where TRequest : IRequest
        {
            LastRequest = request;
            return Task.CompletedTask;
        }
        public Task<object?> Send(object request, CancellationToken cancellationToken = default)
        {
            LastRequest = request;
            return Task.FromResult<object?>(null);
        }
    }

    [Fact]
    public async Task Cashier_CanVoidAnotherWaitersItem_CannotVoidOwn_AndCanApproveCredit()
    {
        await using var db = CreateDb(nameof(Cashier_CanVoidAnotherWaitersItem_CannotVoidOwn_AndCanApproveCredit));
        var bu = new BusinessUnit { Code = "MQ-MAGICA", Name = "Magical Lounge", Category = "HospitalityBar", IsActive = true };
        var waiter = new EmployeeUser { EmployeeCode = "EMP-1010", FullName = "Anna Waiter", Role = UserRole.WaiterFloorStaff, BusinessUnitId = bu.Id, AccountStatus = AccountStatus.Active };
        var manager = new EmployeeUser { EmployeeCode = "EMP-1001", FullName = "Grace Manager", Role = UserRole.BarOperationsManager, BusinessUnitId = bu.Id, AccountStatus = AccountStatus.Active };
        SetPin(manager, "1234");
        var guest = new BarGuestProfile { BusinessUnitId = bu.Id, FullName = "VIP Guest", PhoneNumber = "0754111222" };
        var waiterOrder = new BarOrder
        {
            BusinessUnitId = bu.Id, OrderNumber = "ORD-401", WaiterUserId = waiter.Id, BarGuestProfileId = guest.Id,
            Status = BarOrderStatus.Open, PaymentStatus = BarPaymentStatus.Unpaid,
            Items = [new BarOrderItem { ItemName = "Safari", Quantity = 1, UnitPriceTzs = 3000m, LineTotalTzs = 3000m }],
            Tickets = [new BarStationTicket { BusinessUnitId = bu.Id, TicketNumber = "T1", Status = BarTicketStatus.AwaitingPayment, RequiresCreditApproval = true, RequiredPaymentTzs = 3000m }]
        };
        var ownOrder = new BarOrder
        {
            BusinessUnitId = bu.Id, OrderNumber = "ORD-402", WaiterUserId = manager.Id,
            Status = BarOrderStatus.Open, PaymentStatus = BarPaymentStatus.Unpaid,
            Items = [new BarOrderItem { ItemName = "Safari", Quantity = 1, UnitPriceTzs = 3000m, LineTotalTzs = 3000m }]
        };
        db.BusinessUnits.Add(bu);
        db.Users.AddRange(waiter, manager);
        db.BarGuestProfiles.Add(guest);
        db.BarOrders.AddRange(waiterOrder, ownOrder);
        await db.SaveChangesAsync();

        var med = new CapturingMediator();
        var ctrl = CreateController(db, manager, med);

        // Manager CAN void another waiter's item
        Assert.IsType<OkObjectResult>(await ctrl.VoidOrderItem(waiterOrder.Id, waiterOrder.Items[0].Id, new VoidBarOrderItemRequest("Wrong drink", "1234")));
        // Manager CANNOT void their own order item
        Assert.IsType<ForbidResult>(await ctrl.VoidOrderItem(ownOrder.Id, ownOrder.Items[0].Id, new VoidBarOrderItemRequest("Self void", "1234")));
        // Manager CAN approve credit on identified guest ticket
        Assert.IsType<OkObjectResult>(await ctrl.ApproveCredit(waiterOrder.Id, new ApproveBarCreditRequest("1234", 10000m, "Trusted VIP"), CancellationToken.None));
        Assert.Equal(BarTicketStatus.Queued, (await db.BarStationTickets.SingleAsync(t => t.Id == waiterOrder.Tickets[0].Id)).Status);
    }

    [Fact]
    public async Task Storekeeper_CanReportBreakage_WithoutBarDispense()
    {
        await using var db = CreateDb(nameof(Storekeeper_CanReportBreakage_WithoutBarDispense));
        var bu = new BusinessUnit { Code = "MQ-MAGICA", Name = "Magical Lounge", Category = "HospitalityBar", IsActive = true };
        var station = new BarStation { BusinessUnitId = bu.Id, Code = "MAIN-BAR", Name = "Main Bar", StationType = BarStationType.LocalBeerAndSoda, TracksStock = true, IsActive = true };
        var storekeeper = new EmployeeUser { EmployeeCode = "EMP-1002", FullName = "Juma Store", Role = UserRole.MainStoreManager, BusinessUnitId = bu.Id, AccountStatus = AccountStatus.Active };
        var waiter = new EmployeeUser { EmployeeCode = "EMP-1010", FullName = "Anna Waiter", Role = UserRole.WaiterFloorStaff, BusinessUnitId = bu.Id, AccountStatus = AccountStatus.Active };
        var prod = new BarProduct { BusinessUnitId = bu.Id, Code = "SL", Name = "Safari Lager", DefaultStationId = station.Id, PriceTzs = 3000m };
        db.BusinessUnits.Add(bu);
        db.BarStations.Add(station);
        db.Users.AddRange(storekeeper, waiter);
        db.BarProducts.Add(prod);
        await db.SaveChangesAsync();

        var med = new CapturingMediator();
        var storeCtrl = CreateController(db, storekeeper, med);
        var ok = await storeCtrl.ReportBreakage(new ReportBarBreakageRequest(station.Id, prod.Id, 2, "Dropped crate"));
        Assert.IsType<ObjectResult>(ok);
        Assert.Equal(StatusCodes.Status201Created, ((ObjectResult)ok).StatusCode);

        // Storekeeper holds BarGrnManage & BarAudit without BarDispense or BarShiftOperate
        Assert.Contains(Magique.Domain.Constants.Permissions.BarGrnManage, RolePermissionMatrix.GetPermissions(UserRole.MainStoreManager));
        Assert.Contains(Magique.Domain.Constants.Permissions.BarAudit, RolePermissionMatrix.GetPermissions(UserRole.MainStoreManager));
        Assert.DoesNotContain(Magique.Domain.Constants.Permissions.BarDispense, RolePermissionMatrix.GetPermissions(UserRole.MainStoreManager));
        Assert.DoesNotContain(Magique.Domain.Constants.Permissions.BarShiftOperate, RolePermissionMatrix.GetPermissions(UserRole.MainStoreManager));
        // Waiter cannot hold BarGrnManage/BarAudit
        Assert.DoesNotContain(Magique.Domain.Constants.Permissions.BarGrnManage, RolePermissionMatrix.GetPermissions(UserRole.WaiterFloorStaff));
    }

    [Fact]
    public void JwtTokenGenerator_IncludesSecondaryRolePermissions_ForSwitchRole()
    {
        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["JwtSettings:Secret"] = "TestOnlyMagiqueJwtSecretKey_MustBeAtLeast32CharsLong!",
                ["JwtSettings:Issuer"] = "MagiqueBusinessOS",
                ["JwtSettings:Audience"] = "MagiqueClients",
                ["JwtSettings:ExpiryMinutes"] = "15"
            })
            .Build();
        var user = new EmployeeUser
        {
            EmployeeCode = "EMP-2001",
            FullName = "Multi Role Staff",
            Email = "multi@magique.local",
            Role = UserRole.WaiterFloorStaff,
            AccountStatus = AccountStatus.Active,
            UserType = UserType.Employee
        };
        user.SetSecondaryRoles([UserRole.MainStoreManager]);

        var token = new JwtTokenGenerator(config).GenerateToken(
            user,
            RolePermissionMatrix.GetAuthorizedModules(user.Role, user.AccountStatus),
            UserRole.MainStoreManager);

        var jwt = new System.IdentityModel.Tokens.Jwt.JwtSecurityTokenHandler().ReadJwtToken(token);
        var perms = jwt.Claims.Where(c => c.Type == "permission").Select(c => c.Value).ToHashSet();
        Assert.Contains(Magique.Domain.Constants.Permissions.BarGrnManage, perms);
        Assert.Contains(Magique.Domain.Constants.Permissions.BarAudit, perms);
        Assert.Contains(Magique.Domain.Constants.Permissions.BarOrderCreate, perms);
    }

    private sealed class StubHostEnv(string contentRoot) : Microsoft.Extensions.Hosting.IHostEnvironment
    {
        public string EnvironmentName { get; set; } = "Production";
        public string ApplicationName { get; set; } = "Magique.Api";
        public string ContentRootPath { get; set; } = contentRoot;
        public Microsoft.Extensions.FileProviders.IFileProvider ContentRootFileProvider { get; set; } =
            new Microsoft.Extensions.FileProviders.PhysicalFileProvider(contentRoot);
    }

    [Fact]
    public void OfficePosLatest_ReturnsUnavailable_WhenNotStaged()
    {
        var tmp = Path.Combine(Path.GetTempPath(), "magique-dl-test-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(tmp);
        try
        {
            var ctrl = new DownloadsController(null!, new StubHostEnv(tmp), new ConfigurationBuilder().Build())
            {
                ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() }
            };
            var res = Assert.IsType<OkObjectResult>(ctrl.GetOfficePosLatest());
            using var doc = JsonDocument.Parse(JsonSerializer.Serialize(res.Value));
            Assert.False(doc.RootElement.GetProperty("available").GetBoolean());
            Assert.IsType<NotFoundObjectResult>(ctrl.DownloadOfficePosInstaller());
        }
        finally
        {
            Directory.Delete(tmp, recursive: true);
        }
    }

    [Fact]
    public void OfficePosLatest_AndInstaller_ServeValidatedManifestAndRejectPathTraversal()
    {
        var tmp = Path.Combine(Path.GetTempPath(), "magique-dl-test-" + Guid.NewGuid().ToString("N"));
        var dir = Path.Combine(tmp, "wwwroot", "uploads", "office-pos");
        Directory.CreateDirectory(dir);
        try
        {
            var exePath = Path.Combine(dir, "Magique-POS-Office-Setup-2.4.0.exe");
            var payload = System.Text.Encoding.UTF8.GetBytes("MZ-fake-setup-bytes");
            File.WriteAllBytes(exePath, payload);
            var hash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(payload)).ToLowerInvariant();
            File.WriteAllText(Path.Combine(dir, "latest.json"), JsonSerializer.Serialize(new
            {
                version = "2.4.0",
                fileName = "Magique-POS-Office-Setup-2.4.0.exe",
                sha256 = hash,
                releaseNotes = "LAN auto-update"
            }));

            var ctrl = new DownloadsController(null!, new StubHostEnv(tmp), new ConfigurationBuilder().Build())
            {
                ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() }
            };
            var latest = Assert.IsType<OkObjectResult>(ctrl.GetOfficePosLatest());
            using var doc = JsonDocument.Parse(JsonSerializer.Serialize(latest.Value));
            Assert.True(doc.RootElement.GetProperty("available").GetBoolean());
            Assert.Equal("2.4.0", doc.RootElement.GetProperty("version").GetString());
            Assert.Equal(hash, doc.RootElement.GetProperty("sha256").GetString());
            Assert.Equal(payload.Length, doc.RootElement.GetProperty("sizeBytes").GetInt64());

            var fileRes = Assert.IsType<PhysicalFileResult>(ctrl.DownloadOfficePosInstaller());
            Assert.Equal("Magique-POS-Office-Setup-2.4.0.exe", fileRes.FileDownloadName);
            Assert.True(fileRes.EnableRangeProcessing);

            // Reject path traversal
            File.WriteAllText(Path.Combine(dir, "latest.json"), JsonSerializer.Serialize(new
            {
                version = "9.9.9",
                fileName = "../evil.exe",
                sha256 = hash
            }));
            var blocked = Assert.IsType<OkObjectResult>(ctrl.GetOfficePosLatest());
            using var bDoc = JsonDocument.Parse(JsonSerializer.Serialize(blocked.Value));
            Assert.False(bDoc.RootElement.GetProperty("available").GetBoolean());
        }
        finally
        {
            Directory.Delete(tmp, recursive: true);
        }
    }
}
