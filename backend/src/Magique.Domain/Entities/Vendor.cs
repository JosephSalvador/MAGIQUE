using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Shared enterprise supplier & repair workshop registry across Magique Group subsidiaries.
/// </summary>
public class Vendor
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string VendorCode { get; set; } = string.Empty; // e.g. VND-1001
    public string Name { get; set; } = string.Empty;
    public VendorCategory Category { get; set; } = VendorCategory.GeneralServices;
    public string? TinNumber { get; set; }
    public string? VrnNumber { get; set; }
    public string? ContactPerson { get; set; }
    public string? Email { get; set; }
    public string? Phone { get; set; }
    public string? Address { get; set; }

    /// <summary>Null = Group-wide approved vendor; set = scoped to a specific subsidiary.</summary>
    public Guid? BusinessUnitId { get; set; }

    public bool IsActive { get; set; } = true;
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
