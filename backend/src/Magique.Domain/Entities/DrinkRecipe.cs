namespace Magique.Domain.Entities;

public class DrinkRecipe
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid? DefaultStationId { get; set; }
    public string BusinessUnitName { get; set; } = string.Empty;
    public string Code { get; set; } = string.Empty; // e.g. "RCP-OLD-FASH"
    public string Name { get; set; } = string.Empty; // e.g. "Smoked Old Fashioned"
    public string Category { get; set; } = "Cocktail"; // Cocktail, Shot, Double, Pitcher, Mocktail
    public decimal SellingPriceTzs { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public List<DrinkRecipeIngredient> Ingredients { get; set; } = new();
}

public class DrinkRecipeIngredient
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid DrinkRecipeId { get; set; }
    public DrinkRecipe? DrinkRecipe { get; set; }

    public Guid BarProductId { get; set; }
    public BarProduct? BarProduct { get; set; }

    /// <summary>
    /// Pragmatic spirit tot units consumed (e.g. 1.0 tot, 1.5 tots, 0.5 tot). Set to 0 for whole-unit mixers.
    /// </summary>
    public decimal TotUnits { get; set; } = 0m;

    /// <summary>
    /// Legacy milliliter serving size retained for backward compatibility.
    /// </summary>
    public int PortionMl { get; set; } = 30;

    /// <summary>
    /// Number of servings / whole units deducted per order of this recipe (default 1).
    /// </summary>
    public int ServingsCount { get; set; } = 1;
}
