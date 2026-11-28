namespace Magique.Domain.Entities;

public class InvoiceLineItem
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid InvoiceId { get; set; }
    public Invoice? Invoice { get; set; } // Navigation property

    public string Description { get; set; } = string.Empty;
    public int Quantity { get; set; }
    public decimal UnitPrice { get; set; }
    public bool ApplyVat { get; set; }
    public decimal Discount { get; set; }
    public decimal DiscountPercentage { get; set; } = 0m;
    public bool IsDiscountPercentage { get; set; } = false;

    // Optional cross-module origin (Manual, BarOrder, AssetRental, DamageClaim)
    public string? SourceType { get; set; }
    public Guid? SourceEntityId { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    // Derived calculations
    public decimal CalculatedDiscount => IsDiscountPercentage ? (Quantity * UnitPrice) * (DiscountPercentage / 100m) : Discount;
    public decimal Subtotal => (Quantity * UnitPrice) - CalculatedDiscount;
    public decimal VatAmount => ApplyVat ? Subtotal * 0.18m : 0m;
    public decimal Total => Subtotal + VatAmount;
}
