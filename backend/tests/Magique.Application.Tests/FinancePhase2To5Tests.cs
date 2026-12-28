using Magique.Application.Features.Finance.Commands;
using Magique.Application.Features.Finance.Queries;
using Magique.Application.Features.Finance.Services;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Tests;

public class FinancePhase2To5Tests
{
    private static MagiqueDbContext CreateDb()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options;
        return new MagiqueDbContext(options);
    }

    [Fact]
    public async Task Treasury_VendorBill_Depreciation_Payroll_Budget_And_BalanceSheet_AllWorkEndToEnd()
    {
        using var db = CreateDb();
        var gl = new GeneralLedgerService(db);

        var bu = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-FIN", Name = "Magique Finance Test", Currency = "TZS", IsActive = true };
        var staff = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-201", FullName = "David Staff", Email = "david@test.tz", Department = "Ops", Role = UserRole.EmployeeRequester, AccountStatus = AccountStatus.Active, BusinessUnitId = bu.Id };
        var acc = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-202", FullName = "Neema Acc", Email = "neema@test.tz", Department = "Finance", Role = UserRole.AccountantBilling, AccountStatus = AccountStatus.Active, BusinessUnitId = bu.Id };
        var md = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-203", FullName = "Amara MD", Email = "amara@test.tz", Department = "Exec", Role = UserRole.ManagingDirector, AccountStatus = AccountStatus.Active, Scope = UserScope.Global };
        var vendor = new Vendor { Id = Guid.NewGuid(), VendorCode = "VND-01", Name = "Serengeti Suppliers", BusinessUnitId = bu.Id };
        var asset = new AssetItem { Id = Guid.NewGuid(), BusinessUnitId = bu.Id, Code = "AST-01", Name = "Cinema Camera", ValueTzs = 12_000_000m, CurrentBookValueTzs = 12_000_000m, SalvageValueTzs = 0m, UsefulLifeMonths = 12 };

        db.BusinessUnits.Add(bu);
        db.Users.AddRange(staff, acc, md);
        db.Vendors.Add(vendor);
        db.Assets.Add(asset);
        await db.SaveChangesAsync();

        // Trigger CoA seeding via an inventory COGS GL post
        await new PostBarInventoryToGlCommandHandler(db, gl).Handle(
            new PostBarInventoryToGlCommand(acc.Id, bu.Id, "GRN-001", 500_000m, true), CancellationToken.None);

        var cashCoa = await db.ChartOfAccounts.FirstAsync(c => c.BusinessUnitId == bu.Id && c.AccountCode == "1000");
        var bankCoa = await db.ChartOfAccounts.FirstAsync(c => c.BusinessUnitId == bu.Id && c.AccountCode == "1020");
        var expCoa = await db.ChartOfAccounts.FirstAsync(c => c.BusinessUnitId == bu.Id && c.AccountCode == "6000");

        var tillAcc = new FinancialAccount { BusinessUnitId = bu.Id, Name = "Main Till", AccountType = FinancialAccountType.CashTill, ChartOfAccountId = cashCoa.Id, CurrentBalanceTzs = 1_000_000m };
        var bankAcc = new FinancialAccount { BusinessUnitId = bu.Id, Name = "CRDB Bank", AccountType = FinancialAccountType.BankAccount, ChartOfAccountId = bankCoa.Id, CurrentBalanceTzs = 5_000_000m };
        db.FinancialAccounts.AddRange(tillAcc, bankAcc);
        await db.SaveChangesAsync();

        // 1. Cash Transfer (Till -> Bank: 400,000)
        await new CreateCashTransferCommandHandler(db, gl).Handle(
            new CreateCashTransferCommand(acc.Id, bu.Id, tillAcc.Id, bankAcc.Id, 400_000m, "EOD Drop"), CancellationToken.None);
        Assert.Equal(600_000m, tillAcc.CurrentBalanceTzs);
        Assert.Equal(5_400_000m, bankAcc.CurrentBalanceTzs);

        // 2. Vendor Bill (1,000,000 + 18% Input VAT = 1,180,000; 5% WHT = 50,000) -> Approve -> Pay
        var billId = await new CreateVendorBillCommandHandler(db).Handle(
            new CreateVendorBillCommand(acc.Id, bu.Id, vendor.Id,
                new List<VendorBillLineInput> { new("Sound Equipment Hire", 1, 1_000_000m, true, 5m, expCoa.Id) }),
            CancellationToken.None);
        await new ApproveVendorBillCommandHandler(db, gl).Handle(new ApproveVendorBillCommand(billId, md.Id), CancellationToken.None);
        await new PayVendorBillCommandHandler(db, gl).Handle(new PayVendorBillCommand(billId, acc.Id, 1_130_000m, "Bank Transfer", bankAcc.Id, "CRDB-99"), CancellationToken.None);

        var bill = await db.VendorBills.FirstAsync(b => b.Id == billId);
        Assert.Equal(VendorBillStatus.Paid, bill.Status);
        Assert.Equal(4_270_000m, bankAcc.CurrentBalanceTzs);

        // 3. Monthly Asset Depreciation -> GL (12,000,000 / 12 = 1,000,000)
        var dep = await new RunMonthlyDepreciationToGlCommandHandler(db, gl).Handle(
            new RunMonthlyDepreciationToGlCommand(acc.Id, bu.Id, DateTime.UtcNow.Year, DateTime.UtcNow.Month), CancellationToken.None);
        Assert.Equal(1_000_000m, dep);

        // 4. Payroll Run + Salary Advance Auto-Deduction
        var advId = await new SubmitFinanceRequestCommandHandler(db).Handle(
            new SubmitFinanceRequestCommand(staff.Id, bu.Id, FinanceRequestType.SalaryAdvance, "Mid-month Advance", "Staff Welfare", 100_000m), CancellationToken.None);
        await new VerifyAccountantFinanceRequestCommandHandler(db).Handle(new VerifyAccountantFinanceRequestCommand(advId, acc.Id, true), CancellationToken.None);
        await new DisburseFinanceRequestCommandHandler(db, null, gl).Handle(new DisburseFinanceRequestCommand(advId, acc.Id, "Cash", tillAcc.Id), CancellationToken.None);

        await new UpsertCompensationProfileCommandHandler(db).Handle(
            new UpsertCompensationProfileCommand(bu.Id, staff.Id, staff.FullName, 1_000_000m), CancellationToken.None);
        var payRunId = await new CreatePayrollRunCommandHandler(db).Handle(
            new CreatePayrollRunCommand(acc.Id, bu.Id, DateTime.UtcNow.Year, DateTime.UtcNow.Month), CancellationToken.None);
        await new ApprovePayrollRunCommandHandler(db, gl).Handle(new ApprovePayrollRunCommand(payRunId, md.Id), CancellationToken.None);

        var adv = await db.FinanceRequests.FirstAsync(r => r.Id == advId);
        Assert.Equal(FinanceRequestStatus.Retired, adv.Status);

        // 5. Budget & Budget vs Actual Variance
        await new CreateBudgetCommandHandler(db).Handle(
            new CreateBudgetCommand(md.Id, bu.Id, DateTime.UtcNow.Year, "Annual Ops Budget",
                new List<BudgetLineInput> { new(expCoa.Id, 5_000_000m) }),
            CancellationToken.None);
        var variance = await new GetBudgetVarianceQueryHandler(db).Handle(new GetBudgetVarianceQuery(md.Id, bu.Id, DateTime.UtcNow.Year), CancellationToken.None);
        Assert.Single(variance);
        Assert.Equal(1_000_000m, variance[0].ActualSpendTzs);

        // 6. Balance Sheet & Cash Flow Forecast & Full VAT Return
        var bs = await new GetBalanceSheetQueryHandler(new MediatorStub(db)).Handle(new GetBalanceSheetQuery(md.Id, bu.Id), CancellationToken.None);
        Assert.True(bs.IsBalanced);

        var cf = await new GetCashFlowReportQueryHandler(db).Handle(new GetCashFlowReportQuery(md.Id, bu.Id), CancellationToken.None);
        Assert.Equal(4_770_000m, cf.CurrentTotalCashTzs); // 500k till + 4,270k bank
    }

    [Fact]
    public async Task Finance_Crud_And_Immutability_Guards_Work_EndToEnd()
    {
        using var db = CreateDb();
        var gl = new GeneralLedgerService(db);

        var bu = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-CRUD", Name = "Magique CRUD Test", Currency = "TZS", IsActive = true };
        var staff = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-301", FullName = "Juma Staff", Email = "juma@test.tz", Department = "Ops", Role = UserRole.EmployeeRequester, AccountStatus = AccountStatus.Active, BusinessUnitId = bu.Id };
        var acc = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-302", FullName = "Asha Acc", Email = "asha@test.tz", Department = "Finance", Role = UserRole.AccountantBilling, AccountStatus = AccountStatus.Active, BusinessUnitId = bu.Id };
        var md = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-303", FullName = "Khamis MD", Email = "khamis@test.tz", Department = "Exec", Role = UserRole.ManagingDirector, AccountStatus = AccountStatus.Active, Scope = UserScope.Global };

        db.BusinessUnits.Add(bu);
        db.Users.AddRange(staff, acc, md);
        await db.SaveChangesAsync();

        // 1. RBAC matrix checks (Owner/MD roles are read-only watchers in v2.5.0)
        Assert.DoesNotContain(Magique.Domain.Constants.Permissions.FinanceApApprove, RolePermissionMatrix.GetPermissions(UserRole.ManagingDirector));
        Assert.DoesNotContain(Magique.Domain.Constants.Permissions.FinanceApApprove, RolePermissionMatrix.GetPermissions(UserRole.ExecutiveOwner));
        Assert.DoesNotContain(Magique.Domain.Constants.Permissions.FinanceApApprove, RolePermissionMatrix.GetPermissions(UserRole.AccountantBilling));
        Assert.Contains(Magique.Domain.Constants.Permissions.FinancePayrollRead, RolePermissionMatrix.GetPermissions(UserRole.ManagingDirector));
        Assert.Contains(Magique.Domain.Constants.Permissions.FinancePayrollRead, RolePermissionMatrix.GetPermissions(UserRole.ExecutiveOwner));
        Assert.Contains(Magique.Domain.Constants.Permissions.FinancePayrollRead, RolePermissionMatrix.GetPermissions(UserRole.AccountantBilling));

        // 2. Finance Request Update & Cancel (only own Submitted)
        var reqId = await new SubmitFinanceRequestCommandHandler(db).Handle(
            new SubmitFinanceRequestCommand(staff.Id, bu.Id, FinanceRequestType.ExpenseClaim, "Fuel", "Transport", 50_000m), CancellationToken.None);
        await new UpdateFinanceRequestCommandHandler(db).Handle(
            new UpdateFinanceRequestCommand(reqId, staff.Id, "Fuel Updated", "Transport", 75_000m), CancellationToken.None);
        await Assert.ThrowsAsync<UnauthorizedAccessException>(() =>
            new CancelFinanceRequestCommandHandler(db).Handle(new CancelFinanceRequestCommand(reqId, acc.Id), CancellationToken.None));
        await new CancelFinanceRequestCommandHandler(db).Handle(
            new CancelFinanceRequestCommand(reqId, staff.Id, "No longer needed"), CancellationToken.None);
        var cancelledReq = await db.FinanceRequests.FirstAsync(r => r.Id == reqId);
        Assert.Equal(FinanceRequestStatus.Cancelled, cancelledReq.Status);
        Assert.Equal(75_000m, cancelledReq.AmountTzs);

        // 3. COA & Financial Account CRUD
        var coaId = await new CreateChartOfAccountCommandHandler(db).Handle(
            new CreateChartOfAccountCommand(bu.Id, "6990", "Event Props", AccountCategory.Expense, NormalBalance.Debit, "Props"), CancellationToken.None);
        await new UpdateChartOfAccountCommandHandler(db).Handle(
            new UpdateChartOfAccountCommand(coaId, "Event Props & Staging", "Props"), CancellationToken.None);

        var finAccId = await new CreateFinancialAccountCommandHandler(db).Handle(
            new CreateFinancialAccountCommand(bu.Id, "NMB Event Account", FinancialAccountType.BankAccount, coaId, "12345", "NMB"), CancellationToken.None);
        await new UpdateFinancialAccountCommandHandler(db).Handle(
            new UpdateFinancialAccountCommand(finAccId, "NMB Event Account Main", "12345", "NMB", true), CancellationToken.None);
        await new DeactivateFinancialAccountCommandHandler(db).Handle(new DeactivateFinancialAccountCommand(finAccId), CancellationToken.None);
        Assert.False((await db.FinancialAccounts.FirstAsync(f => f.Id == finAccId)).IsActive);

        // 4. Vendor CRUD + Draft Vendor Bill Update/Cancel
        var createdVendor = await new Magique.Application.Features.Finance.CreateFinanceVendorCommandHandler(db).Handle(
            new Magique.Application.Features.Finance.CreateFinanceVendorCommand("Kili Events Ltd", "GeneralSupplier", "+255700000001", BusinessUnitId: bu.Id), CancellationToken.None);
        var updatedVendor = await new Magique.Application.Features.Finance.UpdateFinanceVendorCommandHandler(db).Handle(
            new Magique.Application.Features.Finance.UpdateFinanceVendorCommand(createdVendor.Id, "Kili Events TZ Ltd", "GeneralSupplier", "+255700000002"), CancellationToken.None);
        Assert.Equal("Kili Events TZ Ltd", updatedVendor.Name);

        var billId = await new CreateVendorBillCommandHandler(db).Handle(
            new CreateVendorBillCommand(acc.Id, bu.Id, createdVendor.Id, new List<VendorBillLineInput> { new("Stage", 1, 200_000m, false, 0m, coaId) }), CancellationToken.None);
        await new UpdateVendorBillCommandHandler(db).Handle(
            new UpdateVendorBillCommand(billId, acc.Id, createdVendor.Id, new List<VendorBillLineInput> { new("Stage + Lights", 1, 300_000m, false, 0m, coaId) }), CancellationToken.None);
        // Vendor cannot be deleted while draft bill is open
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            new Magique.Application.Features.Finance.DeleteFinanceVendorCommandHandler(db).Handle(new Magique.Application.Features.Finance.DeleteFinanceVendorCommand(createdVendor.Id), CancellationToken.None));
        await new CancelVendorBillCommandHandler(db).Handle(new CancelVendorBillCommand(billId, acc.Id, "Duplicate"), CancellationToken.None);
        Assert.Equal(VendorBillStatus.Cancelled, (await db.VendorBills.FirstAsync(b => b.Id == billId)).Status);
        // Now vendor can be deleted
        await new Magique.Application.Features.Finance.DeleteFinanceVendorCommandHandler(db).Handle(
            new Magique.Application.Features.Finance.DeleteFinanceVendorCommand(createdVendor.Id), CancellationToken.None);
        Assert.True((await db.Vendors.FirstAsync(v => v.Id == createdVendor.Id)).IsDeleted);

        // 5. Budget CRUD
        var budgetId = await new CreateBudgetCommandHandler(db).Handle(
            new CreateBudgetCommand(md.Id, bu.Id, 2026, "Q1 Budget", new List<BudgetLineInput> { new(coaId, 1_000_000m) }), CancellationToken.None);
        var budgets = await new GetBudgetsQueryHandler(db).Handle(new GetBudgetsQuery(md.Id, bu.Id, 2026), CancellationToken.None);
        Assert.Single(budgets);
        await new UpdateBudgetCommandHandler(db).Handle(
            new UpdateBudgetCommand(budgetId, "Q1 Revised Budget", new List<BudgetLineInput> { new(coaId, 1_500_000m) }), CancellationToken.None);
        await new DeleteBudgetCommandHandler(db).Handle(new DeleteBudgetCommand(budgetId), CancellationToken.None);
        Assert.Empty(await new GetBudgetsQueryHandler(db).Handle(new GetBudgetsQuery(md.Id, bu.Id, 2026), CancellationToken.None));

        // 6. Compensation Profile & Draft Payroll Run Delete
        var profId = await new UpsertCompensationProfileCommandHandler(db).Handle(
            new UpsertCompensationProfileCommand(bu.Id, staff.Id, staff.FullName, 800_000m), CancellationToken.None);
        var profiles = await new GetCompensationProfilesQueryHandler(db).Handle(new GetCompensationProfilesQuery(md.Id, bu.Id), CancellationToken.None);
        Assert.Single(profiles);
        var draftPayId = await new CreatePayrollRunCommandHandler(db).Handle(
            new CreatePayrollRunCommand(acc.Id, bu.Id, 2026, 11), CancellationToken.None);
        await new DeleteDraftPayrollRunCommandHandler(db).Handle(new DeleteDraftPayrollRunCommand(draftPayId), CancellationToken.None);
        Assert.Empty(await db.PayrollRuns.Where(r => r.Id == draftPayId).ToListAsync());
        await new DeactivateCompensationProfileCommandHandler(db).Handle(new DeactivateCompensationProfileCommand(profId), CancellationToken.None);
        Assert.Empty(await new GetCompensationProfilesQueryHandler(db).Handle(new GetCompensationProfilesQuery(md.Id, bu.Id), CancellationToken.None));

        // 7. Deactivate unused COA
        await new DeactivateChartOfAccountCommandHandler(db).Handle(new DeactivateChartOfAccountCommand(coaId), CancellationToken.None);
        Assert.False((await db.ChartOfAccounts.FirstAsync(c => c.Id == coaId)).IsActive);
    }

    private sealed class MediatorStub : MediatR.IMediator
    {
        private readonly MagiqueDbContext _db;
        public MediatorStub(MagiqueDbContext db) => _db = db;
        public Task<TResponse> Send<TResponse>(MediatR.IRequest<TResponse> request, CancellationToken cancellationToken = default)
        {
            if (request is GetTrialBalanceQuery tbq)
                return (Task<TResponse>)(object)new GetTrialBalanceQueryHandler(_db).Handle(tbq, cancellationToken);
            throw new NotSupportedException();
        }
        public Task Send<TRequest>(TRequest request, CancellationToken cancellationToken = default) where TRequest : MediatR.IRequest => throw new NotSupportedException();
        public Task<object?> Send(object request, CancellationToken cancellationToken = default) => throw new NotSupportedException();
        public IAsyncEnumerable<TResponse> CreateStream<TResponse>(MediatR.IStreamRequest<TResponse> request, CancellationToken cancellationToken = default) => throw new NotSupportedException();
        public IAsyncEnumerable<object?> CreateStream(object request, CancellationToken cancellationToken = default) => throw new NotSupportedException();
        public Task Publish(object notification, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public Task Publish<TNotification>(TNotification notification, CancellationToken cancellationToken = default) where TNotification : MediatR.INotification => Task.CompletedTask;
    }
}
