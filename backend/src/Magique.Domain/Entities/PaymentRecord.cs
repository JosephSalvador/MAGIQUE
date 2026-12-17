namespace Magique.Domain.Entities;

public class PaymentRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid? BusinessUnitId { get; set; }
    public Guid InvoiceId { get; set; }
    public Invoice? Invoice { get; set; }

    public decimal Amount { get; set; }
    public decimal WithholdingTaxTzs { get; set; } = 0m;
    public Guid? FinancialAccountId { get; set; }
    public Guid? JournalEntryId { get; set; }
    public DateTime PaymentDate { get; set; } = DateTime.UtcNow;
    public string PaymentMethod { get; set; } = string.Empty;
    public string? ExternalReference { get; set; } // M-Pesa / Bank Transfer confirmation reference
    public string? ReferenceNote { get; set; }

    public bool IsVoided { get; set; } = false;
    public DateTime? VoidedAt { get; set; }
    public string? VoidReason { get; set; }

    public Guid? RecordedByUserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public string? CreatedBy { get; set; }
}
