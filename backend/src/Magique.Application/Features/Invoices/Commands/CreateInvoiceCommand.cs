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
    string? Notes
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

    public CreateInvoiceCommandHandler(
        IMagiqueDbContext context,
        IInvoiceSequenceGenerator sequenceGenerator)
    {
        _context = context;
        _sequenceGenerator = sequenceGenerator;
    }

    public async Task<Guid> Handle(CreateInvoiceCommand request, CancellationToken cancellationToken)
    {
        // 1. Security Check
        var bu = await _context.BusinessUnits.FindAsync(new object[] { request.BusinessUnitId }, cancellationToken);
        if (bu == null) throw new Exception("Business Unit not found.");

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken);
        if (actor == null) throw new Exception("User not found.");

        // Ensure user has access to this BU
        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != request.BusinessUnitId)
        {
            throw new UnauthorizedAccessException("You are not authorized to create invoices for this Business Unit.");
        }

        // 2. Generate sequence number
        var invoiceNumber = await _sequenceGenerator.GenerateNextSequenceAsync(bu.Id, bu.Code.Substring(0, 3).ToUpper(), request.DocumentType, cancellationToken);

        // 2.5 Credit Limit Check (Only if corporate client)
        if (request.ClientProfileId.HasValue)
        {
            var client = await _context.ClientProfiles.FindAsync(new object[] { request.ClientProfileId.Value }, cancellationToken);
            if (client != null && client.MaxCreditLimit.HasValue)
            {
                var outstandingInvoices = await _context.Invoices
                    .Where(i => i.ClientProfileId == client.Id && i.Status != InvoiceStatus.Draft && i.Status != InvoiceStatus.ProForma && i.Status != InvoiceStatus.Cancelled)
                    .Include(i => i.Items)
                    .Include(i => i.Payments)
                    .ToListAsync(cancellationToken);

                var currentBalance = outstandingInvoices.Sum(i => i.BalanceDue);
                var newInvoiceTotal = request.Items.Sum(item =>
                    ((item.Quantity * item.UnitPrice) - item.Discount) * (item.ApplyVat ? 1.18m : 1m)
                );

                if (currentBalance + newInvoiceTotal > client.MaxCreditLimit.Value)
                {
                    throw new InvalidOperationException($"CREDIT HOLD: Client '{client.Name}' credit limit is {client.MaxCreditLimit:N2}. Outstanding balance is {currentBalance:N2}. This invoice ({newInvoiceTotal:N2}) exceeds their allowed limit.");
                }
            }
        }

        // 3. Create Entity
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
            Status = request.DocumentType == DocumentType.ProForma ? InvoiceStatus.ProForma : InvoiceStatus.Sent, // Simplifying for demo
            IssueDate = DateTime.UtcNow,
            DueDate = DateTime.UtcNow.AddDays(14), // Standard 14-day terms
            Notes = request.Notes,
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
                IsDiscountPercentage = item.IsDiscountPercentage
            });
        }

        _context.Invoices.Add(invoice);

        // 4. Audit Log
        _context.SecurityAuditLogs.Add(new SecurityAuditLog
        {
            ActorUserId = actor.Id,
            ActorName = actor.FullName ?? "Unknown",
            ActorEmployeeCode = actor.EmployeeCode ?? "SYS",
            Action = "INVOICE_GENERATED",
            Category = "FINANCE",
            Resource = "Invoice",
            ResourceId = invoice.Id.ToString(),
            BusinessUnitId = bu.Id,
            BusinessUnitName = bu.Name,
            IsSuccess = true,
            IpAddress = "127.0.0.1" // Pass from request in real app
        });

        await _context.SaveChangesAsync(cancellationToken);

        return invoice.Id;
    }
}
