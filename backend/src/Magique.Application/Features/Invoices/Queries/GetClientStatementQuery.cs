using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Invoices.DTOs;

namespace Magique.Application.Features.Invoices.Queries;

public record StatementLineItemDto(
    DateTime Date,
    string TransactionType, // "INVOICE" or "PAYMENT"
    string DocumentNumber,
    string Description,
    decimal Debit,  // Invoiced amount
    decimal Credit, // Paid amount
    decimal RunningBalance
);

public record ClientStatementDto(
    ClientProfileDto Client,
    DateTime StartDate,
    DateTime EndDate,
    decimal OpeningBalance,
    decimal TotalInvoiced,
    decimal TotalPaid,
    decimal ClosingBalance,
    List<StatementLineItemDto> LedgerEntries
);

public record GetClientStatementQuery(
    Guid ClientId,
    DateTime StartDate,
    DateTime EndDate,
    Guid ActorUserId
) : IRequest<ClientStatementDto>;

public class GetClientStatementQueryHandler : IRequestHandler<GetClientStatementQuery, ClientStatementDto>
{
    private readonly IMagiqueDbContext _context;

    public GetClientStatementQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<ClientStatementDto> Handle(GetClientStatementQuery request, CancellationToken cancellationToken)
    {
        var client = await _context.ClientProfiles.FirstOrDefaultAsync(c => c.Id == request.ClientId, cancellationToken);
        if (client == null) throw new Exception("Client profile not found.");

        var clientDto = new ClientProfileDto(
            Id: client.Id,
            Name: client.Name,
            TinNumber: client.TinNumber,
            VrnNumber: client.VrnNumber,
            BillingAddress: client.BillingAddress,
            ContactPerson: client.ContactPerson,
            Email: client.Email,
            Phone: client.Phone
        );

        // Fetch all commercial invoices for this client (exclude cancelled, draft, pro-forma, quotation, delivery note)
        var invoices = await _context.Invoices
            .Where(i => i.ClientProfileId == request.ClientId
                && !i.IsDeleted
                && i.Status != Magique.Domain.Enums.InvoiceStatus.Cancelled
                && i.Status != Magique.Domain.Enums.InvoiceStatus.Draft
                && i.Status != Magique.Domain.Enums.InvoiceStatus.ProForma
                && i.DocumentType != Magique.Domain.Enums.DocumentType.ProForma
                && i.DocumentType != Magique.Domain.Enums.DocumentType.Quotation
                && i.DocumentType != Magique.Domain.Enums.DocumentType.DeliveryNote)
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .AsNoTracking()
            .ToListAsync(cancellationToken);

        // Sort all transactions chronologically
        var entries = new List<(DateTime Date, string Type, string DocNum, string Desc, decimal Amount)>();

        foreach (var inv in invoices)
        {
            if (inv.DocumentType == Magique.Domain.Enums.DocumentType.CreditNote)
            {
                entries.Add((inv.IssueDate, "CREDIT", inv.InvoiceNumber, $"Credit Note {inv.InvoiceNumber}", inv.GrandTotal));
            }
            else
            {
                entries.Add((inv.IssueDate, "INVOICE", inv.InvoiceNumber, $"Tax Invoice {inv.InvoiceNumber}", inv.GrandTotal));
            }

            foreach (var pay in inv.Payments.Where(p => !p.IsVoided))
            {
                entries.Add((pay.PaymentDate, "PAYMENT", inv.InvoiceNumber, $"Payment via {pay.PaymentMethod} ({pay.ReferenceNote ?? "N/A"})", pay.Amount));
            }
        }

        var sortedEntries = entries.OrderBy(e => e.Date).ToList();

        // Calculate opening balance before StartDate
        decimal runningBalance = 0m;
        decimal openingBalance = 0m;

        var ledgerList = new List<StatementLineItemDto>();
        decimal totalInvoiced = 0m;
        decimal totalPaid = 0m;

        foreach (var entry in sortedEntries)
        {
            decimal debit = entry.Type == "INVOICE" ? entry.Amount : 0m;
            decimal credit = (entry.Type == "PAYMENT" || entry.Type == "CREDIT") ? entry.Amount : 0m;

            if (entry.Date < request.StartDate)
            {
                openingBalance += (debit - credit);
                runningBalance = openingBalance;
            }
            else if (entry.Date <= request.EndDate)
            {
                runningBalance += (debit - credit);
                totalInvoiced += debit;
                totalPaid += credit;

                ledgerList.Add(new StatementLineItemDto(
                    Date: entry.Date,
                    TransactionType: entry.Type,
                    DocumentNumber: entry.DocNum,
                    Description: entry.Desc,
                    Debit: debit,
                    Credit: credit,
                    RunningBalance: runningBalance
                ));
            }
        }

        return new ClientStatementDto(
            Client: clientDto,
            StartDate: request.StartDate,
            EndDate: request.EndDate,
            OpeningBalance: openingBalance,
            TotalInvoiced: totalInvoiced,
            TotalPaid: totalPaid,
            ClosingBalance: runningBalance,
            LedgerEntries: ledgerList
        );
    }
}
