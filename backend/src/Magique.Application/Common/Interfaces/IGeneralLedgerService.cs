using Magique.Domain.Entities;

namespace Magique.Application.Common.Interfaces;

public interface IGeneralLedgerService
{
    Task<JournalEntry?> PostTaxInvoiceAsync(Invoice invoice, Guid actorUserId, CancellationToken cancellationToken = default);
    Task<JournalEntry?> PostPaymentAsync(Invoice invoice, PaymentRecord payment, Guid actorUserId, CancellationToken cancellationToken = default);
    Task<JournalEntry?> PostPaymentVoidAsync(Invoice invoice, PaymentRecord payment, Guid actorUserId, CancellationToken cancellationToken = default);
    Task<JournalEntry?> PostCreditNoteAsync(Invoice creditNote, Guid actorUserId, CancellationToken cancellationToken = default);
    Task<JournalEntry?> PostFinanceRequestDisbursementAsync(FinanceRequest request, Guid actorUserId, CancellationToken cancellationToken = default);
    Task<JournalEntry?> PostImprestRetirementAsync(FinanceRequest request, Guid actorUserId, CancellationToken cancellationToken = default);
    Task<JournalEntry> PostManualJournalAsync(
        Guid businessUnitId,
        DateTime entryDate,
        string description,
        string? referenceNumber,
        IReadOnlyList<(Guid AccountId, decimal DebitTzs, decimal CreditTzs, string? LineDescription, Guid? DepartmentId)> lines,
        Guid createdByUserId,
        Guid postedByUserId,
        CancellationToken cancellationToken = default);
}
