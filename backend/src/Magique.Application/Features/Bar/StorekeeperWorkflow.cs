namespace Magique.Application.Features.Bar;

/// <summary>Durable storekeeper workflow documents stored in the synced settings ledger.</summary>
public sealed class StorekeeperWorkflow
{
    public HashSet<Guid> AppliedCommands { get; set; } = [];
    public Dictionary<Guid, Guid> SupplierAliases { get; set; } = [];
    public List<StoreSupplier> Suppliers { get; set; } = [];
    public List<StoreCategory> Categories { get; set; } = [];
    public List<StoreDeletionRequest> DeletionRequests { get; set; } = [];
    public List<StoreDraft> Drafts { get; set; } = [];
    public List<StoreReceiving> Receivings { get; set; } = [];
    public List<StoreTransfer> Transfers { get; set; } = [];
    public List<StoreStockCount> StockCounts { get; set; } = [];
    public List<StoreDamage> Damages { get; set; } = [];
    public List<StoreApproval> Approvals { get; set; } = [];
    public List<StorePriceChange> PriceChanges { get; set; } = [];
    public List<StoreExpiryBatch> ExpiryBatches { get; set; } = [];
    public List<StoreAudit> Audit { get; set; } = [];
}

public sealed record StoreSupplier(Guid Id, string Name, bool IsActive = true, DateTime? CreatedAt = null);

public sealed class StoreCategory
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Name { get; set; } = "";
    public Guid? DefaultStationId { get; set; }
    public string? DefaultStationName { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public sealed class StoreDeletionRequest
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ClientRequestId { get; set; }
    public string Number { get; set; } = "";
    public string TargetType { get; set; } = "Product"; // Product | Category
    public Guid? TargetProductId { get; set; }
    public string TargetName { get; set; } = "";
    public string? TargetCategoryName { get; set; }
    public string? ReassignToCategoryName { get; set; }
    public int AffectedProductCount { get; set; }
    public string Reason { get; set; } = "";
    public string Status { get; set; } = "Pending"; // Pending | Approved | Rejected
    public Guid RequestedBy { get; set; }
    public string RequestedByName { get; set; } = "";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public Guid? DecidedBy { get; set; }
    public string? DecidedByName { get; set; }
    public DateTime? DecidedAt { get; set; }
    public string? Decision { get; set; }
}

public sealed class StoreLine
{
    public Guid ProductId { get; set; }
    public string ProductCode { get; set; } = "";
    public string ProductName { get; set; } = "";
    public string BaseUnit { get; set; } = "Bottle";
    public string EntryUnitLabel { get; set; } = "Bottle";
    public int PackFactor { get; set; } = 1;
    public int Quantity { get; set; } = 1;
    public int BaseUnits { get; set; } = 1;
    public decimal UnitBuyCostTzs { get; set; }
    public decimal TotalCostTzs { get; set; }
    public decimal CostPerBaseUnitTzs { get; set; }
    public string? ExpiryDate { get; set; }
}

public sealed class StoreDraft
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Kind { get; set; } = "Receiving"; // Receiving | Transfer
    public string Code { get; set; } = "";
    public Guid? SupplierId { get; set; }
    public string? SupplierName { get; set; }
    public string FromLocationId { get; set; } = StorekeeperRules.MainStoreId;
    public string FromLocationName { get; set; } = "Stoo kuu";
    public string ToLocationId { get; set; } = StorekeeperRules.MainStoreId;
    public string ToLocationName { get; set; } = "Stoo kuu";
    public string Date { get; set; } = "";
    public string? Reference { get; set; }
    public string? Notes { get; set; }
    public string? ReceivedByName { get; set; }
    public List<StoreLine> Lines { get; set; } = [];
    public Guid CreatedBy { get; set; }
    public string CreatedByName { get; set; } = "";
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

public sealed class StoreReceiving
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ClientRequestId { get; set; }
    public string Number { get; set; } = "";
    public Guid? SupplierId { get; set; }
    public string SupplierName { get; set; } = StorekeeperRules.GeneralSupplierName;
    public string LocationId { get; set; } = StorekeeperRules.MainStoreId;
    public string LocationName { get; set; } = "Stoo kuu";
    public string Date { get; set; } = "";
    public string? Reference { get; set; }
    public string? Notes { get; set; }
    public List<StoreLine> Lines { get; set; } = [];
    public int TotalBaseUnits { get; set; }
    public decimal TotalCostTzs { get; set; }
    public string Status { get; set; } = "Pending"; // Pending | Approved | Rejected
    public Guid SubmittedBy { get; set; }
    public string SubmittedByName { get; set; } = "";
    public DateTime SubmittedAt { get; set; } = DateTime.UtcNow;
    public Guid? DecidedBy { get; set; }
    public string? DecidedByName { get; set; }
    public DateTime? DecidedAt { get; set; }
    public string? Decision { get; set; }
}

public sealed class StoreTransfer
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ClientRequestId { get; set; }
    public string Number { get; set; } = "";
    public string FromLocationId { get; set; } = StorekeeperRules.MainStoreId;
    public string FromLocationName { get; set; } = "Stoo kuu";
    public string ToLocationId { get; set; } = "";
    public string ToLocationName { get; set; } = "";
    public string Date { get; set; } = "";
    public string? Reference { get; set; }
    public string? Notes { get; set; }
    public string? ReceivedByName { get; set; }
    public List<StoreLine> Lines { get; set; } = [];
    public int TotalBaseUnits { get; set; }
    public decimal TotalValueTzs { get; set; }
    public string Status { get; set; } = "Posted";
    public Guid CreatedBy { get; set; }
    public string CreatedByName { get; set; } = "";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public sealed class StoreCountLine
{
    public Guid ProductId { get; set; }
    public string ProductCode { get; set; } = "";
    public string ProductName { get; set; } = "";
    public string BaseUnit { get; set; } = "Bottle";
    public int SystemQty { get; set; }
    public int CountedQty { get; set; }
    public int Difference { get; set; } // CountedQty - SystemQty (<0 Shortage, >0 Excess)
    public decimal UnitCostTzs { get; set; }
    public decimal VarianceValueTzs { get; set; }
}

public sealed class StoreStockCount
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ClientRequestId { get; set; }
    public string Number { get; set; } = "";
    public string LocationId { get; set; } = StorekeeperRules.MainStoreId;
    public string LocationName { get; set; } = "Stoo kuu";
    public string Date { get; set; } = "";
    public List<StoreCountLine> Lines { get; set; } = [];
    public int TotalShortageUnits { get; set; }
    public int TotalExcessUnits { get; set; }
    public decimal NetVarianceValueTzs { get; set; }
    public string Reason { get; set; } = "";
    public string Status { get; set; } = "Pending"; // Pending | Approved | Rejected
    public Guid SubmittedBy { get; set; }
    public string SubmittedByName { get; set; } = "";
    public DateTime SubmittedAt { get; set; } = DateTime.UtcNow;
    public Guid? DecidedBy { get; set; }
    public string? DecidedByName { get; set; }
    public DateTime? DecidedAt { get; set; }
    public string? Decision { get; set; }
}

public sealed class StoreDamage
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ClientRequestId { get; set; }
    public string Number { get; set; } = "";
    public string LocationId { get; set; } = StorekeeperRules.MainStoreId;
    public string LocationName { get; set; } = "Stoo kuu";
    public Guid ProductId { get; set; }
    public string ProductCode { get; set; } = "";
    public string ProductName { get; set; } = "";
    public string BaseUnit { get; set; } = "Bottle";
    public int Quantity { get; set; }
    public int SystemQtyAtSubmit { get; set; }
    public decimal UnitCostTzs { get; set; }
    public decimal TotalLossTzs { get; set; }
    public string Category { get; set; } = "Breakage"; // Breakage | Spoiled | Expired | Wastage | Other
    public string Reason { get; set; } = "";
    public string Status { get; set; } = "Pending"; // Pending | Approved | Rejected
    public Guid SubmittedBy { get; set; }
    public string SubmittedByName { get; set; } = "";
    public DateTime SubmittedAt { get; set; } = DateTime.UtcNow;
    public Guid? DecidedBy { get; set; }
    public string? DecidedByName { get; set; }
    public DateTime? DecidedAt { get; set; }
    public string? Decision { get; set; }
}

public sealed class StoreApproval
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ClientRequestId { get; set; }
    public string Type { get; set; } = ""; // Receiving | StockCount | Damage
    public string DocumentNumber { get; set; } = "";
    public string Summary { get; set; } = "";
    public string LocationName { get; set; } = "";
    public decimal TotalValueTzs { get; set; }
    public Guid RequestedBy { get; set; }
    public string RequestedByName { get; set; } = "";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public Guid ResourceId { get; set; }
    public string Reason { get; set; } = "";
    public string Status { get; set; } = "Pending"; // Pending | Approved | Rejected
    public Guid? DecidedBy { get; set; }
    public string? DecidedByName { get; set; }
    public DateTime? DecidedAt { get; set; }
    public string? Decision { get; set; }
}

public sealed record StorePriceChange(
    Guid Id,
    Guid ProductId,
    string ProductCode,
    string ProductName,
    decimal PreviousCostTzs,
    decimal NewCostTzs,
    string SupplierName,
    string ReceivingNumber,
    DateTime OccurredAt);

public sealed record StoreExpiryBatch(
    Guid Id,
    Guid ProductId,
    string ProductCode,
    string ProductName,
    string BaseUnit,
    string LocationId,
    string LocationName,
    int BaseUnits,
    string ExpiryDate,
    string SupplierName,
    string ReceivingNumber,
    DateTime RecordedAt);

public sealed record StoreAudit(Guid ActorId, string ActorName, string Action, Guid ResourceId, DateTime CreatedAt, string? Summary = null);

public static class StorekeeperRules
{
    public const string MainStoreId = "MAIN_STORE";
    public const string GeneralSupplierName = "General Supplier";
    public static readonly Guid GeneralSupplierId = new("00000000-0000-0000-0000-000000000001");

    public static string SupplierName(string? name)
    {
        var value = string.Join(" ", (name ?? "").Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries));
        if (value.Length is < 1 or > 150)
            throw new InvalidOperationException("Enter a supplier name (maximum 150 characters).");
        return value;
    }

    public static string CleanLabel(string? name, string fieldLabel)
    {
        var value = string.Join(" ", (name ?? "").Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries));
        if (value.Length is < 1 or > 120)
            throw new InvalidOperationException($"Enter a valid {fieldLabel} (maximum 120 characters).");
        if (value.All(c => char.IsDigit(c) || char.IsWhiteSpace(c) || c is '-' or '.'))
            throw new InvalidOperationException($"Enter a real text {fieldLabel}, not numbers only.");
        return value;
    }

    public static string NormalizeDate(string? date, DateTime fallbackUtc)
    {
        if (!string.IsNullOrWhiteSpace(date) && DateOnly.TryParse(date.Trim(), out var parsed))
            return parsed.ToString("yyyy-MM-dd");
        return fallbackUtc.AddHours(3).ToString("yyyy-MM-dd");
    }

    public static string? NormalizeOptionalDate(string? date)
    {
        if (string.IsNullOrWhiteSpace(date)) return null;
        if (DateOnly.TryParse(date.Trim(), out var parsed))
            return parsed.ToString("yyyy-MM-dd");
        throw new InvalidOperationException("Enter a valid expiry date (YYYY-MM-DD).");
    }

    public static string ProductGroup(string? category)
    {
        var c = (category ?? "").Trim().ToLowerInvariant();
        if (c.Contains("ingredient") || c.Contains("source") || c.Contains("spice") || c.Contains("oil") || c.Contains("kitchen raw"))
            return "Ingredients";
        if (c.Contains("food") || c.Contains("chips") || c.Contains("meal") || c.Contains("grill") || c.Contains("vyakula") || c.Contains("meat") || c.Contains("kitchen"))
            return "Vyakula";
        return "Vinywaji";
    }

    public static string BaseUnitDisplay(string? unitType)
    {
        return (unitType ?? "").Trim().ToUpperInvariant() switch
        {
            "BTL" or "BOTTLE" => "Bottle",
            "CAN" => "Can",
            "KG" => "kg",
            "L" or "LTR" or "LITRE" or "LITER" => "litre",
            "PCS" or "PC" or "PIECE" => "piece",
            "PLATE" => "Plate",
            "POT" => "Pot",
            "KEG" => "Keg",
            "" => "Unit",
            _ => unitType!.Trim()
        };
    }

    public static string DamageCategory(string? value)
    {
        return value is "Breakage" or "Spoiled" or "Expired" or "Wastage" or "Other" ? value : "Breakage";
    }
}
