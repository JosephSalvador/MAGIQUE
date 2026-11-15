using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class AssetItem
{
    public Guid Id { get; set; } = Guid.NewGuid();

    // Multi-Business Scoping: Which company/office owns this asset
    public Guid BusinessUnitId { get; set; }
    public string BusinessUnitName { get; set; } = string.Empty;
    public string OfficeLocation { get; set; } = string.Empty; // e.g. "Masaki Studio A", "Dar Warehouse", "Arusha Branch"

    public string Code { get; set; } = string.Empty; // e.g. AST-CAM-0048
    public string Name { get; set; } = string.Empty;
    public string SerialNumber { get; set; } = string.Empty;
    public string Category { get; set; } = string.Empty; // Cameras, Computers, Instruments, Vehicles, etc.
    public AssetStatus Status { get; set; } = AssetStatus.Available;
    public decimal ValueTzs { get; set; }

    // Master Photo baseline for side-by-side inspection
    public string? MasterPhotoUrl { get; set; }
    public string? MasterPhotoSha256 { get; set; }

    // Active Custody Tracking
    public Guid? CurrentAssignedUserId { get; set; }
    public string? CurrentAssignedUserName { get; set; }
    public string? ConditionNotes { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public void AssignToUser(EmployeeUser user)
    {
        CurrentAssignedUserId = user.Id;
        CurrentAssignedUserName = user.FullName;
        Status = AssetStatus.InUse;
        UpdatedAt = DateTime.UtcNow;
    }

    public void ReturnToStore(bool isDamaged, string? notes)
    {
        CurrentAssignedUserId = null;
        CurrentAssignedUserName = null;
        Status = isDamaged ? AssetStatus.Damaged : AssetStatus.Available;
        if (!string.IsNullOrWhiteSpace(notes))
        {
            ConditionNotes = notes;
        }
        UpdatedAt = DateTime.UtcNow;
    }

    public void TransferToOffice(Guid newBusinessUnitId, string newBusinessUnitName, string newOfficeLocation)
    {
        BusinessUnitId = newBusinessUnitId;
        BusinessUnitName = newBusinessUnitName;
        OfficeLocation = newOfficeLocation;
        UpdatedAt = DateTime.UtcNow;
    }
}
