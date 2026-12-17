using MediatR;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Invoices.Commands;

public record RegisterPaymentCommand(
    Guid InvoiceId,
    Guid ActorUserId,
    decimal Amount,
    string PaymentMethod,
    string? ReferenceNote = null,
    string? Pin = null,
    decimal WithholdingTaxTzs = 0m,
    Guid? FinancialAccountId = null
) : IRequest<bool>;

public class RegisterPaymentCommandHandler : IRequestHandler<RegisterPaymentCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly ISecurityAuditService? _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly IGeneralLedgerService? _glService;

    public RegisterPaymentCommandHandler(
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

    public async Task<bool> Handle(RegisterPaymentCommand request, CancellationToken cancellationToken)
    {
        if (request.Amount <= 0)
        {
            throw new ArgumentException("Payment amount must be greater than zero.");
        }

        var invoice = await _context.Invoices
            .Include(i => i.Payments)
            .Include(i => i.Items)
            .FirstOrDefaultAsync(i => i.Id == request.InvoiceId && !i.IsDeleted, cancellationToken);

        if (invoice == null) throw new KeyNotFoundException("Invoice not found.");

        if (invoice.Status == InvoiceStatus.Cancelled)
        {
            throw new InvalidOperationException("Cannot register payment on a cancelled/voided invoice.");
        }

        if (invoice.Status == InvoiceStatus.Draft)
        {
            throw new InvalidOperationException("Cannot register payment on a draft invoice. Issue the invoice first.");
        }

        if (invoice.DocumentType == DocumentType.ProForma ||
            invoice.DocumentType == DocumentType.Quotation ||
            invoice.DocumentType == DocumentType.DeliveryNote ||
            invoice.DocumentType == DocumentType.CreditNote)
        {
            throw new InvalidOperationException($"Cannot register payment against a {invoice.DocumentType}. Convert it to a Tax Invoice first.");
        }

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken);
        if (actor == null) throw new KeyNotFoundException("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != invoice.BusinessUnitId)
        {
            throw new UnauthorizedAccessException("You are not authorized to modify invoices for this Business Unit.");
        }

        if (invoice.BalanceDue < request.Amount)
        {
            throw new InvalidOperationException("Payment amount exceeds balance due.");
        }

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "REGISTER_INVOICE_PAYMENT",
                category: "FINANCE",
                resource: "Invoice",
                resourceId: invoice.Id.ToString(),
                notes: $"Payment of {request.Amount} ({request.PaymentMethod}) for Invoice {invoice.InvoiceNumber}",
                additionalMetadata: new Dictionary<string, object>
                {
                    ["InvoiceNumber"] = invoice.InvoiceNumber,
                    ["Amount"] = request.Amount,
                    ["PaymentMethod"] = request.PaymentMethod,
                    ["ReferenceNote"] = request.ReferenceNote ?? ""
                },
                cancellationToken: cancellationToken);
        }

        var payment = new PaymentRecord
        {
            BusinessUnitId = invoice.BusinessUnitId,
            InvoiceId = invoice.Id,
            Amount = request.Amount,
            WithholdingTaxTzs = request.WithholdingTaxTzs,
            FinancialAccountId = request.FinancialAccountId,
            PaymentMethod = request.PaymentMethod,
            ReferenceNote = request.ReferenceNote,
            RecordedByUserId = actor.Id,
            CreatedBy = actor.Id.ToString()
        };

        invoice.RegisterPayment(payment);
        _context.PaymentRecords.Add(payment);
        if (_glService != null)
        {
            await _glService.PostPaymentAsync(invoice, payment, actor.Id, cancellationToken);
        }
        await _context.SaveChangesAsync(cancellationToken);

        if (_auditService != null)
        {
            await _auditService.LogAsync(
                action: "PAYMENT_REGISTERED",
                category: "FINANCE",
                resource: "Invoice",
                resourceId: invoice.Id.ToString(),
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: invoice.BusinessUnitId,
                businessUnitName: actor.BusinessUnitName,
                isSuccess: true,
                metadataJson: $"{{\"InvoiceNumber\":\"{invoice.InvoiceNumber}\",\"Amount\":{request.Amount},\"Method\":\"{request.PaymentMethod}\"}}",
                cancellationToken: cancellationToken
            );
        }

        return true;
    }
}
