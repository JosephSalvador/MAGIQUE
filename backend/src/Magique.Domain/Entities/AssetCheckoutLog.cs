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
    public string AssetName { get; set; } = string.Empty;
    public Guid? RequestId { get; set; }

    // Checkout Handshake
    public Guid BorrowerUserId { get; set; }
    public string BorrowerName { get; set; } = string.Empty;
    public Guid StoreKeeperUserId { get; set; }
    public string StoreKeeperName { get; set; } = string.Empty;
    public DateTime CheckedOutAt { get; set; } = DateTime.UtcNow;
    public bool PinVerified { get; set; } = true;
    public string? BaselinePhotoUrlAtCheckout { get; set; }

    // Check-in Record
    public DateTime? ReturnedAt { get; set; }
    public Guid? ReturnStoreKeeperUserId { get; set; }
    public string? ReturnStoreKeeperName { get; set; }

    // Exception-Based Logging (Damage / Swap)
    public bool IsDamagedReturn { get; set; } = false;
    public string? DamagePhotoUrl { get; set; }
    public string? DamagePhotoSha256 { get; set; }
    public string? DamageDescription { get; set; }
    public decimal? EstimatedRepairCostTzs { get; set; }
    public bool ClaimBilledToBorrower { get; set; } = false;

    public void MarkReturnedClean(Guid storeKeeperUserId, string storeKeeperName)
    {
        ReturnedAt = DateTime.UtcNow;
        ReturnStoreKeeperUserId = storeKeeperUserId;
        ReturnStoreKeeperName = storeKeeperName;
        IsDamagedReturn = false;
    }

    public void MarkReturnedWithDamage(
        Guid storeKeeperUserId,
        string storeKeeperName,
        string damagePhotoUrl,
        string damagePhotoSha256,
        string damageDescription,
        decimal estimatedRepairCostTzs)
    {
        ReturnedAt = DateTime.UtcNow;
        ReturnStoreKeeperUserId = storeKeeperUserId;
        ReturnStoreKeeperName = storeKeeperName;
        IsDamagedReturn = true;
        DamagePhotoUrl = damagePhotoUrl;
        DamagePhotoSha256 = damagePhotoSha256;
        DamageDescription = damageDescription;
        EstimatedRepairCostTzs = estimatedRepairCostTzs;
        ClaimBilledToBorrower = true;
    }
}
