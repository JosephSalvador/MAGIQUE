namespace Magique.Domain.Entities;

public class InvoiceSequence
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid BusinessUnitId { get; set; }
    public string DocumentType { get; set; } = string.Empty; // INV, PRO, CRN
    public string YearMonth { get; set; } = string.Empty;    // YYMM e.g. 2603

    public int CurrentSequence { get; set; }

    // Concurrency token to prevent gapless sequence race conditions (Optimistic Concurrency)
    public byte[]? RowVersion { get; set; }
}
