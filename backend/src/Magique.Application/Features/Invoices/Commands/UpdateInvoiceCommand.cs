using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Invoices.Commands;

public record UpdateInvoiceCommand(
    Guid InvoiceId,
    Guid ActorUserId,
    string? Notes = null,
    string? ClientPoNumber = null,
    DateTime? DueDate = null,
    List<CreateInvoiceLineItemCommand>? Items = null,
    bool PublishDraft = false
) : IRequest<Guid>;

public class UpdateInvoiceCommandHandler : IRequestHandler<UpdateInvoiceCommand, Guid>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly ISystemSettingsProvider? _settingsProvider;

    public UpdateInvoiceCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        ISystemSettingsProvider? settingsProvider = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _settingsProvider = settingsProvider;
    }

    public async Task<Guid> Handle(UpdateInvoiceCommand request, CancellationToken cancellationToken)
    {
        var invoice = await _dbContext.Invoices
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .FirstOrDefaultAsync(i => i.Id == request.InvoiceId && !i.IsDeleted, cancellationToken);

        if (invoice == null) throw new KeyNotFoundException($"Invoice with ID '{request.InvoiceId}' not found.");

        if (invoice.Status == InvoiceStatus.Paid || invoice.Status == InvoiceStatus.Cancelled)
        {
            throw new InvalidOperationException($"Cannot modify invoice in '{invoice.Status}' status.");
        }

        if (request.Notes != null) invoice.Notes = request.Notes.Trim();
        if (request.ClientPoNumber != null) invoice.ClientPoNumber = request.ClientPoNumber.Trim();
        if (request.DueDate.HasValue)
        {
            invoice.DueDate = request.DueDate.Value.Kind == DateTimeKind.Unspecified
                ? DateTime.SpecifyKind(request.DueDate.Value, DateTimeKind.Utc)
                : request.DueDate.Value.ToUniversalTime();
        }
        if (request.PublishDraft && invoice.Status == InvoiceStatus.Draft)
        {
            invoice.Status = invoice.DocumentType == DocumentType.ProForma ? InvoiceStatus.ProForma : InvoiceStatus.Sent;
        }

        if (request.Items != null && request.Items.Count > 0)
        {
            // Remove previous items
            _dbContext.InvoiceLineItems.RemoveRange(invoice.Items);
            invoice.Items.Clear();

            foreach (var item in request.Items)
            {
                invoice.Items.Add(new InvoiceLineItem
                {
                    InvoiceId = invoice.Id,
                    Description = item.Description.Trim(),
                    Quantity = item.Quantity,
                    UnitPrice = item.UnitPrice,
                    ApplyVat = item.ApplyVat,
                    Discount = item.Discount,
                    DiscountPercentage = item.DiscountPercentage,
                    IsDiscountPercentage = item.IsDiscountPercentage,
                });
            }

            invoice.SyncPersistedTotals();
        }

        invoice.UpdatedAt = DateTime.UtcNow;
        await _dbContext.SaveChangesAsync(cancellationToken);

        var actor = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "INVOICE_UPDATED",
            category: "FINANCE",
            resource: "Invoice",
            resourceId: invoice.Id.ToString(),
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            isSuccess: true,
            metadataJson: $"{{\"invoiceNumber\":\"{invoice.InvoiceNumber}\",\"total\":{invoice.PersistedGrandTotal}}}",
            cancellationToken: cancellationToken);

        return invoice.Id;
    }
}
