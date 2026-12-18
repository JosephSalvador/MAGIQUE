using MediatR;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Finance.Commands;

// ── Phase 4: Payroll & Statutory Deductions ────────────────────────────────────

public record UpsertCompensationProfileCommand(
    Guid BusinessUnitId,
    Guid EmployeeUserId,
    string EmployeeName,
    decimal BasicSalaryTzs,
    decimal HousingAllowanceTzs = 0m,
    decimal TransportAllowanceTzs = 0m,
    decimal OtherAllowanceTzs = 0m
) : IRequest<Guid>;

public class UpsertCompensationProfileCommandHandler : IRequestHandler<UpsertCompensationProfileCommand, Guid>
{
    private readonly IMagiqueDbContext _context;

    public UpsertCompensationProfileCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<Guid> Handle(UpsertCompensationProfileCommand request, CancellationToken cancellationToken)
    {
        var existing = await _context.EmployeeCompensationProfiles
            .FirstOrDefaultAsync(p => p.BusinessUnitId == request.BusinessUnitId && p.EmployeeUserId == request.EmployeeUserId, cancellationToken);

        if (existing == null)
        {
            existing = new EmployeeCompensationProfile
            {
                BusinessUnitId = request.BusinessUnitId,
                EmployeeUserId = request.EmployeeUserId,
                EmployeeName = request.EmployeeName,
                BasicSalaryTzs = request.BasicSalaryTzs,
                HousingAllowanceTzs = request.HousingAllowanceTzs,
                TransportAllowanceTzs = request.TransportAllowanceTzs,
                OtherAllowanceTzs = request.OtherAllowanceTzs
            };
            _context.EmployeeCompensationProfiles.Add(existing);
        }
        else
        {
            existing.EmployeeName = request.EmployeeName;
            existing.BasicSalaryTzs = request.BasicSalaryTzs;
            existing.HousingAllowanceTzs = request.HousingAllowanceTzs;
            existing.TransportAllowanceTzs = request.TransportAllowanceTzs;
            existing.OtherAllowanceTzs = request.OtherAllowanceTzs;
            existing.UpdatedAt = DateTime.UtcNow;
        }

        await _context.SaveChangesAsync(cancellationToken);
        return existing.Id;
    }
}

public record CreatePayrollRunCommand(Guid ActorUserId, Guid BusinessUnitId, int Year, int Month) : IRequest<Guid>;

public class CreatePayrollRunCommandHandler : IRequestHandler<CreatePayrollRunCommand, Guid>
{
    private readonly IMagiqueDbContext _context;

    public CreatePayrollRunCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<Guid> Handle(CreatePayrollRunCommand request, CancellationToken cancellationToken)
    {
        var exists = await _context.PayrollRuns.AnyAsync(
            r => r.BusinessUnitId == request.BusinessUnitId && r.Year == request.Year && r.Month == request.Month, cancellationToken);
        if (exists) throw new InvalidOperationException($"Payroll run for {request.Year:D4}-{request.Month:D2} already exists.");

        var profiles = await _context.EmployeeCompensationProfiles
            .Where(p => p.BusinessUnitId == request.BusinessUnitId && p.IsActive)
            .ToListAsync(cancellationToken);
        if (profiles.Count == 0) throw new InvalidOperationException("No active employee compensation profiles configured for this Business Unit.");

        var disbursedAdvances = await _context.FinanceRequests
            .Where(r => r.BusinessUnitId == request.BusinessUnitId &&
                        r.RequestType == FinanceRequestType.SalaryAdvance &&
                        r.Status == FinanceRequestStatus.Disbursed)
            .ToListAsync(cancellationToken);

        var run = new PayrollRun
        {
            BusinessUnitId = request.BusinessUnitId,
            RunNumber = $"PAY-{request.Year:D4}{request.Month:D2}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
            Year = request.Year,
            Month = request.Month,
            Status = PayrollRunStatus.Draft,
            CreatedByUserId = request.ActorUserId
        };

        foreach (var p in profiles)
        {
            var allowances = p.HousingAllowanceTzs + p.TransportAllowanceTzs + p.OtherAllowanceTzs;
            var gross = p.BasicSalaryTzs + allowances;
            var nssfEmp = Math.Round(gross * (p.NssfEmployeePercent / 100m), 2, MidpointRounding.AwayFromZero);
            var nssfEmpr = Math.Round(gross * (p.NssfEmployerPercent / 100m), 2, MidpointRounding.AwayFromZero);
            var sdl = Math.Round(gross * (p.SdlPercent / 100m), 2, MidpointRounding.AwayFromZero);

            var taxable = Math.Max(0m, gross - nssfEmp);
            var paye = CalculateTanzaniaMonthlyPaye(taxable);
            var advDed = disbursedAdvances.Where(a => a.RequesterUserId == p.EmployeeUserId).Sum(a => a.AmountTzs);
            var net = Math.Max(0m, taxable - paye - advDed);

            run.Payslips.Add(new PayrollPayslip
            {
                PayrollRunId = run.Id,
                EmployeeUserId = p.EmployeeUserId,
                EmployeeName = p.EmployeeName,
                BasicSalaryTzs = p.BasicSalaryTzs,
                AllowancesTzs = allowances,
                GrossPayTzs = gross,
                NssfEmployeeTzs = nssfEmp,
                TaxablePayTzs = taxable,
                PayeTzs = paye,
                SalaryAdvanceDeductionTzs = advDed,
                NetPayTzs = net
            });

            run.TotalGrossTzs += gross;
            run.TotalNssfEmployeeTzs += nssfEmp;
            run.TotalNssfEmployerTzs += nssfEmpr;
            run.TotalSdlTzs += sdl;
            run.TotalPayeTzs += paye;
            run.TotalAdvanceDeductionsTzs += advDed;
            run.TotalNetPayTzs += net;
        }

        _context.PayrollRuns.Add(run);
        await _context.SaveChangesAsync(cancellationToken);
        return run.Id;
    }

    // Standard Tanzania monthly PAYE progressive brackets
    private static decimal CalculateTanzaniaMonthlyPaye(decimal taxable)
    {
        if (taxable <= 270_000m) return 0m;
        if (taxable <= 520_000m) return Math.Round((taxable - 270_000m) * 0.08m, 2);
        if (taxable <= 760_000m) return Math.Round(20_000m + (taxable - 520_000m) * 0.20m, 2);
        if (taxable <= 1_000_000m) return Math.Round(68_000m + (taxable - 760_000m) * 0.25m, 2);
        return Math.Round(128_000m + (taxable - 1_000_000m) * 0.30m, 2);
    }
}

public record ApprovePayrollRunCommand(Guid PayrollRunId, Guid ActorUserId, string? Pin = null) : IRequest<bool>;

public class ApprovePayrollRunCommandHandler : IRequestHandler<ApprovePayrollRunCommand, bool>
{
    private readonly IMagiqueDbContext _context;
    private readonly IGeneralLedgerService _glService;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public ApprovePayrollRunCommandHandler(IMagiqueDbContext context, IGeneralLedgerService glService, IStepUpPinVerifier? pinVerifier = null)
    {
        _context = context;
        _glService = glService;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(ApprovePayrollRunCommand request, CancellationToken cancellationToken)
    {
        var run = await _context.PayrollRuns.Include(r => r.Payslips).FirstOrDefaultAsync(r => r.Id == request.PayrollRunId, cancellationToken)
            ?? throw new KeyNotFoundException("Payroll run not found.");

        if (run.Status != PayrollRunStatus.Draft) throw new InvalidOperationException("Payroll run is already approved or paid.");
        if (run.CreatedByUserId == request.ActorUserId) throw new InvalidOperationException("Maker-Checker control: Payroll creator cannot self-approve.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(request.ActorUserId, request.Pin, "APPROVE_PAYROLL_RUN", "FINANCE", "PayrollRun", run.Id.ToString(),
                $"Approve Payroll {run.RunNumber}", cancellationToken: cancellationToken);
        }

        // Mark recovered Salary Advances as Retired
        var employeeIds = run.Payslips.Where(p => p.SalaryAdvanceDeductionTzs > 0).Select(p => p.EmployeeUserId).ToHashSet();
        if (employeeIds.Count > 0)
        {
            var advs = await _context.FinanceRequests
                .Where(r => r.BusinessUnitId == run.BusinessUnitId &&
                            r.RequestType == FinanceRequestType.SalaryAdvance &&
                            r.Status == FinanceRequestStatus.Disbursed &&
                            employeeIds.Contains(r.RequesterUserId))
                .ToListAsync(cancellationToken);
            foreach (var a in advs)
            {
                a.Status = FinanceRequestStatus.Retired;
                a.RetiredAt = DateTime.UtcNow;
            }
        }

        run.Status = PayrollRunStatus.Approved;
        run.ApprovedByUserId = request.ActorUserId;
        run.ApprovedAt = DateTime.UtcNow;

        await _glService.PostPayrollRunAsync(run, request.ActorUserId, cancellationToken);
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

// ── Phase 5: Budgets ───────────────────────────────────────────────────────────

public record BudgetLineInput(Guid ChartOfAccountId, decimal AnnualLimitTzs);

public record CreateBudgetCommand(Guid ActorUserId, Guid BusinessUnitId, int FiscalYear, string Name, List<BudgetLineInput> Lines, Guid? DepartmentId = null) : IRequest<Guid>;

public class CreateBudgetCommandHandler : IRequestHandler<CreateBudgetCommand, Guid>
{
    private readonly IMagiqueDbContext _context;

    public CreateBudgetCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<Guid> Handle(CreateBudgetCommand request, CancellationToken cancellationToken)
    {
        var budget = new Budget
        {
            BusinessUnitId = request.BusinessUnitId,
            FiscalYear = request.FiscalYear,
            Name = request.Name,
            DepartmentId = request.DepartmentId,
            IsApproved = true,
            CreatedByUserId = request.ActorUserId,
            ApprovedByUserId = request.ActorUserId
        };

        foreach (var l in request.Lines)
        {
            budget.Lines.Add(new BudgetLine { BudgetId = budget.Id, ChartOfAccountId = l.ChartOfAccountId, AnnualLimitTzs = l.AnnualLimitTzs });
        }

        _context.Budgets.Add(budget);
        await _context.SaveChangesAsync(cancellationToken);
        return budget.Id;
    }
}

public record UpdateBudgetCommand(
    Guid BudgetId,
    string Name,
    List<BudgetLineInput> Lines,
    Guid? DepartmentId = null
) : IRequest<bool>;

public class UpdateBudgetCommandHandler : IRequestHandler<UpdateBudgetCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public UpdateBudgetCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(UpdateBudgetCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.Name))
            throw new ArgumentException("Budget name is required.");

        var budget = await _context.Budgets
            .Include(b => b.Lines)
            .FirstOrDefaultAsync(b => b.Id == request.BudgetId, cancellationToken)
            ?? throw new KeyNotFoundException("Budget not found.");

        budget.Name = request.Name.Trim();
        budget.DepartmentId = request.DepartmentId;

        _context.BudgetLines.RemoveRange(budget.Lines);
        budget.Lines.Clear();
        foreach (var l in request.Lines)
        {
            var line = new BudgetLine
            {
                BudgetId = budget.Id,
                ChartOfAccountId = l.ChartOfAccountId,
                AnnualLimitTzs = l.AnnualLimitTzs
            };
            budget.Lines.Add(line);
            _context.BudgetLines.Add(line);
        }

        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record DeleteBudgetCommand(Guid BudgetId) : IRequest<bool>;

public class DeleteBudgetCommandHandler : IRequestHandler<DeleteBudgetCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public DeleteBudgetCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(DeleteBudgetCommand request, CancellationToken cancellationToken)
    {
        var budget = await _context.Budgets
            .Include(b => b.Lines)
            .FirstOrDefaultAsync(b => b.Id == request.BudgetId, cancellationToken)
            ?? throw new KeyNotFoundException("Budget not found.");

        _context.Budgets.Remove(budget);
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record DeactivateCompensationProfileCommand(Guid ProfileId) : IRequest<bool>;

public class DeactivateCompensationProfileCommandHandler : IRequestHandler<DeactivateCompensationProfileCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public DeactivateCompensationProfileCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(DeactivateCompensationProfileCommand request, CancellationToken cancellationToken)
    {
        var profile = await _context.EmployeeCompensationProfiles
            .FirstOrDefaultAsync(p => p.Id == request.ProfileId, cancellationToken)
            ?? throw new KeyNotFoundException("Compensation profile not found.");

        profile.IsActive = false;
        profile.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record DeleteDraftPayrollRunCommand(Guid PayrollRunId) : IRequest<bool>;

public class DeleteDraftPayrollRunCommandHandler : IRequestHandler<DeleteDraftPayrollRunCommand, bool>
{
    private readonly IMagiqueDbContext _context;

    public DeleteDraftPayrollRunCommandHandler(IMagiqueDbContext context) => _context = context;

    public async Task<bool> Handle(DeleteDraftPayrollRunCommand request, CancellationToken cancellationToken)
    {
        var run = await _context.PayrollRuns
            .Include(r => r.Payslips)
            .FirstOrDefaultAsync(r => r.Id == request.PayrollRunId, cancellationToken)
            ?? throw new KeyNotFoundException("Payroll run not found.");

        if (run.Status != PayrollRunStatus.Draft)
            throw new InvalidOperationException("Only draft payroll runs can be deleted. Approved or paid payroll runs are immutable.");

        _context.PayrollRuns.Remove(run);
        await _context.SaveChangesAsync(cancellationToken);
        return true;
    }
}
