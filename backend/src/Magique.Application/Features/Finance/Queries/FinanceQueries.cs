using MediatR;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Finance.Queries;

public record FinanceRequestDto(
    Guid Id,
    string RequestNumber,
    FinanceRequestType RequestType,
    FinanceRequestStatus Status,
    Guid BusinessUnitId,
    string DepartmentName,
    Guid RequesterUserId,
    string RequesterName,
    string Title,
    string PlainCategory,
    string? Description,
    string? PayeeName,
    decimal AmountTzs,
    string CurrencyCode,
    string? AttachmentUrl,
    bool RequiresFinalApproval,
    string? PaymentMethod,
    string? PaymentReference,
    string? RejectionReason,
    DateTime? ImprestDueDate,
    decimal RetiredAmountTzs,
    decimal ReturnedCashTzs,
    DateTime CreatedAt
);

public record GetFinanceRequestsQuery(
    Guid ActorUserId,
    Guid? BusinessUnitId = null,
    FinanceRequestStatus? Status = null,
    bool OwnOnly = false
) : IRequest<List<FinanceRequestDto>>;

public class GetFinanceRequestsQueryHandler : IRequestHandler<GetFinanceRequestsQuery, List<FinanceRequestDto>>
{
    private readonly IMagiqueDbContext _context;

    public GetFinanceRequestsQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<List<FinanceRequestDto>> Handle(GetFinanceRequestsQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        var query = _context.FinanceRequests.AsNoTracking().AsQueryable();

        if (request.OwnOnly || actor.Role == UserRole.EmployeeRequester ||
            (!RolePermissionMatrix.HasPermission(actor.Role, actor.AccountStatus, Domain.Constants.Permissions.FinanceRequestVerify) &&
             !RolePermissionMatrix.HasPermission(actor.Role, actor.AccountStatus, Domain.Constants.Permissions.FinanceRequestApproveFinal) &&
             !RolePermissionMatrix.HasPermission(actor.Role, actor.AccountStatus, Domain.Constants.Permissions.FinanceRequestApproveDept)))
        {
            query = query.Where(r => r.RequesterUserId == actor.Id);
        }
        else if (actor.Role == UserRole.DepartmentHead && actor.DepartmentId.HasValue)
        {
            query = query.Where(r => r.DepartmentId == actor.DepartmentId || r.RequesterUserId == actor.Id);
        }

        var effectiveBuId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;
        if (effectiveBuId.HasValue)
            query = query.Where(r => r.BusinessUnitId == effectiveBuId.Value);

        if (request.Status.HasValue)
            query = query.Where(r => r.Status == request.Status.Value);

        return await query
            .OrderByDescending(r => r.CreatedAt)
            .Take(200)
            .Select(r => new FinanceRequestDto(
                r.Id, r.RequestNumber, r.RequestType, r.Status, r.BusinessUnitId, r.DepartmentName,
                r.RequesterUserId, r.RequesterName, r.Title, r.PlainCategory, r.Description, r.PayeeName,
                r.AmountTzs, r.CurrencyCode, r.AttachmentUrl, r.RequiresFinalApproval,
                r.PaymentMethod, r.PaymentReference, r.RejectionReason,
                r.ImprestDueDate, r.RetiredAmountTzs, r.ReturnedCashTzs, r.CreatedAt))
            .ToListAsync(cancellationToken);
    }
}

public record TrialBalanceRowDto(
    Guid AccountId,
    string AccountCode,
    string AccountName,
    string? PlainLabel,
    AccountCategory Category,
    decimal TotalDebitTzs,
    decimal TotalCreditTzs,
    decimal NetBalanceTzs
);

public record TrialBalanceReportDto(
    decimal TotalDebitsTzs,
    decimal TotalCreditsTzs,
    bool IsBalanced,
    List<TrialBalanceRowDto> Rows
);

public record GetTrialBalanceQuery(Guid ActorUserId, Guid? BusinessUnitId = null, DateTime? AsOfDate = null) : IRequest<TrialBalanceReportDto>;

public class GetTrialBalanceQueryHandler : IRequestHandler<GetTrialBalanceQuery, TrialBalanceReportDto>
{
    private readonly IMagiqueDbContext _context;

    public GetTrialBalanceQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<TrialBalanceReportDto> Handle(GetTrialBalanceQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        var effectiveBuId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;

        var coaQuery = _context.ChartOfAccounts.AsNoTracking().AsQueryable();
        var lineQuery = _context.JournalLines.AsNoTracking()
            .Include(l => l.JournalEntry)
            .Where(l => l.JournalEntry != null && l.JournalEntry.Status == JournalEntryStatus.Posted);

        if (effectiveBuId.HasValue)
        {
            coaQuery = coaQuery.Where(c => c.BusinessUnitId == effectiveBuId.Value);
            lineQuery = lineQuery.Where(l => l.JournalEntry!.BusinessUnitId == effectiveBuId.Value);
        }

        if (request.AsOfDate.HasValue)
        {
            lineQuery = lineQuery.Where(l => l.JournalEntry!.EntryDate <= request.AsOfDate.Value);
        }

        var accounts = await coaQuery.OrderBy(c => c.AccountCode).ToListAsync(cancellationToken);
        var sums = await lineQuery
            .GroupBy(l => l.ChartOfAccountId)
            .Select(g => new { AccountId = g.Key, Debits = g.Sum(x => x.DebitTzs), Credits = g.Sum(x => x.CreditTzs) })
            .ToDictionaryAsync(x => x.AccountId, cancellationToken);

        var rows = new List<TrialBalanceRowDto>();
        foreach (var acc in accounts)
        {
            sums.TryGetValue(acc.Id, out var s);
            var d = s?.Debits ?? 0m;
            var c = s?.Credits ?? 0m;
            if (d == 0 && c == 0) continue;
            var net = acc.NormalBalance == NormalBalance.Debit ? (d - c) : (c - d);
            rows.Add(new TrialBalanceRowDto(acc.Id, acc.AccountCode, acc.Name, acc.PlainLabel, acc.Category, d, c, net));
        }

        var totalD = rows.Sum(r => r.TotalDebitTzs);
        var totalC = rows.Sum(r => r.TotalCreditTzs);
        return new TrialBalanceReportDto(totalD, totalC, Math.Abs(totalD - totalC) < 0.01m, rows);
    }
}

public record ProfitAndLossDto(
    decimal TotalRevenueTzs,
    decimal TotalExpensesTzs,
    decimal NetProfitTzs,
    List<TrialBalanceRowDto> RevenueLines,
    List<TrialBalanceRowDto> ExpenseLines
);

public record GetProfitAndLossQuery(Guid ActorUserId, Guid? BusinessUnitId = null, DateTime? StartDate = null, DateTime? EndDate = null) : IRequest<ProfitAndLossDto>;

public class GetProfitAndLossQueryHandler : IRequestHandler<GetProfitAndLossQuery, ProfitAndLossDto>
{
    private readonly IMediator _mediator;

    public GetProfitAndLossQueryHandler(IMediator mediator)
    {
        _mediator = mediator;
    }

    public async Task<ProfitAndLossDto> Handle(GetProfitAndLossQuery request, CancellationToken cancellationToken)
    {
        var tb = await _mediator.Send(new GetTrialBalanceQuery(request.ActorUserId, request.BusinessUnitId, request.EndDate), cancellationToken);
        var rev = tb.Rows.Where(r => r.Category == AccountCategory.Revenue).ToList();
        var exp = tb.Rows.Where(r => r.Category == AccountCategory.Expense).ToList();
        var totalRev = rev.Sum(r => r.NetBalanceTzs);
        var totalExp = exp.Sum(r => r.NetBalanceTzs);
        return new ProfitAndLossDto(totalRev, totalExp, totalRev - totalExp, rev, exp);
    }
}

public record VatSummaryDto(
    decimal OutputVatTzs,
    decimal CreditNoteVatTzs,
    decimal NetVatPayableTzs,
    int TaxInvoiceCount,
    int CreditNoteCount
);

public record GetVatSummaryQuery(Guid ActorUserId, Guid? BusinessUnitId = null, int? Year = null, int? Month = null) : IRequest<VatSummaryDto>;

public class GetVatSummaryQueryHandler : IRequestHandler<GetVatSummaryQuery, VatSummaryDto>
{
    private readonly IMagiqueDbContext _context;

    public GetVatSummaryQueryHandler(IMagiqueDbContext context)
    {
        _context = context;
    }

    public async Task<VatSummaryDto> Handle(GetVatSummaryQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        var effectiveBuId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;
        var now = DateTime.UtcNow;
        var year = request.Year ?? now.Year;
        var month = request.Month ?? now.Month;

        var query = _context.Invoices
            .AsNoTracking()
            .Where(i => !i.IsDeleted &&
                        i.Status != InvoiceStatus.Draft &&
                        i.Status != InvoiceStatus.Cancelled &&
                        i.IssueDate.Year == year &&
                        i.IssueDate.Month == month);

        if (effectiveBuId.HasValue)
            query = query.Where(i => i.BusinessUnitId == effectiveBuId.Value);

        var docs = await query.ToListAsync(cancellationToken);
        var taxInvs = docs.Where(d => d.DocumentType == DocumentType.TaxInvoice).ToList();
        var creditNotes = docs.Where(d => d.DocumentType == DocumentType.CreditNote).ToList();

        var outVat = taxInvs.Sum(i => i.PersistedVat * (i.ExchangeRate > 0 ? i.ExchangeRate : 1m));
        var cnVat = creditNotes.Sum(i => i.PersistedVat * (i.ExchangeRate > 0 ? i.ExchangeRate : 1m));

        return new VatSummaryDto(outVat, cnVat, outVat - cnVat, taxInvs.Count, creditNotes.Count);
    }
}

public record GetChartOfAccountsQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<ChartOfAccount>>;
public class GetChartOfAccountsQueryHandler : IRequestHandler<GetChartOfAccountsQuery, List<ChartOfAccount>>
{
    private readonly IMagiqueDbContext _context;
    public GetChartOfAccountsQueryHandler(IMagiqueDbContext context) => _context = context;
    public async Task<List<ChartOfAccount>> Handle(GetChartOfAccountsQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;
        var q = _context.ChartOfAccounts.AsNoTracking().Where(c => c.IsActive);
        if (buId.HasValue) q = q.Where(c => c.BusinessUnitId == buId.Value);
        return await q.OrderBy(c => c.AccountCode).ToListAsync(cancellationToken);
    }
}

public record GetFinancialAccountsQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<FinancialAccount>>;
public class GetFinancialAccountsQueryHandler : IRequestHandler<GetFinancialAccountsQuery, List<FinancialAccount>>
{
    private readonly IMagiqueDbContext _context;
    public GetFinancialAccountsQueryHandler(IMagiqueDbContext context) => _context = context;
    public async Task<List<FinancialAccount>> Handle(GetFinancialAccountsQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;
        var q = _context.FinancialAccounts.AsNoTracking().Where(f => f.IsActive);
        if (buId.HasValue) q = q.Where(f => f.BusinessUnitId == buId.Value);
        return await q.OrderBy(f => f.Name).ToListAsync(cancellationToken);
    }
}

public record GetFiscalPeriodsQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<FiscalPeriod>>;
public class GetFiscalPeriodsQueryHandler : IRequestHandler<GetFiscalPeriodsQuery, List<FiscalPeriod>>
{
    private readonly IMagiqueDbContext _context;
    public GetFiscalPeriodsQueryHandler(IMagiqueDbContext context) => _context = context;
    public async Task<List<FiscalPeriod>> Handle(GetFiscalPeriodsQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;
        var q = _context.FiscalPeriods.AsNoTracking().AsQueryable();
        if (buId.HasValue) q = q.Where(p => p.BusinessUnitId == buId.Value);
        return await q.OrderByDescending(p => p.Year).ThenByDescending(p => p.Month).ToListAsync(cancellationToken);
    }
}

public record JournalEntryDto(
    Guid Id,
    string EntryNumber,
    DateTime EntryDate,
    string SourceType,
    string? ReferenceNumber,
    string Description,
    decimal TotalDebitTzs,
    decimal TotalCreditTzs,
    DateTime CreatedAt
);

public record GetJournalEntriesQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<JournalEntryDto>>;
public class GetJournalEntriesQueryHandler : IRequestHandler<GetJournalEntriesQuery, List<JournalEntryDto>>
{
    private readonly IMagiqueDbContext _context;
    public GetJournalEntriesQueryHandler(IMagiqueDbContext context) => _context = context;
    public async Task<List<JournalEntryDto>> Handle(GetJournalEntriesQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;
        var q = _context.JournalEntries.AsNoTracking().Include(j => j.Lines).AsQueryable();
        if (buId.HasValue) q = q.Where(j => j.BusinessUnitId == buId.Value);
        var items = await q.OrderByDescending(j => j.EntryDate).ThenByDescending(j => j.CreatedAt).Take(150).ToListAsync(cancellationToken);
        return items.Select(j => new JournalEntryDto(
            j.Id, j.EntryNumber, j.EntryDate, j.SourceType, j.ReferenceNumber, j.Description,
            j.Lines.Sum(l => l.DebitTzs), j.Lines.Sum(l => l.CreditTzs), j.CreatedAt)).ToList();
    }
}
