using System.Security.Claims;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Authorization;
using Xunit;

namespace Magique.Application.Tests;

public class PermissionAuthorizationTests
{
    private async Task<bool> EvaluatePolicyAsync(ClaimsPrincipal principal, string permission)
    {
        var handler = new PermissionAuthorizationHandler();
        var requirement = new PermissionRequirement(permission);
        var context = new AuthorizationHandlerContext(new[] { requirement }, principal, null);

        await handler.HandleAsync(context);
        return context.HasSucceeded;
    }

    [Fact]
    public async Task Active_User_With_Required_Permission_Claim_Must_Succeed()
    {
        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new Claim("account_status", AccountStatus.Active.ToString()),
            new Claim(ClaimTypes.Role, UserRole.BarOperationsManager.ToString()),
            new Claim("permission", Permissions.BarDispense)
        };
        var principal = new ClaimsPrincipal(new ClaimsIdentity(claims, "TestAuth"));

        bool hasAccess = await EvaluatePolicyAsync(principal, Permissions.BarDispense);
        Assert.True(hasAccess);
    }

    [Fact]
    public async Task Active_User_Without_Permission_Claim_Must_Fail()
    {
        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new Claim("account_status", AccountStatus.Active.ToString()),
            new Claim(ClaimTypes.Role, UserRole.FrontBarBartender.ToString()),
            new Claim("permission", Permissions.BarDispense)
        };
        var principal = new ClaimsPrincipal(new ClaimsIdentity(claims, "TestAuth"));

        bool hasAccess = await EvaluatePolicyAsync(principal, Permissions.InvoicesCreate);
        Assert.False(hasAccess, "Bartender must not have access to invoice creation");
    }

    [Fact]
    public async Task Zero_Trust_Unactivated_Staff_Must_Fail_Even_If_Possessing_Claim()
    {
        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new Claim("account_status", AccountStatus.PendingActivation.ToString()),
            new Claim(ClaimTypes.Role, UserRole.SystemAdministrator.ToString()),
            new Claim("permission", Permissions.UsersActivate)
        };
        var principal = new ClaimsPrincipal(new ClaimsIdentity(claims, "TestAuth"));

        bool hasAccess = await EvaluatePolicyAsync(principal, Permissions.UsersActivate);
        Assert.False(hasAccess, "Unactivated staff must fail all permission evaluations (Zero-Trust)");
    }

    [Fact]
    public async Task Zero_Trust_Locked_Staff_Must_Fail_Permission_Evaluation()
    {
        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new Claim("account_status", AccountStatus.Locked.ToString()),
            new Claim(ClaimTypes.Role, UserRole.ManagingDirector.ToString())
        };
        var principal = new ClaimsPrincipal(new ClaimsIdentity(claims, "TestAuth"));

        bool hasAccess = await EvaluatePolicyAsync(principal, Permissions.UsersUnlock);
        Assert.False(hasAccess, "Locked staff must fail permission checks");
    }

    [Theory]
    [InlineData(UserRole.ManagingDirector)]
    [InlineData(UserRole.ExecutiveOwner)]
    public void OwnerRoles_AreReadOnlyInTheRolePermissionMatrix(UserRole role)
    {
        Assert.True(RolePermissionMatrix.HasPermission(role, AccountStatus.Active, Permissions.BarRead));
        Assert.True(RolePermissionMatrix.HasPermission(role, AccountStatus.Active, Permissions.BarAudit));
        Assert.True(RolePermissionMatrix.HasPermission(role, AccountStatus.Active, Permissions.AuditRead));
        Assert.False(RolePermissionMatrix.HasPermission(role, AccountStatus.Active, Permissions.BarOrderCreate));
        Assert.False(RolePermissionMatrix.HasPermission(role, AccountStatus.Active, Permissions.BarGrnManage));
        Assert.False(RolePermissionMatrix.HasPermission(role, AccountStatus.Active, Permissions.BarShiftOperate));
        Assert.False(RolePermissionMatrix.HasPermission(role, AccountStatus.Active, Permissions.UsersActivate));
        Assert.False(RolePermissionMatrix.HasPermission(role, AccountStatus.Active, Permissions.InvoicesCreate));
    }

    [Fact]
    public async Task FrontBarBartender_CannotUseStaleOperationalPermissionClaims()
    {
        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new Claim("account_status", AccountStatus.Active.ToString()),
            new Claim(ClaimTypes.Role, UserRole.FrontBarBartender.ToString()),
            new Claim("permission", Permissions.BarDispense),
            new Claim("permission", Permissions.BarShiftOperate),
            new Claim("permission", Permissions.BarRead),
            new Claim("permission", Permissions.UsersRead),
        };
        var principal = new ClaimsPrincipal(new ClaimsIdentity(claims, "TestAuth"));

        Assert.False(await EvaluatePolicyAsync(principal, Permissions.BarDispense));
        Assert.False(await EvaluatePolicyAsync(principal, Permissions.BarShiftOperate));
        Assert.False(await EvaluatePolicyAsync(principal, Permissions.BarRead));
        Assert.True(await EvaluatePolicyAsync(principal, Permissions.UsersRead));
    }

    [Fact]
    public async Task ExecutiveOwner_CannotUseStaleWriteClaims()
    {
        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new Claim("account_status", AccountStatus.Active.ToString()),
            new Claim(ClaimTypes.Role, UserRole.ExecutiveOwner.ToString()),
            new Claim("permission", Permissions.BarOrderCreate),
            new Claim("permission", Permissions.BarRead),
        };
        var principal = new ClaimsPrincipal(new ClaimsIdentity(claims, "TestAuth"));

        Assert.False(await EvaluatePolicyAsync(principal, Permissions.BarOrderCreate));
        Assert.True(await EvaluatePolicyAsync(principal, Permissions.BarRead));
    }

    [Fact]
    public void OperationalRolesKeepTheirRequiredBarPermissions()
    {
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.BarOperationsManager, AccountStatus.Active, Permissions.BarGrnManage));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.BarSupervisor, AccountStatus.Active, Permissions.BarGrnManage));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.BarSupervisor, AccountStatus.Active, Permissions.UsersActivate));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.BarSupervisor, AccountStatus.Active, Permissions.UsersUnlock));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.BarSupervisor, AccountStatus.Active, Permissions.UsersDeactivate));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.MainStoreManager, AccountStatus.Active, Permissions.BarGrnManage));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.WaiterFloorStaff, AccountStatus.Active, Permissions.BarOrderCreate));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.BarCashier, AccountStatus.Active, Permissions.BarRestockRequest));
        Assert.False(RolePermissionMatrix.HasPermission(UserRole.BarCashier, AccountStatus.Active, Permissions.BarOrderCreate));
        Assert.False(RolePermissionMatrix.HasPermission(UserRole.FrontBarBartender, AccountStatus.Active, Permissions.BarOrderCreate));
        Assert.False(RolePermissionMatrix.HasPermission(UserRole.FrontBarBartender, AccountStatus.Active, Permissions.BarDispense));
        Assert.False(RolePermissionMatrix.HasPermission(UserRole.FrontBarBartender, AccountStatus.Active, Permissions.BarRead));
        Assert.False(RolePermissionMatrix.HasPermission(UserRole.FrontBarBartender, AccountStatus.Active, Permissions.BarShiftOperate));
        Assert.False(RolePermissionMatrix.HasPermission(UserRole.FrontBarBartender, AccountStatus.Active, Permissions.BarRestockRequest));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.BarOperationsManager, AccountStatus.Active, Permissions.BarRestockRequest));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.DirectorOfOperations, AccountStatus.Active, Permissions.UsersDeactivate));
        Assert.True(RolePermissionMatrix.HasPermission(UserRole.BarSupervisor, AccountStatus.Active, Permissions.UsersDeactivate));
    }

    [Fact]
    public async Task Active_Managing_Director_Is_ReadOnlyOutsideSystemAdministration()
    {
        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new Claim("account_status", AccountStatus.Active.ToString()),
            new Claim(ClaimTypes.Role, UserRole.ManagingDirector.ToString()),
            new Claim("permission", Permissions.UsersRead),
            new Claim("permission", Permissions.BarRead),
            new Claim("permission", Permissions.AuditRead)
        };
        var principal = new ClaimsPrincipal(new ClaimsIdentity(claims, "TestAuth"));

        Assert.False(await EvaluatePolicyAsync(principal, Permissions.UsersActivate));
        Assert.True(await EvaluatePolicyAsync(principal, Permissions.AuditRead));
        Assert.True(await EvaluatePolicyAsync(principal, Permissions.BarRead));
    }
}
