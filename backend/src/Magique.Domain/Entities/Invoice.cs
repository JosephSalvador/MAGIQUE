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

    // Enterprise Fiscal & Linkage Fields
    public Guid? CreatedByUserId { get; set; }
    public Guid? ParentInvoiceId { get; set; } // For Credit Notes / Pro-Forma conversions
    public Guid? JournalEntryId { get; set; } // Linked GL JournalEntry when posted
    public string? EfdReceiptCode { get; set; } // TRA EFD Fiscalization readiness
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }

    // Persisted Financial Totals (enables direct SQL / BI reporting without scanning line items)
    public decimal PersistedSubtotal { get; set; } = 0m;
    public decimal PersistedVat { get; set; } = 0m;
    public decimal PersistedGrandTotal { get; set; } = 0m;
    public decimal PersistedAmountPaid { get; set; } = 0m;

    // Tracking
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public string? CreatedBy { get; set; }
    public DateTime? UpdatedAt { get; set; }

    // Domain Logic / Calculations
    public decimal TotalSubtotal => Items.Count > 0 ? Items.Sum(i => i.Subtotal) : PersistedSubtotal;
    public decimal TotalVat => Items.Count > 0 ? Items.Sum(i => i.VatAmount) : PersistedVat;
    public decimal GrandTotal => TotalSubtotal + TotalVat;
    public decimal AmountPaid => Payments.Count > 0 ? Payments.Where(p => !p.IsVoided).Sum(p => p.Amount) : PersistedAmountPaid;
    public decimal BalanceDue => GrandTotal - AmountPaid;

    public void SyncPersistedTotals()
    {
        PersistedSubtotal = Items.Sum(i => i.Subtotal);
        PersistedVat = Items.Sum(i => i.VatAmount);
        PersistedGrandTotal = PersistedSubtotal + PersistedVat;
        PersistedAmountPaid = Payments.Where(p => !p.IsVoided).Sum(p => p.Amount);
    }

    public void RegisterPayment(PaymentRecord payment)
    {
        Payments.Add(payment);
        SyncPersistedTotals();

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
