using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class AssetItem
{
    public Guid Id { get; set; } = Guid.NewGuid();

    // Multi-Business Scoping: Which company/office owns this asset
    public Guid BusinessUnitId { get; set; }
    public Guid? LocationId { get; set; }
    public Guid? CategoryId { get; set; }
    public string BusinessUnitName { get; set; } = string.Empty;
    public string OfficeLocation { get; set; } = string.Empty; // e.g. "Masaki Studio A", "Dar Warehouse", "Arusha Branch"
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }

    // Universal Asset Class (Media, IT/Office, Hospitality/Machinery, Vehicles/Fleet, Bulk)
    public AssetClass AssetClass { get; set; } = AssetClass.MediaAndProduction;

    // Barcode / Tracking identification
    public string Code { get; set; } = string.Empty; // e.g. AST-CAM-0048 or MQ-0042
    public string ShortTag { get; set; } = string.Empty; // Compact tag: e.g. MQ-0042, MQ-CBL-01 (fits small cables/lenses)
    public AssetTrackingType TrackingType { get; set; } = AssetTrackingType.Serialized;

    public string Name { get; set; } = string.Empty;
    public string SerialNumber { get; set; } = string.Empty; // Optional manufacturer industrial serial #
    public string Category { get; set; } = string.Empty; // Cameras, Audio/Sound, Lighting, Computers, Cables, Staging, etc.
    public AssetStatus Status { get; set; } = AssetStatus.Available;
    public decimal ValueTzs { get; set; }

    // Enterprise Fixed Asset & Depreciation (IAS 16 / SAP EAM Benchmark)
    public DepreciationMethod DepreciationMethod { get; set; } = DepreciationMethod.StraightLine;
    public int UsefulLifeMonths { get; set; } = 36;
    public decimal SalvageValueTzs { get; set; } = 0.0m;
    public decimal AccumulatedDepreciationTzs { get; set; } = 0.0m;
    public decimal CurrentBookValueTzs { get; set; }
    public DateTime LastValuationDate { get; set; } = DateTime.UtcNow;

    // Class-Specific Dynamic Attributes (JSONB storage for Vehicles, IT, Machinery, etc.)
    public string? ClassAttributesJson { get; set; }

    // Bulk Quantity Support (Cables, Stands, Tape, Power Reels)
    public int TotalQuantity { get; set; } = 1;
    public int AvailableQuantity { get; set; } = 1;

    // Master Photo baseline for side-by-side inspection
    public string? MasterPhotoUrl { get; set; }
    public string? MasterPhotoSha256 { get; set; }

    // Physical storage rack / shelf
    public string? StorageLocationNote { get; set; } // e.g. "Shelf B-2", "Flight Case #4"

    // Active Custody & Purpose Tracking
    public Guid? CurrentAssignedUserId { get; set; }
    public string? CurrentAssignedUserName { get; set; }
    public CheckoutPurposeType? CurrentPurpose { get; set; }
    public string? CurrentProjectName { get; set; } // e.g. "Mlimani City Concert", "Vodacom 5G Shoot" (no strict budget codes required)
    public DateTime? CurrentDueReturnAtUtc { get; set; }
    public bool IsLongTermCustody { get; set; } = false;
    public string? ConditionNotes { get; set; }

    // Deferred Workshop Repair Tracking
    public bool DamagePendingAssessment { get; set; } = false;
    public string? PendingRepairNotes { get; set; }
    public string? PendingRepairPhotoUrl { get; set; }
    public decimal? LastRepairCostTzs { get; set; }
    public string? LastRepairInvoiceRef { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public void AssignToUser(EmployeeUser user)
    {
        CurrentAssignedUserId = user.Id;
        CurrentAssignedUserName = user.FullName;
        CurrentPurpose = CheckoutPurposeType.PersonalWorkTool;
        CurrentDueReturnAtUtc = null;
        IsLongTermCustody = true;
        Status = AssetStatus.PersonalCustody;
        if (TrackingType == AssetTrackingType.BulkQuantity && AvailableQuantity > 0)
        {
            AvailableQuantity -= 1;
        }
        else if (TrackingType == AssetTrackingType.Serialized)
        {
            AvailableQuantity = 0;
        }
        UpdatedAt = DateTime.UtcNow;
    }

    public void Dispatch(int quantity, CheckoutPurposeType purpose, string? projectName, Guid custodianUserId, string custodianName, DateTime? dueReturnAtUtc = null)
    {
        if (TrackingType == AssetTrackingType.Serialized)
        {
            if (Status != AssetStatus.Available || AvailableQuantity < 1)
            {
                throw new InvalidOperationException($"Asset '{Name}' ({ShortTag}) is not available for checkout.");
            }
            AvailableQuantity = 0;
            Status = purpose == CheckoutPurposeType.PersonalWorkTool ? AssetStatus.PersonalCustody : AssetStatus.OnLocationGig;
        }
        else
        {
            if (AvailableQuantity < quantity)
            {
                throw new InvalidOperationException($"Insufficient bulk quantity for '{Name}'. Requested {quantity}, available: {AvailableQuantity}.");
            }
            AvailableQuantity -= quantity;
            if (AvailableQuantity == 0)
            {
                Status = AssetStatus.InUse;
            }
        }

        var isLongTerm = purpose == CheckoutPurposeType.PersonalWorkTool || purpose == CheckoutPurposeType.FacilityArea;
        CurrentAssignedUserId = custodianUserId;
        CurrentAssignedUserName = custodianName;
        CurrentPurpose = purpose;
        CurrentProjectName = projectName;
        IsLongTermCustody = isLongTerm;
        CurrentDueReturnAtUtc = isLongTerm ? null : dueReturnAtUtc;
        UpdatedAt = DateTime.UtcNow;
    }

    public void ReturnFromDispatch(int quantityReturned, bool isDamaged, string? damageNotes, string? damagePhotoUrl)
    {
        if (TrackingType == AssetTrackingType.Serialized)
        {
            AvailableQuantity = isDamaged ? 0 : 1;
            if (isDamaged)
            {
                Status = AssetStatus.AtWorkshopRepair;
                DamagePendingAssessment = true;
                PendingRepairNotes = damageNotes;
                PendingRepairPhotoUrl = damagePhotoUrl;
            }
            else
            {
                Status = AssetStatus.Available;
                DamagePendingAssessment = false;
                PendingRepairNotes = null;
            }
            CurrentAssignedUserId = null;
            CurrentAssignedUserName = null;
            CurrentPurpose = null;
            CurrentProjectName = null;
            CurrentDueReturnAtUtc = null;
            IsLongTermCustody = false;
        }
        else
        {
            AvailableQuantity = Math.Min(TotalQuantity, AvailableQuantity + quantityReturned);
            if (isDamaged)
            {
                DamagePendingAssessment = true;
                PendingRepairNotes = damageNotes;
                PendingRepairPhotoUrl = damagePhotoUrl;
            }
            if (AvailableQuantity > 0 && !DamagePendingAssessment)
            {
                Status = AssetStatus.Available;
            }
            if (AvailableQuantity == TotalQuantity)
            {
                CurrentAssignedUserId = null;
                CurrentAssignedUserName = null;
                CurrentPurpose = null;
                CurrentProjectName = null;
                CurrentDueReturnAtUtc = null;
                IsLongTermCustody = false;
            }
        }

        if (!string.IsNullOrWhiteSpace(damageNotes))
        {
            ConditionNotes = damageNotes;
        }

        UpdatedAt = DateTime.UtcNow;
    }

    public void FlagForRepair(string reason, string? photoUrl)
    {
        Status = AssetStatus.AtWorkshopRepair;
        DamagePendingAssessment = true;
        PendingRepairNotes = reason;
        PendingRepairPhotoUrl = photoUrl;
        AvailableQuantity = 0;
        UpdatedAt = DateTime.UtcNow;
    }

    public void CompleteRepair(decimal finalCostTzs, string invoiceRef, string? repairNotes)
    {
        Status = AssetStatus.Available;
        DamagePendingAssessment = false;
        LastRepairCostTzs = finalCostTzs;
        LastRepairInvoiceRef = invoiceRef;
        PendingRepairNotes = null;
        PendingRepairPhotoUrl = null;
        AvailableQuantity = TrackingType == AssetTrackingType.Serialized ? 1 : TotalQuantity;
        if (!string.IsNullOrWhiteSpace(repairNotes))
        {
            ConditionNotes = $"Repaired: {repairNotes} (Inv: {invoiceRef})";
        }
        UpdatedAt = DateTime.UtcNow;
    }

    public void ReturnToStore(bool isDamaged, string? damageDescription)
    {
        ReturnFromDispatch(1, isDamaged, damageDescription, null);
    }

    public void SettleRepair(decimal actualCostTzs, string invoiceRef, string? notes)
    {
        CompleteRepair(actualCostTzs, invoiceRef, notes);
    }

    public (decimal monthlyDepreciation, decimal newBookValue) ApplyDepreciation()
    {
        if (DepreciationMethod == DepreciationMethod.None || UsefulLifeMonths <= 0)
        {
            CurrentBookValueTzs = ValueTzs;
            return (0m, ValueTzs);
        }

        decimal depreciableBase = Math.Max(0m, ValueTzs - SalvageValueTzs);
        decimal monthlyRate = Math.Round(depreciableBase / UsefulLifeMonths, 2);
        decimal remainingDepreciable = Math.Max(0m, depreciableBase - AccumulatedDepreciationTzs);
        decimal monthlyAmount = Math.Min(monthlyRate, remainingDepreciable);

        AccumulatedDepreciationTzs += monthlyAmount;
        CurrentBookValueTzs = Math.Max(SalvageValueTzs, ValueTzs - AccumulatedDepreciationTzs);
        LastValuationDate = DateTime.UtcNow;
        UpdatedAt = DateTime.UtcNow;

        return (monthlyAmount, CurrentBookValueTzs);
    }
}
