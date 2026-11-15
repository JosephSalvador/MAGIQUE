namespace Magique.Domain.Enums;

public enum AssetTrackingType
{
    /// <summary>
    /// Single serialized unit with individual tag and optional manufacturer serial number (e.g. Sony FX6, Yamaha CL5, MacBook Pro M3).
    /// </summary>
    Serialized = 0,

    /// <summary>
    /// Bulk quantity tracking for batches of identical non-serialized gear (e.g. 50x XLR Cables, 20x Mic Stands, Power Reels).
    /// Tracked by TotalQuantity and AvailableQuantity.
    /// </summary>
    BulkQuantity = 1
}
