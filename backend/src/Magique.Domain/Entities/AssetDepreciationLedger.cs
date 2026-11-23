namespace Magique.Domain.Entities;

public class AssetDepreciationLedger
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid AssetItemId { get; set; }
    public int PeriodYear { get; set; }
    public int PeriodMonth { get; set; }
    public decimal OpeningBookValueTzs { get; set; }
    public decimal DepreciationAmountTzs { get; set; }
    public decimal ClosingBookValueTzs { get; set; }
    public DateTime CalculatedAt { get; set; } = DateTime.UtcNow;
}
