namespace Magique.Domain.Entities;

public class BarTerminalStockAllocation
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string DeviceId { get; set; } = string.Empty;
    public Guid BarProductId { get; set; }
    public Guid? StationStockBalanceId { get; set; }
    public Guid? KitchenBatchId { get; set; }
    public decimal RemainingUnits { get; set; }
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
