namespace Magique.Domain.Entities;

public class BarProduct
{
    public Guid Id { get; set; } = Guid.NewGuid();

    // Multi-Business Scoping: Which subsidiary operates this bar (e.g. Magique Luxury Lounge Ltd)
    public Guid BusinessUnitId { get; set; }
    public string BusinessUnitName { get; set; } = string.Empty;
    public string OfficeLocation { get; set; } = string.Empty;

    public string Code { get; set; } = string.Empty; // e.g. "BEV-WKY-001"
    public string Name { get; set; } = string.Empty; // e.g. "Johnnie Walker Black Label"
    public string Category { get; set; } = string.Empty; // Whisky, Cognac, Beer, Wine, Spirit, SoftDrink
    public string UnitType { get; set; } = "BTL"; // BTL, CAN, KEG
    public int VolumeMl { get; set; } = 750; // standard bottle size in ml (e.g. 750ml, 1000ml, 330ml)
    public decimal PriceTzs { get; set; } // Selling price per bottle / single unit

    // Two-Tier Inventory Segregation
    public int MainStoreUnits { get; set; } = 0; // Bulk inventory in back warehouse
    public int FrontBarUnits { get; set; } = 0;  // Active inventory chilled/stocked behind front bar
    public int FrontBarOpenMl { get; set; } = 0; // Milliliters remaining in currently opened bottle
    public int MinReorderPoint { get; set; } = 12; // When front bar dips below this, restock ticket generates

    public bool IsActive { get; set; } = true;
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
