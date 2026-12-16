using MediatR;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Finance.Queries;

// ── Balance Sheet ──────────────────────────────────────────────────────────────

public record BalanceSheetDto(
    decimal TotalAssetsTzs,
    decimal TotalLiabilitiesTzs,
    decimal TotalEquityAndNetProfitTzs,
    decimal CurrentPeriodNetProfitTzs,
    bool IsBalanced,
    List<TrialBalanceRowDto> AssetLines,
    List<TrialBalanceRowDto> LiabilityLines,
    List<TrialBalanceRowDto> EquityLines
);

public record GetBalanceSheetQuery(Guid ActorUserId, Guid? BusinessUnitId = null, DateTime? AsOfDate = null) : IRequest<BalanceSheetDto>;

public class GetBalanceSheetQueryHandler : IRequestHandler<GetBalanceSheetQuery, BalanceSheetDto>
{
    private readonly IMediator _mediator;
    public GetBalanceSheetQueryHandler(IMediator mediator) => _mediator = mediator;

    public async Task<BalanceSheetDto> Handle(GetBalanceSheetQuery request, CancellationToken cancellationToken)
    {
        var tb = await _mediator.Send(new GetTrialBalanceQuery(request.ActorUserId, request.BusinessUnitId, request.AsOfDate), cancellationToken);
        var assets = tb.Rows.Where(r => r.Category == AccountCategory.Asset).ToList();
        var liabilities = tb.Rows.Where(r => r.Category == AccountCategory.Liability).ToList();
        var equity = tb.Rows.Where(r => r.Category == AccountCategory.Equity).ToList();

        // Contra-asset accounts like 1410 (Accumulated Depreciation) have Credit normal balance,
        // so on the Asset side they reduce Total Assets (Debit - Credit).
        var totalAssets = assets.Sum(a => a.TotalDebitTzs - a.TotalCreditTzs);
        var totalLiab = liabilities.Sum(l => l.TotalCreditTzs - l.TotalDebitTzs);
        var rev = tb.Rows.Where(r => r.Category == AccountCategory.Revenue).Sum(r => r.NetBalanceTzs);
        var exp = tb.Rows.Where(r => r.Category == AccountCategory.Expense).Sum(r => r.NetBalanceTzs);
        var netProfit = rev - exp;
        var totalEq = equity.Sum(e => e.TotalCreditTzs - e.TotalDebitTzs) + netProfit;

        return new BalanceSheetDto(
            totalAssets,
            totalLiab,
            totalEq,
            netProfit,
            Math.Abs(totalAssets - (totalLiab + totalEq)) < 0.01m,
            assets,
            liabilities,
            equity);
    }
}

// ── Cash Flow Statement & 7/30/90-Day Forecast ─────────────────────────────────

public record CashFlowForecastDto(
    decimal CurrentTotalCashTzs,
    decimal ExpectedArInflow30DaysTzs,
    decimal ExpectedApOutflow30DaysTzs,
    decimal ProjectedNetCash30DaysTzs,
    decimal OperatingCashInflowsTzs,
    decimal OperatingCashOutflowsTzs,
    List<FinancialAccount> Accounts
);

public record GetCashFlowReportQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<CashFlowForecastDto>;

public class GetCashFlowReportQueryHandler : IRequestHandler<GetCashFlowReportQuery, CashFlowForecastDto>
{
    private readonly IMagiqueDbContext _context;
    public GetCashFlowReportQueryHandler(IMagiqueDbContext context) => _context = context;

    public async Task<CashFlowForecastDto> Handle(GetCashFlowReportQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;

        var accQ = _context.FinancialAccounts.AsNoTracking().Where(f => f.IsActive);
        var invQ = _context.Invoices.AsNoTracking().Include(i => i.Items).Include(i => i.Payments)
            .Where(i => !i.IsDeleted && i.DocumentType == DocumentType.TaxInvoice && i.Status != InvoiceStatus.Draft && i.Status != InvoiceStatus.Cancelled);
        var billQ = _context.VendorBills.AsNoTracking()
            .Where(b => b.Status != VendorBillStatus.Draft && b.Status != VendorBillStatus.Cancelled);
        var payQ = _context.PaymentRecords.AsNoTracking().Where(p => !p.IsVoided);
        var vPayQ = _context.VendorPayments.AsNoTracking().AsQueryable();

        if (buId.HasValue)
        {
            accQ = accQ.Where(f => f.BusinessUnitId == buId.Value);
            invQ = invQ.Where(i => i.BusinessUnitId == buId.Value);
            billQ = billQ.Where(b => b.BusinessUnitId == buId.Value);
            payQ = payQ.Where(p => p.BusinessUnitId == buId.Value);
            vPayQ = vPayQ.Where(p => p.BusinessUnitId == buId.Value);
        }

        var accounts = await accQ.OrderBy(f => f.Name).ToListAsync(cancellationToken);
        var currentCash = accounts.Sum(a => a.CurrentBalanceTzs);

        var horizon = DateTime.UtcNow.AddDays(30);
        var invoices = await invQ.Where(i => i.Status != InvoiceStatus.Paid && i.DueDate <= horizon).ToListAsync(cancellationToken);
        var arInflow = invoices.Sum(i => i.BalanceDue * (i.ExchangeRate > 0 ? i.ExchangeRate : 1m));

        var bills = await billQ.Where(b => b.Status != VendorBillStatus.Paid && b.DueDate <= horizon).ToListAsync(cancellationToken);
        var apOutflow = bills.Sum(b => b.BalanceDueTzs);

        var totalIn = await payQ.SumAsync(p => p.Amount - p.WithholdingTaxTzs, cancellationToken);
        var totalOut = await vPayQ.SumAsync(p => p.AmountTzs, cancellationToken);

        return new CashFlowForecastDto(
            currentCash,
            arInflow,
            apOutflow,
            currentCash + arInflow - apOutflow,
            totalIn,
            totalOut,
            accounts);
    }
}

// ── Budget vs. Actual Variance ─────────────────────────────────────────────────

public record BudgetVarianceRowDto(
    string AccountCode,
    string AccountName,
    decimal BudgetLimitTzs,
    decimal ActualSpendTzs,
    decimal VarianceTzs,
    decimal UtilizationPercent
);

public record GetBudgetVarianceQuery(Guid ActorUserId, Guid? BusinessUnitId = null, int? FiscalYear = null) : IRequest<List<BudgetVarianceRowDto>>;

public class GetBudgetVarianceQueryHandler : IRequestHandler<GetBudgetVarianceQuery, List<BudgetVarianceRowDto>>
{
    private readonly IMagiqueDbContext _context;
    public GetBudgetVarianceQueryHandler(IMagiqueDbContext context) => _context = context;

    public async Task<List<BudgetVarianceRowDto>> Handle(GetBudgetVarianceQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;
        var year = request.FiscalYear ?? DateTime.UtcNow.Year;

        var bq = _context.Budgets.AsNoTracking().Include(b => b.Lines).ThenInclude(l => l.ChartOfAccount).Where(b => b.FiscalYear == year);
        var lq = _context.JournalLines.AsNoTracking().Include(l => l.JournalEntry)
            .Where(l => l.JournalEntry != null && l.JournalEntry.Status == JournalEntryStatus.Posted && l.JournalEntry.EntryDate.Year == year);

        if (buId.HasValue)
        {
            bq = bq.Where(b => b.BusinessUnitId == buId.Value);
            lq = lq.Where(l => l.JournalEntry!.BusinessUnitId == buId.Value);
        }

        var budgets = await bq.ToListAsync(cancellationToken);
        var actuals = await lq.GroupBy(l => l.ChartOfAccountId)
            .Select(g => new { AccountId = g.Key, Spend = g.Sum(x => x.DebitTzs - x.CreditTzs) })
            .ToDictionaryAsync(x => x.AccountId, cancellationToken);

        var result = new List<BudgetVarianceRowDto>();
        foreach (var line in budgets.SelectMany(b => b.Lines))
        {
            actuals.TryGetValue(line.ChartOfAccountId, out var act);
            var spend = Math.Max(0m, act?.Spend ?? 0m);
            var variance = line.AnnualLimitTzs - spend;
            var pct = line.AnnualLimitTzs > 0 ? Math.Round((spend / line.AnnualLimitTzs) * 100m, 2) : 0m;
            result.Add(new BudgetVarianceRowDto(
                line.ChartOfAccount?.AccountCode ?? "",
                line.ChartOfAccount?.Name ?? "Account",
                line.AnnualLimitTzs,
                spend,
                variance,
                pct));
        }

        return result;
    }
}

// ── Full VAT Return (Output - Input) & WHT Schedule ────────────────────────────

public record FullVatReturnDto(
    decimal OutputVatTzs,
    decimal CreditNoteVatTzs,
    decimal InputVatClaimableTzs,
    decimal NetVatPayableTzs
);

public record GetFullVatReturnQuery(Guid ActorUserId, Guid? BusinessUnitId = null, int? Year = null, int? Month = null) : IRequest<FullVatReturnDto>;

public class GetFullVatReturnQueryHandler : IRequestHandler<GetFullVatReturnQuery, FullVatReturnDto>
{
    private readonly IMediator _mediator;
    private readonly IMagiqueDbContext _context;

    public GetFullVatReturnQueryHandler(IMediator mediator, IMagiqueDbContext context)
    {
        _mediator = mediator;
        _context = context;
    }

    public async Task<FullVatReturnDto> Handle(GetFullVatReturnQuery request, CancellationToken cancellationToken)
    {
        var vat = await _mediator.Send(new GetVatSummaryQuery(request.ActorUserId, request.BusinessUnitId, request.Year, request.Month), cancellationToken);
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;
        var now = DateTime.UtcNow;
        var y = request.Year ?? now.Year;
        var m = request.Month ?? now.Month;

        var billQ = _context.VendorBills.AsNoTracking()
            .Where(b => b.Status != VendorBillStatus.Draft && b.Status != VendorBillStatus.Cancelled && b.IssueDate.Year == y && b.IssueDate.Month == m);
        if (buId.HasValue) billQ = billQ.Where(b => b.BusinessUnitId == buId.Value);

        var inputVat = await billQ.SumAsync(b => b.InputVatTzs, cancellationToken);
        var net = vat.NetVatPayableTzs - inputVat;

        return new FullVatReturnDto(vat.OutputVatTzs, vat.CreditNoteVatTzs, inputVat, net);
    }
}

public record VendorBillSummaryDto(
    Guid Id,
    string BillNumber,
    string VendorName,
    DateTime IssueDate,
    DateTime DueDate,
    VendorBillStatus Status,
    decimal SubtotalTzs,
    decimal InputVatTzs,
    decimal WhtTzs,
    decimal GrandTotalTzs,
    decimal AmountPaidTzs,
    decimal BalanceDueTzs
);

public record GetVendorBillsQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<VendorBillSummaryDto>>;

public class GetVendorBillsQueryHandler : IRequestHandler<GetVendorBillsQuery, List<VendorBillSummaryDto>>
{
    private readonly IMagiqueDbContext _context;
    public GetVendorBillsQueryHandler(IMagiqueDbContext context) => _context = context;

    public async Task<List<VendorBillSummaryDto>> Handle(GetVendorBillsQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;

        var q = _context.VendorBills.AsNoTracking().Include(b => b.Vendor).AsQueryable();
        if (buId.HasValue) q = q.Where(b => b.BusinessUnitId == buId.Value);

        var bills = await q.OrderByDescending(b => b.IssueDate).Take(150).ToListAsync(cancellationToken);
        return bills.Select(b => new VendorBillSummaryDto(
            b.Id, b.BillNumber, b.Vendor?.Name ?? "Supplier", b.IssueDate, b.DueDate, b.Status,
            b.SubtotalTzs, b.InputVatTzs, b.WhtTzs, b.GrandTotalTzs, b.AmountPaidTzs, b.BalanceDueTzs)).ToList();
    }
}

public record GetPayrollRunsQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<PayrollRun>>;

public class GetPayrollRunsQueryHandler : IRequestHandler<GetPayrollRunsQuery, List<PayrollRun>>
{
    private readonly IMagiqueDbContext _context;
    public GetPayrollRunsQueryHandler(IMagiqueDbContext context) => _context = context;

    public async Task<List<PayrollRun>> Handle(GetPayrollRunsQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;

        var q = _context.PayrollRuns.AsNoTracking().Include(r => r.Payslips).AsQueryable();
        if (buId.HasValue) q = q.Where(r => r.BusinessUnitId == buId.Value);
        return await q.OrderByDescending(r => r.Year).ThenByDescending(r => r.Month).Take(24).ToListAsync(cancellationToken);
    }
}

public record GetBankReconciliationsQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<BankReconciliation>>;

public class GetBankReconciliationsQueryHandler : IRequestHandler<GetBankReconciliationsQuery, List<BankReconciliation>>
{
    private readonly IMagiqueDbContext _context;
    public GetBankReconciliationsQueryHandler(IMagiqueDbContext context) => _context = context;

    public async Task<List<BankReconciliation>> Handle(GetBankReconciliationsQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;

        var q = _context.BankReconciliations.AsNoTracking().Include(r => r.Lines).AsQueryable();
        if (buId.HasValue) q = q.Where(r => r.BusinessUnitId == buId.Value);
        return await q.OrderByDescending(r => r.StatementDate).Take(50).ToListAsync(cancellationToken);
    }
}
