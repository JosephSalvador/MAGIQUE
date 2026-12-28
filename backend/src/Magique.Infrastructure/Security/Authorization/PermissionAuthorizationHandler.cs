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

        if (context.User.IsInRole(UserRole.SystemAdministrator.ToString()))
        {
            context.Succeed(requirement);
            return Task.CompletedTask;
        }

        var hasPermission = context.User.HasClaim(c => c.Type == "permission" && c.Value == requirement.Permission);
        if (context.User.IsInRole(UserRole.FrontBarBartender.ToString()))
        {
            if (hasPermission && requirement.Permission is (Permissions.UsersRead or Permissions.BusinessUnitsRead))
                context.Succeed(requirement);
            return Task.CompletedTask;
        }
        var isOwnerWatcher = context.User.IsInRole(UserRole.ManagingDirector.ToString()) ||
            context.User.IsInRole(UserRole.ExecutiveOwner.ToString());
        if (isOwnerWatcher)
        {
            var readOnlyPermissions = new HashSet<string>(StringComparer.Ordinal)
            {
                Permissions.UsersRead,
                Permissions.BusinessUnitsRead,
                Permissions.AssetsRead,
                Permissions.AssetsReadAll,
                Permissions.BarRead,
                Permissions.BarAudit,
                Permissions.InvoicesRead,
                Permissions.FinanceJournalRead,
                Permissions.FinanceArAgingRead,
                Permissions.FinanceReportsRead,
                Permissions.FinanceApRead,
                Permissions.FinanceTaxRead,
                Permissions.FinancePayrollRead,
                Permissions.AuditRead,
                Permissions.SettingsRead
            };
            if (hasPermission && readOnlyPermissions.Contains(requirement.Permission))
                context.Succeed(requirement);
            return Task.CompletedTask;
        }

        // Granular PBAC claim check
        if (hasPermission)
            context.Succeed(requirement);

        return Task.CompletedTask;
    }
}
