using MediatR;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Finance.Commands;

// ── Chart of Accounts CRUD ─────────────────────────────────────────────────────

public record CreateChartOfAccountCommand(
    Guid BusinessUnitId,
    string AccountCode,
    string Name,
    AccountCategory Category,
    NormalBalance NormalBalance,
    string? PlainLabel = null,
    Guid? ParentAccountId = null
) : IRequest<Guid>;

public class CreateChartOfAccountCommandHandler : IRequestHandler<CreateChartOfAccountCommand, Guid>
{
    private readonly IMagiqueDbContext _context;

    public CreateChartOfAccountCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<Guid> Handle(CreateChartOfAccountCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.AccountCode) || string.IsNullOrWhiteSpace(request.Name))
            throw new ArgumentException("Account code and name are required.");

        var code = request.AccountCode.Trim();
        var exists = await _context.ChartOfAccounts.AnyAsync(
            c => c.BusinessUnitId == request.BusinessUnitId && c.AccountCode == code, cancellationToken);
        if (exists)
            throw new InvalidOperationException($"Account code '{code}' already exists for this Business Unit.");

        var account = new ChartOfAccount
        {
            BusinessUnitId = request.BusinessUnitId,
            AccountCode = code,
            Name = request.Name.Trim(),
            PlainLabel = string.IsNullOrWhiteSpace(request.PlainLabel) ? null : request.PlainLabel.Trim(),
            Category = request.Category,
            NormalBalance = request.NormalBalance,
            ParentAccountId = request.ParentAccountId,
            IsSystemAccount = false,
            IsActive = true
        };

        _context.ChartOfAccounts.Add(account);
        await _context.SaveChangesAsync(cancellationToken);
        return account.Id;
    }
}

public record UpdateChartOfAccountCommand(
    Guid AccountId,
    string Name,
    string? PlainLabel = null,
    Guid? ParentAccountId = null,
    bool IsActive = true
) : IRequest<bool>;

public class UpdateChartOfAccountCommandHandler : IRequestHandler<UpdateChartOfAccountCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public UpdateChartOfAccountCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(UpdateChartOfAccountCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.Name))
            throw new ArgumentException("Account name is required.");

        var account = await _context.ChartOfAccounts.FirstOrDefaultAsync(c => c.Id == request.AccountId, cancellationToken)
            ?? throw new KeyNotFoundException("Chart of Account not found.");

        if (account.IsSystemAccount && !request.IsActive)
            throw new InvalidOperationException("System Chart of Accounts entries cannot be deactivated.");

        account.Name = request.Name.Trim();
        account.PlainLabel = string.IsNullOrWhiteSpace(request.PlainLabel) ? null : request.PlainLabel.Trim();
        account.ParentAccountId = request.ParentAccountId;
        account.IsActive = request.IsActive;

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record DeactivateChartOfAccountCommand(Guid AccountId) : IRequest<bool>;

public class DeactivateChartOfAccountCommandHandler : IRequestHandler<DeactivateChartOfAccountCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public DeactivateChartOfAccountCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(DeactivateChartOfAccountCommand request, CancellationToken cancellationToken)
    {
        var account = await _context.ChartOfAccounts.FirstOrDefaultAsync(c => c.Id == request.AccountId, cancellationToken)
            ?? throw new KeyNotFoundException("Chart of Account not found.");

        if (account.IsSystemAccount)
            throw new InvalidOperationException("System Chart of Accounts entries cannot be deactivated.");

        var hasJournals = await _context.JournalLines.AnyAsync(l => l.ChartOfAccountId == account.Id, cancellationToken);
        if (hasJournals)
            throw new InvalidOperationException("Cannot deactivate an account that has posted General Ledger entries.");

        account.IsActive = false;
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

// ── Financial Accounts (Treasury) CRUD ─────────────────────────────────────────

public record CreateFinancialAccountCommand(
    Guid BusinessUnitId,
    string Name,
    FinancialAccountType AccountType,
    Guid ChartOfAccountId,
    string? AccountNumber = null,
    string? BankOrProvider = null,
    string CurrencyCode = "TZS"
) : IRequest<Guid>;

public class CreateFinancialAccountCommandHandler : IRequestHandler<CreateFinancialAccountCommand, Guid>
{
    private readonly IMagiqueDbContext _context;

    public CreateFinancialAccountCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<Guid> Handle(CreateFinancialAccountCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.Name))
            throw new ArgumentException("Financial account name is required.");

        var coaExists = await _context.ChartOfAccounts.AnyAsync(
            c => c.Id == request.ChartOfAccountId && c.BusinessUnitId == request.BusinessUnitId, cancellationToken);
        if (!coaExists)
            throw new KeyNotFoundException("Linked Chart of Account not found for this Business Unit.");

        var account = new FinancialAccount
        {
            BusinessUnitId = request.BusinessUnitId,
            Name = request.Name.Trim(),
            AccountType = request.AccountType,
            ChartOfAccountId = request.ChartOfAccountId,
            AccountNumber = string.IsNullOrWhiteSpace(request.AccountNumber) ? null : request.AccountNumber.Trim(),
            BankOrProvider = string.IsNullOrWhiteSpace(request.BankOrProvider) ? null : request.BankOrProvider.Trim(),
            CurrencyCode = string.IsNullOrWhiteSpace(request.CurrencyCode) ? "TZS" : request.CurrencyCode.Trim().ToUpperInvariant(),
            IsActive = true
        };

        _context.FinancialAccounts.Add(account);
        await _context.SaveChangesAsync(cancellationToken);
        return account.Id;
    }
}

public record UpdateFinancialAccountCommand(
    Guid FinancialAccountId,
    string Name,
    string? AccountNumber = null,
    string? BankOrProvider = null,
    bool IsActive = true
) : IRequest<bool>;

public class UpdateFinancialAccountCommandHandler : IRequestHandler<UpdateFinancialAccountCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public UpdateFinancialAccountCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(UpdateFinancialAccountCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.Name))
            throw new ArgumentException("Financial account name is required.");

        var account = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == request.FinancialAccountId, cancellationToken)
            ?? throw new KeyNotFoundException("Financial account not found.");

        if (!request.IsActive && Math.Abs(account.CurrentBalanceTzs) >= 0.01m)
            throw new InvalidOperationException("Cannot deactivate a financial account with a non-zero balance.");

        account.Name = request.Name.Trim();
        account.AccountNumber = string.IsNullOrWhiteSpace(request.AccountNumber) ? null : request.AccountNumber.Trim();
        account.BankOrProvider = string.IsNullOrWhiteSpace(request.BankOrProvider) ? null : request.BankOrProvider.Trim();
        account.IsActive = request.IsActive;

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record DeactivateFinancialAccountCommand(Guid FinancialAccountId) : IRequest<bool>;

public class DeactivateFinancialAccountCommandHandler : IRequestHandler<DeactivateFinancialAccountCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public DeactivateFinancialAccountCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(DeactivateFinancialAccountCommand request, CancellationToken cancellationToken)
    {
        var account = await _context.FinancialAccounts.FirstOrDefaultAsync(f => f.Id == request.FinancialAccountId, cancellationToken)
            ?? throw new KeyNotFoundException("Financial account not found.");

        if (Math.Abs(account.CurrentBalanceTzs) >= 0.01m)
            throw new InvalidOperationException("Cannot deactivate a financial account with a non-zero balance.");

        account.IsActive = false;
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

// ── Missing Read Queries: Cash Transfers, Compensation Profiles, Budgets ───────

public record GetCashTransfersQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<CashTransfer>>;

public class GetCashTransfersQueryHandler : IRequestHandler<GetCashTransfersQuery, List<CashTransfer>>
{
    private readonly IMagiqueDbContext _context;

    public GetCashTransfersQueryHandler(IMagiqueDbContext context) => _context = context;

    public async Task<List<CashTransfer>> Handle(GetCashTransfersQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;

        var q = _context.CashTransfers.AsNoTracking().AsQueryable();
        if (buId.HasValue) q = q.Where(t => t.BusinessUnitId == buId.Value);

        return await q.OrderByDescending(t => t.TransferDate).Take(200).ToListAsync(cancellationToken);
    }
}

public record GetCompensationProfilesQuery(Guid ActorUserId, Guid? BusinessUnitId = null) : IRequest<List<EmployeeCompensationProfile>>;

public class GetCompensationProfilesQueryHandler : IRequestHandler<GetCompensationProfilesQuery, List<EmployeeCompensationProfile>>
{
    private readonly IMagiqueDbContext _context;

    public GetCompensationProfilesQueryHandler(IMagiqueDbContext context) => _context = context;

    public async Task<List<EmployeeCompensationProfile>> Handle(GetCompensationProfilesQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;

        var q = _context.EmployeeCompensationProfiles.AsNoTracking().Where(p => p.IsActive);
        if (buId.HasValue) q = q.Where(p => p.BusinessUnitId == buId.Value);

        return await q.OrderBy(p => p.EmployeeName).ToListAsync(cancellationToken);
    }
}

public record GetBudgetsQuery(Guid ActorUserId, Guid? BusinessUnitId = null, int? FiscalYear = null) : IRequest<List<Budget>>;

public class GetBudgetsQueryHandler : IRequestHandler<GetBudgetsQuery, List<Budget>>
{
    private readonly IMagiqueDbContext _context;

    public GetBudgetsQueryHandler(IMagiqueDbContext context) => _context = context;

    public async Task<List<Budget>> Handle(GetBudgetsQuery request, CancellationToken cancellationToken)
    {
        var actor = await _context.Users.FindAsync(new object[] { request.ActorUserId }, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");
        var buId = actor.Scope == UserScope.BusinessUnit ? actor.BusinessUnitId : request.BusinessUnitId;

        var q = _context.Budgets.AsNoTracking().Include(b => b.Lines).AsQueryable();
        if (buId.HasValue) q = q.Where(b => b.BusinessUnitId == buId.Value);
        if (request.FiscalYear.HasValue) q = q.Where(b => b.FiscalYear == request.FiscalYear.Value);

        return await q.OrderByDescending(b => b.FiscalYear).ThenBy(b => b.Name).ToListAsync(cancellationToken);
    }
}
