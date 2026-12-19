namespace Magique.Domain.Entities;

public class BarSplitBill
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid BarOrderId { get; set; }
    public string Label { get; set; } = "";
    public string LinesJson { get; set; } = "[]";
    public decimal AmountTzs { get; set; }
    public bool Paid { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
