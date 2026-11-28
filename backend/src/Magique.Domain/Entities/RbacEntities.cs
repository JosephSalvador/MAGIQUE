using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Database-backed Role catalog (seeded from RolePermissionMatrix and extensible for custom enterprise roles).
/// </summary>
public class RoleDefinition
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public UserRole RoleEnum { get; set; }
    public string Code { get; set; } = string.Empty; // e.g. MANAGING_DIRECTOR
    public string DisplayName { get; set; } = string.Empty;
    public string Description { get; set; } = string.Empty;
    public bool IsSystemRole { get; set; } = true;
    public bool IsGlobalScopeAllowed { get; set; } = false;
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Granular permission catalog stored in iam.permissions.
/// </summary>
public class PermissionDefinition
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Code { get; set; } = string.Empty; // e.g. assets.checkout, invoices.create
    public AppModule Module { get; set; }
    public string DisplayName { get; set; } = string.Empty;
    public string Description { get; set; } = string.Empty;
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Join table mapping iam.roles to iam.permissions.
/// </summary>
public class RolePermissionGrant
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid RoleId { get; set; }
    public Guid PermissionId { get; set; }
    public DateTime GrantedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Multi-company RBAC assignment allowing one user to hold scoped roles across multiple Magique Group subsidiaries.
/// </summary>
public class UserBusinessUnitRole
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }

    /// <summary>Null represents Group-wide Global scope (e.g., Managing Director / Group Auditor).</summary>
    public Guid? BusinessUnitId { get; set; }
    public Guid? DepartmentId { get; set; }

    public UserRole Role { get; set; }
    public Guid? RoleId { get; set; }
    public bool IsPrimary { get; set; } = true;
    public bool IsActive { get; set; } = true;
    public Guid? AssignedByUserId { get; set; }
    public DateTime AssignedAt { get; set; } = DateTime.UtcNow;
}
