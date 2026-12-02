using System.Security.Claims;
using Magique.Domain.Constants;
using Magique.Domain.Enums;
using Microsoft.AspNetCore.Authorization;

namespace Magique.Infrastructure.Security.Authorization;

/// <summary>
/// Evaluates whether the active authenticated user holds the required granular permission claim.
/// Implements Zero-Trust: If account_status is not Active, permission evaluation immediately fails.
/// </summary>
public class PermissionAuthorizationHandler : AuthorizationHandler<PermissionRequirement>
{
    protected override Task HandleRequirementAsync(
        AuthorizationHandlerContext context,
        PermissionRequirement requirement)
    {
        if (context.User.Identity?.IsAuthenticated != true)
        {
            return Task.CompletedTask;
        }

        // Zero-Trust verification: Account must be Active
        var accountStatusClaim = context.User.FindFirstValue("account_status");
        if (accountStatusClaim != AccountStatus.Active.ToString())
        {
            return Task.CompletedTask;
        }

        // Strict tenant boundary: External ClientPortal identities can never hold internal staff permissions
        var userTypeClaim = context.User.FindFirstValue("user_type");
        if (userTypeClaim == UserType.ClientPortal.ToString())
        {
            if (requirement.Permission == Permissions.ClientPortalRead &&
                context.User.HasClaim(c => c.Type == "permission" && c.Value == Permissions.ClientPortalRead))
            {
                context.Succeed(requirement);
            }
            return Task.CompletedTask;
        }

        // Managing Directors and System Administrators hold full administrative governance when Active
        var roleClaim = context.User.FindFirstValue(ClaimTypes.Role);
        if (roleClaim == UserRole.ManagingDirector.ToString() ||
            roleClaim == UserRole.SystemAdministrator.ToString())
        {
            context.Succeed(requirement);
            return Task.CompletedTask;
        }

        // Granular PBAC claim check
        var hasPermission = context.User.HasClaim(c => c.Type == "permission" && c.Value == requirement.Permission);
        if (hasPermission)
        {
            context.Succeed(requirement);
        }

        return Task.CompletedTask;
    }
}
