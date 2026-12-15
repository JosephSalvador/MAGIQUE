using MediatR;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Invoices.Queries;

public record ArAgingLineDto(
    Guid InvoiceId,
    string InvoiceNumber,
    string ClientName,
    DateTime IssueDate,
    DateTime DueDate,
    int DaysOverdue,
    string Bucket,
    decimal GrandTotal,
    decimal AmountPaid,
    decimal BalanceDue,
    string CurrencyCode
);

public record ArAgingReportDto(
    decimal CurrentTzs,
    decimal Days1To30Tzs,
    decimal Days31To60Tzs,
    decimal Days61To90Tzs,
    decimal Days90PlusTzs,
    decimal TotalOutstandingTzs,
    List<ArAgingLineDto> Lines
);

public record GetArAgingQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<ArAgingReportDto>;

public class GetArAgingQueryHandler : IRequestHandler<GetArAgingQuery, ArAgingReportDto>
{
    private readonly IMagiqueDbContext _context;

    public GetArAgingQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<ArAgingReportDto> Handle(GetArAgingQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        var effectiveBuId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;

        var query = _context.Invoices
            .AsNoTracking()
            .Include(i => i.ClientProfile)
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .Where(i => !i.IsDeleted &&
                        i.DocumentType == DocumentType.TaxInvoice &&
                        i.Status != InvoiceStatus.Draft &&
                        i.Status != InvoiceStatus.Cancelled &&
                        i.Status != InvoiceStatus.Paid);

        if (effectiveBuId.HasValue)
        {
            query = query.Where(i => i.BusinessUnitId == effectiveBuId.Value);
        }

        var invoices = await query.OrderBy(i => i.DueDate).ToListAsync(cancellationToken);
        var today = DateTime.UtcNow.Date;

        decimal current = 0, d1_30 = 0, d31_60 = 0, d61_90 = 0, d90Plus = 0;
        var lines = new List<ArAgingLineDto>();

        foreach (var inv in invoices)
        {
            var balance = inv.BalanceDue;
            if (balance <= 0) continue;

            var rate = inv.ExchangeRate > 0 ? inv.ExchangeRate : 1m;
            var balanceTzs = Math.Round(balance * rate, 2, MidpointRounding.AwayFromZero);
            var daysOverdue = Math.Max(0, (int)(today - inv.DueDate.Date).TotalDays);

            string bucket;
            if (daysOverdue == 0)
            {
                bucket = "Current";
                current += balanceTzs;
            }
            else if (daysOverdue <= 30)
            {
                bucket = "1-30 Days";
                d1_30 += balanceTzs;
            }
            else if (daysOverdue <= 60)
            {
                bucket = "31-60 Days";
                d31_60 += balanceTzs;
            }
            else if (daysOverdue <= 90)
            {
                bucket = "61-90 Days";
                d61_90 += balanceTzs;
            }
            else
            {
                bucket = "90+ Days";
                d90Plus += balanceTzs;
            }

            lines.Add(new ArAgingLineDto(
                inv.Id,
                inv.InvoiceNumber,
                inv.ClientProfile?.Name ?? inv.WalkInClientName ?? "Walk-in Client",
                inv.IssueDate,
                inv.DueDate,
                daysOverdue,
                bucket,
                inv.GrandTotal,
                inv.AmountPaid,
                balance,
                inv.CurrencyCode));
        }

        return new ArAgingReportDto(
            current,
            d1_30,
            d31_60,
            d61_90,
            d90Plus,
            current + d1_30 + d31_60 + d61_90 + d90Plus,
            lines);
    }
}
