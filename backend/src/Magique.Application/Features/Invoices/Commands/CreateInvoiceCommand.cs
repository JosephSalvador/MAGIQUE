using MediatR;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Invoices.Commands;

public record CreateInvoiceCommand(
    Guid BusinessUnitId,
    Guid ActorUserId,
    Guid? ClientProfileId,
    string? WalkInClientName,
    string? WalkInClientTin,
    string? WalkInClientAddress,
    string CurrencyCode,
    decimal ExchangeRate,
    string? ClientPoNumber,
    DocumentType DocumentType,
    List<CreateInvoiceLineItemCommand> Items,
    string? Notes,
    DateTime? DueDate = null,
    bool SaveAsDraft = false,
    Guid? ParentInvoiceId = null
) : IRequest<Guid>;

public record CreateInvoiceLineItemCommand(
    string Description,
    int Quantity,
    decimal UnitPrice,
    bool ApplyVat,
    decimal Discount,
    decimal DiscountPercentage = 0m,
    bool IsDiscountPercentage = false
);

public class CreateInvoiceCommandHandler : IRequestHandler<CreateInvoiceCommand, Guid>
{
    private readonly IMagiqueDbContext _context;
    private readonly IInvoiceSequenceGenerator _sequenceGenerator;
    private readonly ISecurityAuditService? _auditService;
    private readonly ISystemSettingsProvider? _settingsProvider;
    private readonly IGeneralLedgerService? _glService;

    public CreateInvoiceCommandHandler(
        IMagiqueDbContext context,
        IInvoiceSequenceGenerator sequenceGenerator,
        ISecurityAuditService? auditService = null,
        ISystemSettingsProvider? settingsProvider = null,
        IGeneralLedgerService? glService = null)
    {
        _context = context;
        _sequenceGenerator = sequenceGenerator;
        _auditService = auditService;
        _settingsProvider = settingsProvider;
        _glService = glService;
    }

    public async Task<Guid> Handle(CreateInvoiceCommand request, CancellationToken cancellationToken)
    {
        // 1. Security Check
        var bu = await _context.BusinessUnits.FindAsync(new object[] { request.BusinessUnitId }, cancellationToken);
        if (bu == null) throw new KeyNotFoundException("Business Unit not found.");

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken);
        if (actor == null) throw new KeyNotFoundException("User not found.");

        // Ensure user has access to this BU
        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != request.BusinessUnitId)
        {
            throw new UnauthorizedAccessException("You are not authorized to create invoices for this Business Unit.");
        }

        // Load live enterprise finance & operational policies
        bool enforceCreditHold = _settingsProvider == null
            || await _settingsProvider.GetBoolAsync("operations.enforce_credit_limit_hold", true, bu.Id, cancellationToken);
        int paymentTermsDays = _settingsProvider != null
            ? Math.Clamp(await _settingsProvider.GetIntAsync("finance.default_payment_terms_days", 14, bu.Id, cancellationToken), 0, 180)
            : 14;
        decimal vatPercent = _settingsProvider != null
            ? Math.Clamp(await _settingsProvider.GetDecimalAsync("finance.default_vat_percent", 18m, bu.Id, cancellationToken), 0m, 50m)
            : 18m;
        decimal vatMultiplier = 1m + (vatPercent / 100m);

        // 2. Generate sequence number
        var prefix = bu.Code.Length >= 3 ? bu.Code.Substring(0, 3).ToUpperInvariant() : bu.Code.ToUpperInvariant();
        var invoiceNumber = await _sequenceGenerator.GenerateNextSequenceAsync(bu.Id, prefix, request.DocumentType, cancellationToken);

        // 2.5 Credit Limit Check (Only for billable Tax Invoices when policy enabled)
        var isBillableInvoice = !request.SaveAsDraft && request.DocumentType == DocumentType.TaxInvoice;
        if (enforceCreditHold && isBillableInvoice && request.ClientProfileId.HasValue)
        {
            var client = await _context.ClientProfiles.FindAsync(new object[] { request.ClientProfileId.Value }, cancellationToken);
            if (client != null && client.MaxCreditLimit.HasValue)
            {
                var outstandingInvoices = await _context.Invoices
                    .Where(i => i.ClientProfileId == client.Id &&
                        !i.IsDeleted &&
                        i.Status != InvoiceStatus.Draft &&
                        i.Status != InvoiceStatus.ProForma &&
                        i.Status != InvoiceStatus.Cancelled &&
                        i.DocumentType == DocumentType.TaxInvoice)
                    .Include(i => i.Items)
                    .Include(i => i.Payments)
                    .ToListAsync(cancellationToken);

                var currentBalance = outstandingInvoices.Sum(i => i.BalanceDue);
                var newInvoiceTotal = request.Items.Sum(item =>
                {
                    var lineGross = item.Quantity * item.UnitPrice;
                    var lineDiscount = item.IsDiscountPercentage ? lineGross * (item.DiscountPercentage / 100m) : item.Discount;
                    return Math.Max(0m, lineGross - lineDiscount) * (item.ApplyVat ? vatMultiplier : 1m);
                });

                if (currentBalance + newInvoiceTotal > client.MaxCreditLimit.Value)
                {
                    throw new InvalidOperationException($"CREDIT HOLD: Client '{client.Name}' credit limit is {client.MaxCreditLimit:N2}. Outstanding balance is {currentBalance:N2}. This invoice ({newInvoiceTotal:N2}) exceeds their allowed limit.");
                }
            }
        }

        // 3. Create Entity
        var initialStatus = request.SaveAsDraft
            ? InvoiceStatus.Draft
            : (request.DocumentType == DocumentType.ProForma ? InvoiceStatus.ProForma : InvoiceStatus.Sent);

        var issueDate = DateTime.UtcNow;
        var dueDate = request.DueDate.HasValue
            ? DateTime.SpecifyKind(request.DueDate.Value, DateTimeKind.Utc)
            : issueDate.AddDays(paymentTermsDays);

        var invoice = new Invoice
        {
            BusinessUnitId = request.BusinessUnitId,
            InvoiceNumber = invoiceNumber,
            ClientProfileId = request.ClientProfileId,
            WalkInClientName = request.WalkInClientName,
            WalkInClientTin = request.WalkInClientTin,
            WalkInClientAddress = request.WalkInClientAddress,
            CurrencyCode = request.CurrencyCode,
            ExchangeRate = request.ExchangeRate,
            ClientPoNumber = request.ClientPoNumber,
            DocumentType = request.DocumentType,
            Status = initialStatus,
            IssueDate = issueDate,
            DueDate = dueDate,
            Notes = request.Notes,
            ParentInvoiceId = request.ParentInvoiceId,
            CreatedByUserId = actor.Id,
            CreatedBy = actor.Id.ToString()
        };

        foreach (var item in request.Items)
        {
            invoice.Items.Add(new InvoiceLineItem
            {
                Description = item.Description,
                Quantity = item.Quantity,
                UnitPrice = item.UnitPrice,
                ApplyVat = item.ApplyVat,
                Discount = item.Discount,
                DiscountPercentage = item.DiscountPercentage,
                IsDiscountPercentage = item.IsDiscountPercentage,
                SourceType = "Manual"
            });
        }

        invoice.SyncPersistedTotals();
        _context.Invoices.Add(invoice);
        if (_glService != null && !request.SaveAsDraft && invoice.DocumentType == DocumentType.TaxInvoice)
        {
            await _glService.PostTaxInvoiceAsync(invoice, actor.Id, cancellationToken);
        }
        await _context.SaveChangesAsync(cancellationToken);

        // 4. Hash-Chained Security Audit Log (preserves SHA-256 tamper-evident ledger)
        if (_auditService != null)
        {
            await _auditService.LogAsync(
                action: "INVOICE_GENERATED",
                category: "FINANCE",
                resource: "Invoice",
                resourceId: invoice.Id.ToString(),
                actorUserId: actor.Id,
                actorEmployeeCode: actor.EmployeeCode,
                actorName: actor.FullName,
                businessUnitId: bu.Id,
                businessUnitName: bu.Name,
                isSuccess: true,
                metadataJson: $"{{\"InvoiceNumber\":\"{invoice.InvoiceNumber}\",\"DocumentType\":\"{invoice.DocumentType}\",\"Currency\":\"{invoice.CurrencyCode}\"}}",
                cancellationToken: cancellationToken
            );
        }

        return invoice.Id;
    }
}
