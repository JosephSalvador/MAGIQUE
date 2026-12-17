using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Invoices.Commands;

public record VoidInvoiceCommand(
    Guid InvoiceId,
    Guid ActorUserId,
    string? VoidReason = null
) : IRequest<bool>;

public class VoidInvoiceCommandHandler : IRequestHandler<VoidInvoiceCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public VoidInvoiceCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<bool> Handle(VoidInvoiceCommand request, CancellationToken cancellationToken)
    {
        var invoice = await _dbContext.Invoices
            .Include(i => i.Payments)
            .FirstOrDefaultAsync(i => i.Id == request.InvoiceId && !i.IsDeleted, cancellationToken);

        if (invoice == null) throw new KeyNotFoundException($"Invoice with ID '{request.InvoiceId}' not found.");

        if (invoice.Status == InvoiceStatus.Cancelled)
        {
            throw new InvalidOperationException("Invoice is already voided/cancelled.");
        }

        if (invoice.Status == InvoiceStatus.Paid || invoice.AmountPaid > 0)
        {
            throw new InvalidOperationException("Cannot void an invoice with recorded payments. Reverse payments or issue a credit note first.");
        }

        invoice.Status = InvoiceStatus.Cancelled;
        invoice.Notes = string.IsNullOrWhiteSpace(request.VoidReason)
            ? $"{invoice.Notes} [VOIDED: {DateTime.UtcNow:yyyy-MM-dd}]"
            : $"{invoice.Notes} [VOIDED: {request.VoidReason.Trim()}]";
        invoice.UpdatedAt = DateTime.UtcNow;

        await _dbContext.SaveChangesAsync(cancellationToken);

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "INVOICE_VOIDED",
            category: "FINANCE",
            resource: "Invoice",
            resourceId: invoice.Id.ToString(),
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            isSuccess: true,
            metadataJson: $"{{\"invoiceNumber\":\"{invoice.InvoiceNumber}\",\"reason\":\"{request.VoidReason}\"}}",
            cancellationToken: cancellationToken);

        return true;
    }
}
