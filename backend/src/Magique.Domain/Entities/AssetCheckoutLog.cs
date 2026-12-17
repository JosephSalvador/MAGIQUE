using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class AssetCheckoutLog
{
    public Guid Id { get; set; } = Guid.NewGuid();

    // Multi-Business Scoping
    public Guid BusinessUnitId { get; set; }
    public string BusinessUnitName { get; set; } = string.Empty;
    public string OfficeLocation { get; set; } = string.Empty;

    public Guid AssetId { get; set; }
    public string AssetCode { get; set; } = string.Empty;
    public string ShortTag { get; set; } = string.Empty;
    public string AssetName { get; set; } = string.Empty;
    public Guid? RequestId { get; set; }

    // Dispatch Details (Quantities & Purpose)
    public int QuantityCheckedOut { get; set; } = 1;
    public int? QuantityReturned { get; set; }
    public CheckoutPurposeType PurposeType { get; set; } = CheckoutPurposeType.GigOrProject;
    public string? ProjectOrGigName { get; set; } // Freeform concert/event/gig name (e.g. "Mlimani City Concert")

    // Custody Handshake
    public Guid BorrowerUserId { get; set; }
    public string BorrowerName { get; set; } = string.Empty;
    public Guid StoreKeeperUserId { get; set; }
    public string StoreKeeperName { get; set; } = string.Empty;
    public DateTime CheckedOutAt { get; set; } = DateTime.UtcNow;
    public DateTime? ExpectedReturnAtUtc { get; set; }
    public bool IsLongTermCustody { get; set; } = false;
    public string? DurationLabel { get; set; }
    public bool PinVerified { get; set; } = true;
    public string? BaselinePhotoUrlAtCheckout { get; set; }

    // Return & Check-in Record
    public DateTime? ReturnedAt { get; set; }
    public Guid? ReturnStoreKeeperUserId { get; set; }
    public string? ReturnStoreKeeperName { get; set; }

    // Exception-Based Logging & Deferred Damage Settlement
    public bool IsDamagedReturn { get; set; } = false;
    public string? DamagePhotoUrl { get; set; }
    public string? DamagePhotoSha256 { get; set; }
    public string? DamageDescription { get; set; }
    public decimal? EstimatedRepairCostTzs { get; set; }
    public bool ClaimBilledToBorrower { get; set; } = false;
    public string? ConditionAtReturn { get; set; }

    // Actual workshop repair invoice info recorded later
    public decimal? ActualRepairCostTzs { get; set; }
    public string? RepairInvoiceRef { get; set; }
    public DateTime? RepairSettledAt { get; set; }

    public void MarkReturnedClean(Guid storeKeeperUserId, string storeKeeperName, int? quantityReturned = null)
    {
        ReturnedAt = DateTime.UtcNow;
        ReturnStoreKeeperUserId = storeKeeperUserId;
        ReturnStoreKeeperName = storeKeeperName;
        QuantityReturned = quantityReturned ?? QuantityCheckedOut;
        IsDamagedReturn = false;
        ConditionAtReturn = "Good / Normal Wear";
    }

    public void MarkReturnedWithDamage(
        Guid storeKeeperUserId,
        string storeKeeperName,
        string? damagePhotoUrl,
        string? damagePhotoSha256,
        string damageDescription,
        decimal? estimatedRepairCostTzs,
        bool claimBilledToBorrower = false,
        int? quantityReturned = null)
    {
        ReturnedAt = DateTime.UtcNow;
        ReturnStoreKeeperUserId = storeKeeperUserId;
        ReturnStoreKeeperName = storeKeeperName;
        QuantityReturned = quantityReturned ?? QuantityCheckedOut;
        IsDamagedReturn = true;
        DamagePhotoUrl = damagePhotoUrl;
        DamagePhotoSha256 = damagePhotoSha256;
        DamageDescription = damageDescription;
        EstimatedRepairCostTzs = estimatedRepairCostTzs;
        ClaimBilledToBorrower = claimBilledToBorrower;
        ConditionAtReturn = $"Damaged: {damageDescription}";
    }

    public void SettleRepairInvoice(decimal actualCostTzs, string invoiceRef)
    {
        ActualRepairCostTzs = actualCostTzs;
        RepairInvoiceRef = invoiceRef;
        RepairSettledAt = DateTime.UtcNow;
    }
}
