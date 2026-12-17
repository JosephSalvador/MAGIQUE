using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class BarProduct
{
    public Guid Id { get; set; } = Guid.NewGuid();

    // Multi-Business Scoping: Which subsidiary operates this bar (e.g. Magique Luxury Lounge Ltd)
    public Guid BusinessUnitId { get; set; }
    public Guid? LocationId { get; set; }
    public Guid? SupplierVendorId { get; set; }
    public Guid? DefaultStationId { get; set; }
    public string BusinessUnitName { get; set; } = string.Empty;
    public string OfficeLocation { get; set; } = string.Empty;

    public string Code { get; set; } = string.Empty; // e.g. "BEV-WKY-001"
    public string Name { get; set; } = string.Empty; // e.g. "Johnnie Walker Black Label"
    public string Category { get; set; } = string.Empty; // Whisky, Cognac, Beer, Wine, Spirit, SoftDrink, Food, Chipsi, Shisha
    public string UnitType { get; set; } = "BTL"; // BTL, CAN, KEG, PLATE, POT
    public BarProductTrackingMode TrackingMode { get; set; } = BarProductTrackingMode.CrateAndUnit;
    public int VolumeMl { get; set; } = 750; // standard bottle size in ml (e.g. 750ml, 700ml, 500ml)
    public int UnitsPerCrate { get; set; } = 24; // e.g. 24 sodas/beers per crate, 12 spirits per carton
    public int TotsPerBottle { get; set; } = 25; // Standard jigger yield per bottle (e.g. 25 tots for 750ml, 23 for 700ml)
    public bool AllowWholeBottleSale { get; set; } = true;
    public bool AllowTotSale { get; set; } = false;
    public bool RequiresEmptyBottleReturn { get; set; } = true; // Selective empty bottle return toggle
    public decimal CostPriceTzs { get; set; } // Buying cost per unit for COGS & margin reporting
    public decimal PriceTzs { get; set; } // Selling price per bottle / plate / pot
    public decimal TotSellingPriceTzs { get; set; } // Selling price per single tot (if AllowTotSale)
    public int? EmptyBottleWeightGrams { get; set; } // Optional digital scale tare weight (e.g. 520g)
    public int? FullBottleWeightGrams { get; set; } // Optional digital scale full weight (e.g. 1220g)
    public decimal PourToleranceTots { get; set; } = 2.0m; // Allowable pouring tolerance per shift before flagging shrinkage

    // Two-Tier Inventory Segregation
    public int MainStoreUnits { get; set; } = 0; // Bulk inventory in back warehouse (tracked in units; UI displays Crates + Loose)
    public int FrontBarUnits { get; set; } = 0;  // Active inventory stocked across counters
    public int FrontBarOpenMl { get; set; } = 0; // Legacy ml gauge retained for backward compatibility
    public int MinReorderPoint { get; set; } = 12; // When counter dips below this, restock alert generates
    public string? ImageUrl { get; set; }
    public string? AllergenTags { get; set; }
    public bool IsPopularQuickPick { get; set; } = false;

    public bool IsActive { get; set; } = true;
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public void ReceiveStockToMainStore(int units)
    {
        MainStoreUnits += units;
        UpdatedAt = DateTime.UtcNow;
    }

    public void TransferToFrontBar(int units)
    {
        if (MainStoreUnits < units)
        {
            throw new InvalidOperationException($"Insufficient main store stock ({MainStoreUnits}) to transfer {units} units.");
        }
        MainStoreUnits -= units;
        FrontBarUnits += units;
        UpdatedAt = DateTime.UtcNow;
    }

    public void DispatchFromMainStore(int units)
    {
        if (units <= 0) throw new InvalidOperationException("Dispatch units must be greater than zero.");
        if (MainStoreUnits < units)
        {
            throw new InvalidOperationException($"Insufficient main store stock ({MainStoreUnits}) to dispatch {units} units.");
        }
        MainStoreUnits -= units;
        UpdatedAt = DateTime.UtcNow;
    }

    public void ReceiveToFrontBar(int units)
    {
        if (units <= 0) return;
        FrontBarUnits += units;
        UpdatedAt = DateTime.UtcNow;
    }

    public void DepleteRecipe(int servings, int portionMlPerServing = 30)
    {
        int requiredTotalMl = servings * portionMlPerServing;

        // If unit is bottled beer/wine, deduct directly from full units
        if (UnitType == "CAN" || (Category == "Beer" && VolumeMl <= 500))
        {
            if (FrontBarUnits < servings)
            {
                throw new InvalidOperationException($"Insufficient front bar units for {Name}. Required: {servings}, Available: {FrontBarUnits}");
            }
            FrontBarUnits -= servings;
            UpdatedAt = DateTime.UtcNow;
            return;
        }

        // Spirits/Cocktail recipes: deduct from open ml gauge first, cracking new bottles when required
        while (requiredTotalMl > 0)
        {
            if (FrontBarOpenMl >= requiredTotalMl)
            {
                FrontBarOpenMl -= requiredTotalMl;
                requiredTotalMl = 0;
            }
            else
            {
                requiredTotalMl -= FrontBarOpenMl;
                FrontBarOpenMl = 0;

                // Need to open a fresh bottle from front bar stock
                if (FrontBarUnits <= 0)
                {
                    throw new InvalidOperationException($"Front bar ran out of full bottles for {Name} during recipe fulfillment.");
                }

                FrontBarUnits -= 1;
                FrontBarOpenMl = VolumeMl;
            }
        }

        UpdatedAt = DateTime.UtcNow;
    }
}
