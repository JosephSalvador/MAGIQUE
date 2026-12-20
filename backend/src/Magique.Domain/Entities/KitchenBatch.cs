namespace Magique.Domain.Entities;

public class KitchenBatch
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid BarProductId { get; set; }
    public decimal InputQuantity { get; set; }
    public string InputUnit { get; set; } = "kg";
    public int ProducedPortions { get; set; }
    public int RemainingPortions { get; set; }
    public int ReservedPortions { get; set; }
    public Guid CreatedBy { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class KitchenPortionAllocation
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid KitchenBatchId { get; set; }
    public Guid OrderItemId { get; set; }
    public int Portions { get; set; }
    public bool Restored { get; set; }
}
