using System.Security.Claims;
using Magique.Domain.Constants;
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
            new Claim(ClaimTypes.Role, UserRole.FrontBarBartender.ToString()),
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

    [Fact]
    public async Task Active_Managing_Director_Holds_Administrative_Governance()
    {
        var claims = new[]
        {
            new Claim(ClaimTypes.NameIdentifier, Guid.NewGuid().ToString()),
            new Claim("account_status", AccountStatus.Active.ToString()),
            new Claim(ClaimTypes.Role, UserRole.ManagingDirector.ToString())
        };
        var principal = new ClaimsPrincipal(new ClaimsIdentity(claims, "TestAuth"));

        bool canActivate = await EvaluatePolicyAsync(principal, Permissions.UsersActivate);
        bool canAudit = await EvaluatePolicyAsync(principal, Permissions.AuditRead);

        Assert.True(canActivate);
        Assert.True(canAudit);
    }
}
