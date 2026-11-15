using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class AssetRequest
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string RequestCode { get; set; } = string.Empty; // e.g. AR-2026-041

    // Business Scoping
    public Guid BusinessUnitId { get; set; }
    public string BusinessUnitName { get; set; } = string.Empty;
    public string OfficeLocation { get; set; } = string.Empty;

    public Guid AssetId { get; set; }
    public string AssetName { get; set; } = string.Empty;
    public decimal AssetValueTzs { get; set; }

    public Guid RequesterUserId { get; set; }
    public string RequesterName { get; set; } = string.Empty;
    public string RequesterInitials { get; set; } = string.Empty;
    public string Department { get; set; } = string.Empty;

    public string DateRangeText { get; set; } = string.Empty; // e.g. "20–23 Mar 2026"
    public DateTime StartDate { get; set; }
    public DateTime EndDate { get; set; }
    public string BusinessPurpose { get; set; } = string.Empty;
    public string ValueTier { get; set; } = "High value"; // High value, Medium value, Standard

    public AssetRequestStatus Status { get; set; } = AssetRequestStatus.Pending;
    public Guid? ReviewedByUserId { get; set; }
    public DateTime? ReviewedAt { get; set; }
    public string? ReviewNotes { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public void Approve(Guid reviewerUserId, string? notes = null)
    {
        Status = AssetRequestStatus.Approved;
        ReviewedByUserId = reviewerUserId;
        ReviewedAt = DateTime.UtcNow;
        ReviewNotes = notes;
        UpdatedAt = DateTime.UtcNow;
    }

    public void Reject(Guid reviewerUserId, string reason)
    {
        Status = AssetRequestStatus.Rejected;
        ReviewedByUserId = reviewerUserId;
        ReviewedAt = DateTime.UtcNow;
        ReviewNotes = reason;
        UpdatedAt = DateTime.UtcNow;
    }

    public void MarkCheckedOut()
    {
        Status = AssetRequestStatus.CheckedOut;
        UpdatedAt = DateTime.UtcNow;
    }

    public void MarkReturned()
    {
        Status = AssetRequestStatus.Returned;
        UpdatedAt = DateTime.UtcNow;
    }
}
