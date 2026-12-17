using MediatR;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Invoices.Commands;

public record ConvertProFormaToTaxInvoiceCommand(Guid InvoiceId, Guid ActorUserId, string? Pin = null) : IRequest<string>;

public class ConvertProFormaToTaxInvoiceCommandHandler : IRequestHandler<ConvertProFormaToTaxInvoiceCommand, string>
{
    private readonly IMagiqueDbContext _context;
    private readonly IInvoiceSequenceGenerator _sequenceGenerator;
    private readonly ISecurityAuditService? _auditService;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly IGeneralLedgerService? _glService;

    public ConvertProFormaToTaxInvoiceCommandHandler(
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

    public async Task<string> Handle(ConvertProFormaToTaxInvoiceCommand request, CancellationToken cancellationToken)
    {
        var invoice = await _context.Invoices
            .Include(i => i.Items)
            .FirstOrDefaultAsync(i => i.Id == request.InvoiceId, cancellationToken);
        if (invoice == null) throw new KeyNotFoundException("Invoice not found.");

        if (invoice.Status == InvoiceStatus.Cancelled || invoice.IsDeleted)
        {
            throw new InvalidOperationException("Cannot convert a cancelled or deleted document.");
        }

        if (invoice.DocumentType != DocumentType.ProForma && invoice.DocumentType != DocumentType.Quotation)
        {
            throw new InvalidOperationException("Only Pro-Forma invoices or Quotations can be converted to Tax Invoices.");
        }

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken);
        if (actor == null) throw new KeyNotFoundException("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != invoice.BusinessUnitId)
        {
            throw new UnauthorizedAccessException("You are not authorized to modify invoices for this Business Unit.");
        }

        var bu = await _context.BusinessUnits.FindAsync(new object[] { invoice.BusinessUnitId }, cancellationToken);
        if (bu == null) throw new KeyNotFoundException("Business unit not found.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "CONVERT_PROFORMA_TO_TAX_INVOICE",
                category: "FINANCE",
                resource: "Invoice",
                resourceId: invoice.Id.ToString(),
                notes: $"Converting Pro-Forma {invoice.InvoiceNumber} to Tax Invoice",
                additionalMetadata: new Dictionary<string, object>
                {
                    ["ProFormaNumber"] = invoice.InvoiceNumber,
                    ["TotalAmount"] = invoice.GrandTotal,
                    ["Currency"] = invoice.CurrencyCode
                },
                cancellationToken: cancellationToken);
        }

        var prefix = bu.Code.Length >= 3 ? bu.Code.Substring(0, 3).ToUpperInvariant() : bu.Code.ToUpperInvariant();
        var newNumber = await _sequenceGenerator.GenerateNextSequenceAsync(bu.Id, prefix, DocumentType.TaxInvoice, cancellationToken);

        invoice.DocumentType = DocumentType.TaxInvoice;
        invoice.InvoiceNumber = newNumber;
        invoice.Status = InvoiceStatus.Sent;
        invoice.IssueDate = DateTime.UtcNow;
        invoice.DueDate = DateTime.UtcNow.AddDays(14);
        invoice.UpdatedAt = DateTime.UtcNow;

        if (_glService != null)
        {
            await _glService.PostTaxInvoiceAsync(invoice, actor.Id, cancellationToken);
        }

        await _context.SaveChangesAsync(cancellationToken);

        if (_auditService != null)
        {
            await _auditService.LogAsync(
                action: "PROFORMA_CONVERTED",
                category: "FINANCE",
                resource: "Invoice",
                resourceId: invoice.Id.ToString(),
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: invoice.BusinessUnitId,
                businessUnitName: bu.Name,
                isSuccess: true,
                metadataJson: $"{{\"NewInvoiceNumber\":\"{newNumber}\"}}",
                cancellationToken: cancellationToken
            );
        }

        return newNumber;
    }
}
