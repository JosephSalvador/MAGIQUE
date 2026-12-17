using MediatR;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Invoices.Commands;

public record CreateCreditNoteCommand(
    Guid ParentInvoiceId,
    Guid ActorUserId,
    decimal Amount,
    string Reason,
    bool ApplyVat = true,
    string? Pin = null
) : IRequest<Guid>;

public class CreateCreditNoteCommandHandler : IRequestHandler<CreateCreditNoteCommand, Guid>
{
    private readonly IMagiqueDbContext _context;
    private readonly IInvoiceSequenceGenerator _sequenceGenerator;
    private readonly ISecurityAuditService? _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly IGeneralLedgerService? _glService;

    public CreateCreditNoteCommandHandler(
        IMagiqueDbContext context,
        IInvoiceSequenceGenerator sequenceGenerator,
        ISecurityAuditService? auditService = null,
        IStepUpPinVerifier? pinVerifier = null,
        IGeneralLedgerService? glService = null)
    {
        _context = context;
        _sequenceGenerator = sequenceGenerator;
        _auditService = auditService;
        _pinVerifier = pinVerifier;
        _glService = glService;
    }

    public async Task<Guid> Handle(CreateCreditNoteCommand request, CancellationToken cancellationToken)
    {
        if (request.Amount <= 0)
            throw new ArgumentException("Credit note amount must be greater than zero.");

        var parent = await _context.Invoices
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .FirstOrDefaultAsync(i => i.Id == request.ParentInvoiceId && !i.IsDeleted, cancellationToken)
            ?? throw new KeyNotFoundException("Parent invoice not found.");

        if (parent.DocumentType != DocumentType.TaxInvoice || parent.Status == InvoiceStatus.Draft || parent.Status == InvoiceStatus.Cancelled)
            throw new InvalidOperationException("Credit notes can only be issued against active Tax Invoices.");

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != parent.BusinessUnitId)
            throw new UnauthorizedAccessException("Not authorized for this Business Unit.");

        if (request.Amount > parent.GrandTotal)
            throw new InvalidOperationException($"Credit note amount ({request.Amount:N2}) cannot exceed original invoice total ({parent.GrandTotal:N2}).");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "ISSUE_CREDIT_NOTE",
                category: "FINANCE",
                resource: "Invoice",
                resourceId: parent.Id.ToString(),
                notes: $"Credit Note for {parent.InvoiceNumber}: {request.Reason}",
                cancellationToken: cancellationToken);
        }

        var bu = await _context.BusinessUnits.FindAsync(new object[] { parent.BusinessUnitId }, cancellationToken)
            ?? throw new KeyNotFoundException("Business unit not found.");
        var prefix = bu.Code.Length >= 3 ? bu.Code[..3].ToUpperInvariant() : bu.Code.ToUpperInvariant();
        var cnNumber = await _sequenceGenerator.GenerateNextSequenceAsync(bu.Id, prefix, DocumentType.CreditNote, cancellationToken);

        // If VAT applies, back-calculate net unit price so Subtotal + 18% VAT = request.Amount
        var netAmount = request.ApplyVat ? Math.Round(request.Amount / 1.18m, 2, MidpointRounding.AwayFromZero) : request.Amount;

        var creditNote = new Invoice
        {
            BusinessUnitId = parent.BusinessUnitId,
            InvoiceNumber = cnNumber,
            ClientProfileId = parent.ClientProfileId,
            WalkInClientName = parent.WalkInClientName,
            WalkInClientTin = parent.WalkInClientTin,
            WalkInClientAddress = parent.WalkInClientAddress,
            CurrencyCode = parent.CurrencyCode,
            ExchangeRate = parent.ExchangeRate,
            DocumentType = DocumentType.CreditNote,
            Status = InvoiceStatus.Sent,
            IssueDate = DateTime.UtcNow,
            DueDate = DateTime.UtcNow,
            ParentInvoiceId = parent.Id,
            Notes = $"Credit Note for {parent.InvoiceNumber}: {request.Reason}",
            CreatedByUserId = actor.Id,
            CreatedBy = actor.Id.ToString()
        };

        creditNote.Items.Add(new InvoiceLineItem
        {
            Description = $"Credit Adjustment ({parent.InvoiceNumber}): {request.Reason}",
            Quantity = 1,
            UnitPrice = netAmount,
            ApplyVat = request.ApplyVat,
            SourceType = "CreditNote",
            SourceEntityId = parent.Id
        });

        creditNote.SyncPersistedTotals();
        _context.Invoices.Add(creditNote);

        if (_glService != null)
        {
            await _glService.PostCreditNoteAsync(creditNote, actor.Id, cancellationToken);
        }

        await _context.SaveChangesAsync(cancellationToken);

        if (_auditService != null)
        {
            await _auditService.LogAsync(
                action: "CREDIT_NOTE_ISSUED",
                category: "FINANCE",
                resource: "Invoice",
                resourceId: creditNote.Id.ToString(),
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: bu.Id,
                businessUnitName: bu.Name,
                isSuccess: true,
                metadataJson: $"{{\"CreditNoteNumber\":\"{cnNumber}\",\"ParentInvoice\":\"{parent.InvoiceNumber}\",\"Amount\":{request.Amount}}}",
                cancellationToken: cancellationToken);
        }

        return creditNote.Id;
    }
}

public record VoidPaymentCommand(
    Guid InvoiceId,
    Guid PaymentId,
    Guid ActorUserId,
    string Reason,
    string? Pin = null
) : IRequest<bool>;

public class VoidPaymentCommandHandler : IRequestHandler<VoidPaymentCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly ISecurityAuditService? _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly IGeneralLedgerService? _glService;

    public VoidPaymentCommandHandler(
        IMagiqueDbContext context,
        ISecurityAuditService? auditService = null,
        IStepUpPinVerifier? pinVerifier = null,
        IGeneralLedgerService? glService = null)
    {
        _context = context;
        _auditService = auditService;
        _pinVerifier = pinVerifier;
        _glService = glService;
    }

    public async Task<bool> Handle(VoidPaymentCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.Reason))
            throw new ArgumentException("A reason is required to void a payment.");

        var invoice = await _context.Invoices
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .FirstOrDefaultAsync(i => i.Id == request.InvoiceId && !i.IsDeleted, cancellationToken)
            ?? throw new KeyNotFoundException("Invoice not found.");

        var payment = invoice.Payments.FirstOrDefault(p => p.Id == request.PaymentId)
            ?? throw new KeyNotFoundException("Payment record not found.");

        if (payment.IsVoided)
            throw new InvalidOperationException("Payment is already voided.");

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != invoice.BusinessUnitId)
            throw new UnauthorizedAccessException("Not authorized for this Business Unit.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "VOID_INVOICE_PAYMENT",
                category: "FINANCE",
                resource: "PaymentRecord",
                resourceId: payment.Id.ToString(),
                notes: $"Void payment {payment.Amount:N2} on {invoice.InvoiceNumber}: {request.Reason}",
                cancellationToken: cancellationToken);
        }

        payment.IsVoided = true;
        payment.VoidedAt = DateTime.UtcNow;
        payment.VoidReason = request.Reason;

        invoice.SyncPersistedTotals();
        var paid = invoice.AmountPaid;
        invoice.Status = paid >= invoice.GrandTotal
            ? InvoiceStatus.Paid
            : (paid > 0 ? InvoiceStatus.PartiallyPaid : (invoice.DueDate < DateTime.UtcNow ? InvoiceStatus.Overdue : InvoiceStatus.Sent));
        invoice.UpdatedAt = DateTime.UtcNow;

        if (_glService != null)
        {
            await _glService.PostPaymentVoidAsync(invoice, payment, actor.Id, cancellationToken);
        }

        await _context.SaveChangesAsync(cancellationToken);

        if (_auditService != null)
        {
            await _auditService.LogAsync(
                action: "PAYMENT_VOIDED",
                category: "FINANCE",
                resource: "PaymentRecord",
                resourceId: payment.Id.ToString(),
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: invoice.BusinessUnitId,
                businessUnitName: null,
                isSuccess: true,
                metadataJson: $"{{\"InvoiceNumber\":\"{invoice.InvoiceNumber}\",\"Amount\":{payment.Amount},\"Reason\":\"{request.Reason}\"}}",
                cancellationToken: cancellationToken);
        }

        return true;
    }
}
