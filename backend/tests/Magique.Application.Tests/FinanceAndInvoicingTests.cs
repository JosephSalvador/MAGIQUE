using Magique.Application.Features.Finance.Commands;
using Magique.Application.Features.Finance.Queries;
using Magique.Application.Features.Finance.Services;
using Magique.Application.Features.Invoices.Commands;
using Magique.Application.Features.Invoices.Queries;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Magique.Application.Tests;

public class FinanceAndInvoicingTests
{
    private static MagiqueDbContext CreateDbContext()
    {
        var options = new DbContextOptionsBuilder<MagiqueDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options;
        return new MagiqueDbContext(options);
    }

    private sealed class StubInvoiceSeqGen : IInvoiceSequenceGenerator
    {
        private int _seq = 1;
        public Task<string> GenerateNextSequenceAsync(Guid businessUnitId, string businessUnitPrefix, DocumentType docType, CancellationToken cancellationToken = default)
            => Task.FromResult($"{docType.ToString()[..3].ToUpperInvariant()}-{businessUnitPrefix}-2612-{_seq++:D4}");
    }

    private static async Task<(MagiqueDbContext Db, Guid BuId, Guid StaffId, Guid DeptHeadId, Guid AccountantId, Guid MdId, Guid ClientId)> SeedActorsAsync()
    {
        var db = CreateDbContext();
        var bu = new BusinessUnit { Id = Guid.NewGuid(), Code = "MQ-MEDIA", Name = "Magique Media Ltd", Currency = "TZS", IsActive = true };
        var deptId = Guid.NewGuid();
        var staff = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-101", FullName = "John Staff", Email = "john@test.tz", Department = "Production", DepartmentId = deptId, Role = UserRole.EmployeeRequester, AccountStatus = AccountStatus.Active, Scope = UserScope.BusinessUnit, BusinessUnitId = bu.Id };
        var deptHead = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-102", FullName = "Sarah Head", Email = "sarah@test.tz", Department = "Production", DepartmentId = deptId, Role = UserRole.DepartmentHead, AccountStatus = AccountStatus.Active, Scope = UserScope.BusinessUnit, BusinessUnitId = bu.Id };
        var accountant = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-103", FullName = "Amina Acc", Email = "amina@test.tz", Department = "Finance", Role = UserRole.AccountantBilling, AccountStatus = AccountStatus.Active, Scope = UserScope.BusinessUnit, BusinessUnitId = bu.Id };
        var md = new EmployeeUser { Id = Guid.NewGuid(), EmployeeCode = "EMP-104", FullName = "Amara MD", Email = "amara@test.tz", Department = "Executive", Role = UserRole.ManagingDirector, AccountStatus = AccountStatus.Active, Scope = UserScope.Global };
        var client = new ClientProfile { Id = Guid.NewGuid(), BusinessUnitId = bu.Id, Name = "Azam Media Ltd", Email = "ap@azam.tz" };

        db.BusinessUnits.Add(bu);
        db.Users.AddRange(staff, deptHead, accountant, md);
        db.ClientProfiles.Add(client);
        await db.SaveChangesAsync();

        return (db, bu.Id, staff.Id, deptHead.Id, accountant.Id, md.Id, client.Id);
    }

    [Fact]
    public async Task TaxInvoice_PaymentWithWht_VoidPayment_And_CreditNote_AutoPostBalancedGL()
    {
        var (db, buId, _, _, accountantId, mdId, clientId) = await SeedActorsAsync();
        var gl = new GeneralLedgerService(db);
        var seq = new StubInvoiceSeqGen();

        // 1. Issue Tax Invoice (1,000,000 + 18% VAT = 1,180,000 TZS)
        var createHandler = new CreateInvoiceCommandHandler(db, seq, null, null, gl);
        var invoiceId = await createHandler.Handle(new CreateInvoiceCommand(
            buId, accountantId, clientId, null, null, null, "TZS", 1m, "PO-99", DocumentType.TaxInvoice,
            new List<CreateInvoiceLineItemCommand> { new("Studio Production", 1, 1_000_000m, true, 0m) },
            "Test GL Invoice"), CancellationToken.None);

        var invoice = await db.Invoices.Include(i => i.Payments).FirstAsync(i => i.Id == invoiceId);
        Assert.NotNull(invoice.JournalEntryId);

        // 2. Register Payment with WHT (1,180,000 settled = 1,130,000 Bank + 50,000 WHT)
        var payHandler = new RegisterPaymentCommandHandler(db, null, null, gl);
        await payHandler.Handle(new RegisterPaymentCommand(
            invoiceId, accountantId, 1_180_000m, "Bank Transfer", "CRDB-001", null, 50_000m), CancellationToken.None);

        invoice = await db.Invoices.Include(i => i.Payments).FirstAsync(i => i.Id == invoiceId);
        Assert.Equal(InvoiceStatus.Paid, invoice.Status);
        Assert.Equal(0m, invoice.BalanceDue);

        // 3. Void the payment and verify status reverts + GL reverses
        var paymentId = invoice.Payments.First().Id;
        var voidHandler = new VoidPaymentCommandHandler(db, null, null, gl);
        await voidHandler.Handle(new VoidPaymentCommand(invoiceId, paymentId, accountantId, "Bounced transfer"), CancellationToken.None);

        invoice = await db.Invoices.Include(i => i.Payments).FirstAsync(i => i.Id == invoiceId);
        Assert.NotEqual(InvoiceStatus.Paid, invoice.Status);
        Assert.Equal(1_180_000m, invoice.BalanceDue);

        // 4. Issue Credit Note for 118,000 TZS (100,000 net + 18,000 VAT)
        var cnHandler = new CreateCreditNoteCommandHandler(db, seq, null, null, gl);
        var cnId = await cnHandler.Handle(new CreateCreditNoteCommand(invoiceId, mdId, 118_000m, "Partial discount"), CancellationToken.None);
        var cn = await db.Invoices.FirstAsync(i => i.Id == cnId);
        Assert.Equal(DocumentType.CreditNote, cn.DocumentType);
        Assert.NotNull(cn.JournalEntryId);

        // 5. Verify Trial Balance is balanced and P&L / VAT / AR Aging reflect the work
        var tbHandler = new GetTrialBalanceQueryHandler(db);
        var tb = await tbHandler.Handle(new GetTrialBalanceQuery(accountantId, buId), CancellationToken.None);
        Assert.True(tb.IsBalanced);
        Assert.Equal(tb.TotalDebitsTzs, tb.TotalCreditsTzs);

        var vatHandler = new GetVatSummaryQueryHandler(db);
        var vat = await vatHandler.Handle(new GetVatSummaryQuery(accountantId, buId), CancellationToken.None);
        Assert.Equal(180_000m, vat.OutputVatTzs);
        Assert.Equal(18_000m, vat.CreditNoteVatTzs);
        Assert.Equal(162_000m, vat.NetVatPayableTzs);

        var agingHandler = new GetArAgingQueryHandler(db);
        var aging = await agingHandler.Handle(new GetArAgingQuery(accountantId, buId), CancellationToken.None);
        Assert.Single(aging.Lines);
        Assert.Equal(1_180_000m, aging.TotalOutstandingTzs);
    }

    [Fact]
    public async Task StaffVoucher_MakerChecker_PreventsSelfApproval_And_RetiresImprest()
    {
        var (db, buId, staffId, deptHeadId, accountantId, mdId, _) = await SeedActorsAsync();
        var gl = new GeneralLedgerService(db);

        // 1. Staff submits high-value Payment Voucher (800,000 > 500,000 threshold)
        var submitHandler = new SubmitFinanceRequestCommandHandler(db);
        var pvId = await submitHandler.Handle(new SubmitFinanceRequestCommand(
            staffId, buId, FinanceRequestType.PaymentVoucher, "Camera Lens Repair", "Repairs & Maintenance", 800_000m, PayeeName: "Canon Tech"), CancellationToken.None);

        var pv = await db.FinanceRequests.FirstAsync(r => r.Id == pvId);
        Assert.True(pv.RequiresFinalApproval);
        Assert.Equal(FinanceRequestStatus.Submitted, pv.Status);

        // Self-approval must fail
        var deptApproveHandler = new ApproveDeptFinanceRequestCommandHandler(db);
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            deptApproveHandler.Handle(new ApproveDeptFinanceRequestCommand(pvId, staffId, true), CancellationToken.None));

        // Dept Head approves -> Accountant verifies -> MD final approves -> Accountant disburses
        await deptApproveHandler.Handle(new ApproveDeptFinanceRequestCommand(pvId, deptHeadId, true), CancellationToken.None);

        var verifyHandler = new VerifyAccountantFinanceRequestCommandHandler(db);
        await verifyHandler.Handle(new VerifyAccountantFinanceRequestCommand(pvId, accountantId, true), CancellationToken.None);
        pv = await db.FinanceRequests.FirstAsync(r => r.Id == pvId);
        Assert.Equal(FinanceRequestStatus.AccountantVerified, pv.Status);

        var finalHandler = new FinalApproveFinanceRequestCommandHandler(db);
        await finalHandler.Handle(new FinalApproveFinanceRequestCommand(pvId, mdId, true), CancellationToken.None);

        var disburseHandler = new DisburseFinanceRequestCommandHandler(db, null, gl);
        await disburseHandler.Handle(new DisburseFinanceRequestCommand(pvId, accountantId, "M-Pesa", null, "MP-8821"), CancellationToken.None);
        pv = await db.FinanceRequests.FirstAsync(r => r.Id == pvId);
        Assert.Equal(FinanceRequestStatus.Disbursed, pv.Status);
        Assert.NotNull(pv.JournalEntryId);

        // 2. Staff submits Imprest Advance (200,000 <= 500,000 -> skips MD final approval)
        var impId = await submitHandler.Handle(new SubmitFinanceRequestCommand(
            staffId, buId, FinanceRequestType.ImprestAdvance, "Field Fuel", "Fuel & Transport", 200_000m, ImprestDueDate: DateTime.UtcNow.AddDays(-1)), CancellationToken.None);

        await deptApproveHandler.Handle(new ApproveDeptFinanceRequestCommand(impId, deptHeadId, true), CancellationToken.None);
        await verifyHandler.Handle(new VerifyAccountantFinanceRequestCommand(impId, accountantId, true), CancellationToken.None);
        await disburseHandler.Handle(new DisburseFinanceRequestCommand(impId, accountantId, "Cash"), CancellationToken.None);

        var imp = await db.FinanceRequests.FirstAsync(r => r.Id == impId);
        Assert.Equal(FinanceRequestStatus.PendingRetirement, imp.Status);

        // Overdue unretired imprest blocks a second imprest request
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            submitHandler.Handle(new SubmitFinanceRequestCommand(
                staffId, buId, FinanceRequestType.ImprestAdvance, "Another Advance", "Fuel & Transport", 50_000m), CancellationToken.None));

        // Retire imprest with 150,000 receipts + 50,000 cash returned
        var retireHandler = new RetireImprestCommandHandler(db, gl);
        await retireHandler.Handle(new RetireImprestCommand(
            impId, staffId,
            new List<RetireImprestLineInput> { new("Fuel Receipt", 150_000m, "REC-01") },
            50_000m), CancellationToken.None);

        imp = await db.FinanceRequests.FirstAsync(r => r.Id == impId);
        Assert.Equal(FinanceRequestStatus.Retired, imp.Status);

        // Trial balance remains balanced across all voucher & imprest postings
        var tb = await new GetTrialBalanceQueryHandler(db).Handle(new GetTrialBalanceQuery(accountantId, buId), CancellationToken.None);
        Assert.True(tb.IsBalanced);
    }

    [Fact]
    public async Task LockedFiscalPeriod_BlocksNewJournalPostings()
    {
        var (db, buId, _, _, accountantId, mdId, clientId) = await SeedActorsAsync();
        var gl = new GeneralLedgerService(db);
        var now = DateTime.UtcNow;
        var period = new FiscalPeriod
        {
            BusinessUnitId = buId,
            Year = now.Year,
            Month = now.Month,
            Name = $"{now.Year:D4}-{now.Month:D2}",
            StartDate = new DateTime(now.Year, now.Month, 1, 0, 0, 0, DateTimeKind.Utc),
            EndDate = new DateTime(now.Year, now.Month, 1, 0, 0, 0, DateTimeKind.Utc).AddMonths(1).AddTicks(-1),
            Status = FiscalPeriodStatus.Open
        };
        db.FiscalPeriods.Add(period);
        await db.SaveChangesAsync();

        await new CloseFiscalPeriodCommandHandler(db).Handle(new CloseFiscalPeriodCommand(period.Id, mdId), CancellationToken.None);

        var createHandler = new CreateInvoiceCommandHandler(db, new StubInvoiceSeqGen(), null, null, gl);
        await Assert.ThrowsAsync<InvalidOperationException>(() => createHandler.Handle(new CreateInvoiceCommand(
            buId, accountantId, clientId, null, null, null, "TZS", 1m, null, DocumentType.TaxInvoice,
            new List<CreateInvoiceLineItemCommand> { new("Locked Period Test", 1, 100_000m, false, 0m) },
            null), CancellationToken.None));
    }
}
