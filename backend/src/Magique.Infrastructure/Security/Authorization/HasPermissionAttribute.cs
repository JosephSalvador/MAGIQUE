using Microsoft.AspNetCore.Authorization;

namespace Magique.Infrastructure.Security.Authorization;

/// <summary>
/// Fine-grained Permission-Based Access Control (PBAC) attribute.
/// Enforces that the authenticated user possesses the specific granular permission claim.
/// Example: [HasPermission(Permissions.UsersActivate)]
/// </summary>
[AttributeUsage(AttributeTargets.Method | AttributeTargets.Class, Inherited = false, AllowMultiple = true)]
public class HasPermissionAttribute : AuthorizeAttribute
{
    public const string PolicyPrefix = "Permission:";

    public HasPermissionAttribute(string permission)
        : base(policy: $"{PolicyPrefix}{permission}")
    {
        Permission = permission;
    }

    public string Permission { get; }
}
