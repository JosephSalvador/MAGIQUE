using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Full lifetime repair and damage incident ledger separated from AssetItem so multiple repairs never overwrite history.
/// </summary>
public class AssetMaintenanceIncident
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string IncidentCode { get; set; } = string.Empty; // e.g. MNT-2026-0001
    public Guid BusinessUnitId { get; set; }
    public Guid AssetItemId { get; set; }
    public Guid? CheckoutLogId { get; set; }
    public Guid? VendorId { get; set; }
    public Guid? ReportedByUserId { get; set; }
    public Guid? SettledByUserId { get; set; }

    public MaintenanceIncidentStatus Status { get; set; } = MaintenanceIncidentStatus.Reported;
    public string DamageDescription { get; set; } = string.Empty;
    public string? DamagePhotoUrl { get; set; }
    public string? DamagePhotoSha256 { get; set; }

    public decimal? EstimatedRepairCostTzs { get; set; }
    public decimal? ActualRepairCostTzs { get; set; }
    public bool BillToCustodian { get; set; } = false;
    public string? RepairInvoiceRef { get; set; }
    public string? ResolutionNotes { get; set; }

    public DateTime ReportedAt { get; set; } = DateTime.UtcNow;
    public DateTime? SettledAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public void Settle(decimal actualCostTzs, string invoiceRef, Guid? settledByUserId, string? notes = null)
    {
        ActualRepairCostTzs = actualCostTzs;
        RepairInvoiceRef = invoiceRef;
        SettledByUserId = settledByUserId;
        ResolutionNotes = notes;
        Status = MaintenanceIncidentStatus.Repaired;
        SettledAt = DateTime.UtcNow;
        UpdatedAt = DateTime.UtcNow;
    }
}
