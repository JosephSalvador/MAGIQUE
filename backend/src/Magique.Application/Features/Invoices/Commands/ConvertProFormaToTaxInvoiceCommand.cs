using MediatR;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Invoices.Commands;

public record ConvertProFormaToTaxInvoiceCommand(Guid InvoiceId, Guid ActorUserId) : IRequest<string>;

public class ConvertProFormaToTaxInvoiceCommandHandler : IRequestHandler<ConvertProFormaToTaxInvoiceCommand, string>
{
    private readonly IMagiqueDbContext _context;
    private readonly IInvoiceSequenceGenerator _sequenceGenerator;

    public ConvertProFormaToTaxInvoiceCommandHandler(IMagiqueDbContext context, IInvoiceSequenceGenerator sequenceGenerator)
    {
        _context = context;
        _sequenceGenerator = sequenceGenerator;
    }

    public async Task<string> Handle(ConvertProFormaToTaxInvoiceCommand request, CancellationToken cancellationToken)
    {
        var invoice = await _context.Invoices.FirstOrDefaultAsync(i => i.Id == request.InvoiceId, cancellationToken);
        if (invoice == null) throw new Exception("Invoice not found.");

        if (invoice.DocumentType != DocumentType.ProForma)
        {
            throw new InvalidOperationException("Only Pro-Forma invoices can be converted to Tax Invoices.");
        }

        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken);
        if (actor == null) throw new Exception("User not found.");

        if (actor.Scope == UserScope.BusinessUnit && actor.BusinessUnitId != invoice.BusinessUnitId)
        {
            throw new UnauthorizedAccessException("You are not authorized to modify invoices for this Business Unit.");
        }

        var bu = await _context.BusinessUnits.FindAsync(new object[] { invoice.BusinessUnitId }, cancellationToken);

        // Generate new sequence for Tax Invoice
        var newNumber = await _sequenceGenerator.GenerateNextSequenceAsync(bu!.Id, bu.Code.Substring(0, 3).ToUpper(), DocumentType.TaxInvoice, cancellationToken);

        invoice.DocumentType = DocumentType.TaxInvoice;
        invoice.InvoiceNumber = newNumber; // Takes on the new official number
        invoice.Status = InvoiceStatus.Sent;
        invoice.IssueDate = DateTime.UtcNow; // Reset dates
        invoice.DueDate = DateTime.UtcNow.AddDays(14);
        invoice.UpdatedAt = DateTime.UtcNow;

        _context.SecurityAuditLogs.Add(new SecurityAuditLog
        {
            ActorUserId = actor.Id,
            ActorName = actor.FullName ?? "Unknown",
            ActorEmployeeCode = actor.EmployeeCode ?? "SYS",
            Action = "PROFORMA_CONVERTED",
            Category = "FINANCE",
            Resource = "Invoice",
            ResourceId = invoice.Id.ToString(),
            BusinessUnitId = invoice.BusinessUnitId,
            BusinessUnitName = bu.Name,
            IsSuccess = true,
            IpAddress = "127.0.0.1"
        });

        await _context.SaveChangesAsync(cancellationToken);

        return newNumber;
    }
}
