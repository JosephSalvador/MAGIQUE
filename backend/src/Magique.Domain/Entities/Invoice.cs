using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class Invoice
{
    public Guid Id { get; set; } = Guid.NewGuid();

    // Identity & Sequence
    public string InvoiceNumber { get; set; } = string.Empty; // Format: [DOC_TYPE]-[BU_CODE]-[YYMM]-[SEQ]
    public Guid BusinessUnitId { get; set; }

    // Client linkage
    public Guid? ClientProfileId { get; set; }
    public ClientProfile? ClientProfile { get; set; }

    // Walk-in client details
    public string? WalkInClientName { get; set; }
    public string? WalkInClientTin { get; set; }
    public string? WalkInClientAddress { get; set; }

    // Classification & Enterprise Config
    public DocumentType DocumentType { get; set; }
    public InvoiceStatus Status { get; set; }
    public string CurrencyCode { get; set; } = "TZS";
    public decimal ExchangeRate { get; set; } = 1m;
    public string? ClientPoNumber { get; set; }

    // Dates
    public DateTime IssueDate { get; set; } = DateTime.UtcNow;
    public DateTime DueDate { get; set; }

    // Collections
    public ICollection<InvoiceLineItem> Items { get; set; } = new List<InvoiceLineItem>();
    public ICollection<PaymentRecord> Payments { get; set; } = new List<PaymentRecord>();

    public string? Notes { get; set; }

    // Tracking
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public string? CreatedBy { get; set; }
    public DateTime? UpdatedAt { get; set; }

    // Domain Logic / Calculations
    public decimal TotalSubtotal => Items.Sum(i => i.Subtotal);
    public decimal TotalVat => Items.Sum(i => i.VatAmount);
    public decimal GrandTotal => TotalSubtotal + TotalVat;
    public decimal AmountPaid => Payments.Sum(p => p.Amount);
    public decimal BalanceDue => GrandTotal - AmountPaid;

    public void RegisterPayment(PaymentRecord payment)
    {
        Payments.Add(payment);

        var paid = AmountPaid; // Accessing property calculates current sum

        if (paid >= GrandTotal)
        {
            Status = InvoiceStatus.Paid;
        }
        else if (paid > 0)
        {
            Status = InvoiceStatus.PartiallyPaid;
        }

        UpdatedAt = DateTime.UtcNow;
    }
}
