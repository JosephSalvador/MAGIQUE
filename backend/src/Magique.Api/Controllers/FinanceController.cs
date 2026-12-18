using System.Security.Claims;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Finance;
using Magique.Application.Features.Finance.Commands;
using Magique.Application.Features.Finance.Queries;
using Magique.Domain.Constants;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/finance")]
[Authorize]
public class FinanceController : ControllerBase
{
    private readonly IMediator _mediator;

    public FinanceController(IMediator mediator)
    {
        _mediator = mediator;
    }

    private Guid GetCurrentUserId()
    {
        var idClaim = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return Guid.TryParse(idClaim, out var id) ? id : Guid.Empty;
    }

    // ── Staff Requests & Vouchers ──────────────────────────────────────────────

    [HttpGet("requests")]
    [HasPermission(Permissions.FinanceRequestReadOwn)]
    public async Task<IActionResult> GetRequests(
        [FromQuery] Guid? businessUnitId = null,
        [FromQuery] FinanceRequestStatus? status = null,
        [FromQuery] bool ownOnly = false)
    {
        var result = await _mediator.Send(new GetFinanceRequestsQuery(GetCurrentUserId(), businessUnitId, status, ownOnly));
        return Ok(result);
    }

    [HttpPost("requests")]
    [HasPermission(Permissions.FinanceRequestCreate)]
    public async Task<IActionResult> SubmitRequest([FromBody] SubmitFinanceRequestBody body)
    {
        var id = await _mediator.Send(new SubmitFinanceRequestCommand(
            GetCurrentUserId(),
            body.BusinessUnitId,
            body.RequestType,
            body.Title,
            body.PlainCategory,
            body.AmountTzs,
            body.Description,
            body.PayeeName,
            body.VendorId,
            body.AttachmentUrl,
            body.ImprestDueDate));
        return Ok(new { id, message = "Financial request submitted for approval" });
    }

    [HttpPut("requests/{id:guid}")]
    [HasPermission(Permissions.FinanceRequestCreate)]
    public async Task<IActionResult> UpdateRequest(Guid id, [FromBody] UpdateFinanceRequestBody body)
    {
        await _mediator.Send(new UpdateFinanceRequestCommand(
            id,
            GetCurrentUserId(),
            body.Title,
            body.PlainCategory,
            body.AmountTzs,
            body.Description,
            body.PayeeName,
            body.VendorId,
            body.AttachmentUrl,
            body.ImprestDueDate));
        return Ok(new { message = "Financial request updated" });
    }

    [HttpDelete("requests/{id:guid}")]
    [HasPermission(Permissions.FinanceRequestCreate)]
    public async Task<IActionResult> CancelRequest(Guid id, [FromQuery] string? reason = null)
    {
        await _mediator.Send(new CancelFinanceRequestCommand(id, GetCurrentUserId(), reason));
        return Ok(new { message = "Financial request cancelled" });
    }

    [HttpPost("requests/{id:guid}/dept-approve")]
    [HasPermission(Permissions.FinanceRequestApproveDept)]
    public async Task<IActionResult> DeptApprove(Guid id, [FromBody] ApprovalDecisionBody body)
    {
        await _mediator.Send(new ApproveDeptFinanceRequestCommand(id, GetCurrentUserId(), body.Approve, body.RejectionReason, body.Pin));
        return Ok(new { message = body.Approve ? "Department approval recorded" : "Request rejected" });
    }

    [HttpPost("requests/{id:guid}/verify")]
    [HasPermission(Permissions.FinanceRequestVerify)]
    public async Task<IActionResult> AccountantVerify(Guid id, [FromBody] AccountantVerifyBody body)
    {
        await _mediator.Send(new VerifyAccountantFinanceRequestCommand(
            id, GetCurrentUserId(), body.Approve, body.ChartOfAccountId, body.TaxCodeId, body.FinancialAccountId, body.RejectionReason, body.Pin));
        return Ok(new { message = body.Approve ? "Request verified by Accountant" : "Request rejected" });
    }

    [HttpPost("requests/{id:guid}/final-approve")]
    [HasPermission(Permissions.FinanceRequestApproveFinal)]
    public async Task<IActionResult> FinalApprove(Guid id, [FromBody] FinalApprovalBody body)
    {
        await _mediator.Send(new FinalApproveFinanceRequestCommand(id, GetCurrentUserId(), body.Approve, body.Pin, body.RejectionReason));
        return Ok(new { message = body.Approve ? "Final approval granted" : "Request rejected" });
    }

    [HttpPost("requests/{id:guid}/disburse")]
    [HasPermission(Permissions.FinanceVoucherDisburse)]
    public async Task<IActionResult> Disburse(Guid id, [FromBody] DisburseVoucherBody body)
    {
        await _mediator.Send(new DisburseFinanceRequestCommand(
            id, GetCurrentUserId(), body.PaymentMethod, body.FinancialAccountId, body.PaymentReference, body.Pin));
        return Ok(new { message = "Voucher disbursed and posted to General Ledger" });
    }

    [HttpPost("requests/{id:guid}/retire")]
    [HasPermission(Permissions.FinanceImprestRetire)]
    public async Task<IActionResult> RetireImprest(Guid id, [FromBody] RetireImprestBody body)
    {
        await _mediator.Send(new RetireImprestCommand(id, GetCurrentUserId(), body.Lines, body.ReturnedCashTzs));
        return Ok(new { message = "Imprest retired and posted to General Ledger" });
    }

    // ── General Ledger, Treasury & Periods ─────────────────────────────────────

    [HttpGet("coa")]
    [HasPermission(Permissions.FinanceJournalRead)]
    public async Task<IActionResult> GetChartOfAccounts([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetChartOfAccountsQuery(GetCurrentUserId(), businessUnitId)));
    }

    [HttpPost("coa")]
    [HasPermission(Permissions.FinanceCoaManage)]
    public async Task<IActionResult> CreateChartOfAccount([FromBody] CreateChartOfAccountBody body)
    {
        var id = await _mediator.Send(new CreateChartOfAccountCommand(
            body.BusinessUnitId, body.AccountCode, body.Name, body.Category, body.NormalBalance, body.PlainLabel, body.ParentAccountId));
        return Ok(new { id, message = "Chart of Account created" });
    }

    [HttpPut("coa/{id:guid}")]
    [HasPermission(Permissions.FinanceCoaManage)]
    public async Task<IActionResult> UpdateChartOfAccount(Guid id, [FromBody] UpdateChartOfAccountBody body)
    {
        await _mediator.Send(new UpdateChartOfAccountCommand(id, body.Name, body.PlainLabel, body.ParentAccountId, body.IsActive));
        return Ok(new { message = "Chart of Account updated" });
    }

    [HttpDelete("coa/{id:guid}")]
    [HasPermission(Permissions.FinanceCoaManage)]
    public async Task<IActionResult> DeactivateChartOfAccount(Guid id)
    {
        await _mediator.Send(new DeactivateChartOfAccountCommand(id));
        return Ok(new { message = "Chart of Account deactivated" });
    }

    [HttpGet("accounts")]
    [HasPermission(Permissions.FinanceJournalRead)]
    public async Task<IActionResult> GetFinancialAccounts([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetFinancialAccountsQuery(GetCurrentUserId(), businessUnitId)));
    }

    [HttpPost("accounts")]
    [HasPermission(Permissions.FinanceTreasuryManage)]
    public async Task<IActionResult> CreateFinancialAccount([FromBody] CreateFinancialAccountBody body)
    {
        var id = await _mediator.Send(new CreateFinancialAccountCommand(
            body.BusinessUnitId, body.Name, body.AccountType, body.ChartOfAccountId, body.AccountNumber, body.BankOrProvider, body.CurrencyCode));
        return Ok(new { id, message = "Financial account created" });
    }

    [HttpPut("accounts/{id:guid}")]
    [HasPermission(Permissions.FinanceTreasuryManage)]
    public async Task<IActionResult> UpdateFinancialAccount(Guid id, [FromBody] UpdateFinancialAccountBody body)
    {
        await _mediator.Send(new UpdateFinancialAccountCommand(id, body.Name, body.AccountNumber, body.BankOrProvider, body.IsActive));
        return Ok(new { message = "Financial account updated" });
    }

    [HttpDelete("accounts/{id:guid}")]
    [HasPermission(Permissions.FinanceTreasuryManage)]
    public async Task<IActionResult> DeactivateFinancialAccount(Guid id)
    {
        await _mediator.Send(new DeactivateFinancialAccountCommand(id));
        return Ok(new { message = "Financial account deactivated" });
    }

    [HttpGet("periods")]
    [HasPermission(Permissions.FinanceJournalRead)]
    public async Task<IActionResult> GetFiscalPeriods([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetFiscalPeriodsQuery(GetCurrentUserId(), businessUnitId)));
    }

    [HttpPost("periods/{id:guid}/close")]
    [HasPermission(Permissions.FinancePeriodClose)]
    public async Task<IActionResult> ClosePeriod(Guid id, [FromBody] ClosePeriodBody? body = null)
    {
        await _mediator.Send(new CloseFiscalPeriodCommand(id, GetCurrentUserId(), body?.Pin));
        return Ok(new { message = "Fiscal period locked" });
    }

    [HttpGet("journals")]
    [HasPermission(Permissions.FinanceJournalRead)]
    public async Task<IActionResult> GetJournals([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetJournalEntriesQuery(GetCurrentUserId(), businessUnitId)));
    }

    // ── Automatic System Reports ───────────────────────────────────────────────

    [HttpGet("reports/trial-balance")]
    [HasPermission(Permissions.FinanceReportsRead)]
    public async Task<IActionResult> GetTrialBalance([FromQuery] Guid? businessUnitId = null, [FromQuery] DateTime? asOfDate = null)
    {
        return Ok(await _mediator.Send(new GetTrialBalanceQuery(GetCurrentUserId(), businessUnitId, asOfDate)));
    }

    [HttpGet("reports/profit-and-loss")]
    [HasPermission(Permissions.FinanceReportsRead)]
    public async Task<IActionResult> GetProfitAndLoss([FromQuery] Guid? businessUnitId = null, [FromQuery] DateTime? startDate = null, [FromQuery] DateTime? endDate = null)
    {
        return Ok(await _mediator.Send(new GetProfitAndLossQuery(GetCurrentUserId(), businessUnitId, startDate, endDate)));
    }

    [HttpGet("reports/vat-summary")]
    [HasPermission(Permissions.FinanceTaxRead)]
    public async Task<IActionResult> GetVatSummary([FromQuery] Guid? businessUnitId = null, [FromQuery] int? year = null, [FromQuery] int? month = null)
    {
        return Ok(await _mediator.Send(new GetVatSummaryQuery(GetCurrentUserId(), businessUnitId, year, month)));
    }

    [HttpGet("reports/vat-return")]
    [HasPermission(Permissions.FinanceTaxRead)]
    public async Task<IActionResult> GetFullVatReturn([FromQuery] Guid? businessUnitId = null, [FromQuery] int? year = null, [FromQuery] int? month = null)
    {
        return Ok(await _mediator.Send(new GetFullVatReturnQuery(GetCurrentUserId(), businessUnitId, year, month)));
    }

    [HttpGet("reports/balance-sheet")]
    [HasPermission(Permissions.FinanceReportsRead)]
    public async Task<IActionResult> GetBalanceSheet([FromQuery] Guid? businessUnitId = null, [FromQuery] DateTime? asOfDate = null)
    {
        return Ok(await _mediator.Send(new GetBalanceSheetQuery(GetCurrentUserId(), businessUnitId, asOfDate)));
    }

    [HttpGet("reports/cash-flow")]
    [HasPermission(Permissions.FinanceReportsRead)]
    public async Task<IActionResult> GetCashFlow([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetCashFlowReportQuery(GetCurrentUserId(), businessUnitId)));
    }

    [HttpGet("reports/budget-variance")]
    [HasPermission(Permissions.FinanceReportsRead)]
    public async Task<IActionResult> GetBudgetVariance([FromQuery] Guid? businessUnitId = null, [FromQuery] int? fiscalYear = null)
    {
        return Ok(await _mediator.Send(new GetBudgetVarianceQuery(GetCurrentUserId(), businessUnitId, fiscalYear)));
    }

    // ── Phase 2: Treasury & Bank Reconciliation ────────────────────────────────

    [HttpGet("transfers")]
    [HasPermission(Permissions.FinanceJournalRead)]
    public async Task<IActionResult> GetCashTransfers([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetCashTransfersQuery(GetCurrentUserId(), businessUnitId)));
    }

    [HttpPost("transfers")]
    [HasPermission(Permissions.FinanceTreasuryManage)]
    public async Task<IActionResult> CreateCashTransfer([FromBody] CreateCashTransferBody body)
    {
        var id = await _mediator.Send(new CreateCashTransferCommand(
            GetCurrentUserId(), body.BusinessUnitId, body.FromFinancialAccountId, body.ToFinancialAccountId, body.AmountTzs, body.ReferenceNote, body.Pin));
        return Ok(new { id, message = "Cash transfer posted to General Ledger" });
    }

    [HttpGet("reconciliations")]
    [HasPermission(Permissions.FinanceReconcile)]
    public async Task<IActionResult> GetReconciliations([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetBankReconciliationsQuery(GetCurrentUserId(), businessUnitId)));
    }

    [HttpPost("reconciliations")]
    [HasPermission(Permissions.FinanceReconcile)]
    public async Task<IActionResult> CreateReconciliation([FromBody] CreateReconciliationBody body)
    {
        var id = await _mediator.Send(new CreateBankReconciliationCommand(
            GetCurrentUserId(), body.BusinessUnitId, body.FinancialAccountId, body.StatementClosingBalanceTzs, body.Lines, body.Notes));
        return Ok(new { id, message = "Bank reconciliation recorded" });
    }

    [HttpPut("reconciliations/{id:guid}")]
    [HasPermission(Permissions.FinanceReconcile)]
    public async Task<IActionResult> UpdateReconciliation(Guid id, [FromBody] UpdateReconciliationBody body)
    {
        await _mediator.Send(new UpdateBankReconciliationCommand(
            id, GetCurrentUserId(), body.StatementClosingBalanceTzs, body.Lines, body.Notes));
        return Ok(new { message = "Bank reconciliation updated" });
    }

    [HttpDelete("reconciliations/{id:guid}")]
    [HasPermission(Permissions.FinanceReconcile)]
    public async Task<IActionResult> DeleteReconciliation(Guid id)
    {
        await _mediator.Send(new DeleteBankReconciliationCommand(id));
        return Ok(new { message = "In-progress bank reconciliation deleted" });
    }

    // ── Phase 2: Accounts Payable (Vendor Bills) ───────────────────────────────

    [HttpGet("vendor-bills")]
    [HasPermission(Permissions.FinanceApRead)]
    public async Task<IActionResult> GetVendorBills([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetVendorBillsQuery(GetCurrentUserId(), businessUnitId)));
    }

    [HttpPost("vendor-bills")]
    [HasPermission(Permissions.FinanceApManage)]
    public async Task<IActionResult> CreateVendorBill([FromBody] CreateVendorBillBody body)
    {
        var id = await _mediator.Send(new CreateVendorBillCommand(
            GetCurrentUserId(), body.BusinessUnitId, body.VendorId, body.Lines, body.DueDate, body.PurchaseOrderId, body.Notes));
        return Ok(new { id, message = "Vendor bill drafted" });
    }

    [HttpPut("vendor-bills/{id:guid}")]
    [HasPermission(Permissions.FinanceApManage)]
    public async Task<IActionResult> UpdateVendorBill(Guid id, [FromBody] UpdateVendorBillBody body)
    {
        await _mediator.Send(new UpdateVendorBillCommand(
            id, GetCurrentUserId(), body.VendorId, body.Lines, body.DueDate, body.Notes));
        return Ok(new { message = "Draft vendor bill updated" });
    }

    [HttpDelete("vendor-bills/{id:guid}")]
    [HasPermission(Permissions.FinanceApManage)]
    public async Task<IActionResult> CancelVendorBill(Guid id, [FromQuery] string? reason = null)
    {
        await _mediator.Send(new CancelVendorBillCommand(id, GetCurrentUserId(), reason));
        return Ok(new { message = "Draft vendor bill cancelled" });
    }

    [HttpPost("vendor-bills/{id:guid}/approve")]
    [HasPermission(Permissions.FinanceApApprove)]
    public async Task<IActionResult> ApproveVendorBill(Guid id, [FromBody] PinOnlyBody? body = null)
    {
        await _mediator.Send(new ApproveVendorBillCommand(id, GetCurrentUserId(), body?.Pin));
        return Ok(new { message = "Vendor bill approved and posted to General Ledger" });
    }

    [HttpPost("vendor-bills/{id:guid}/pay")]
    [HasPermission(Permissions.FinanceApPay)]
    public async Task<IActionResult> PayVendorBill(Guid id, [FromBody] PayVendorBillBody body)
    {
        await _mediator.Send(new PayVendorBillCommand(id, GetCurrentUserId(), body.AmountTzs, body.PaymentMethod, body.FinancialAccountId, body.Reference, body.Pin));
        return Ok(new { message = "Vendor bill payment posted to General Ledger" });
    }

    // ── Phase 3: Asset Depreciation & Bar COGS -> GL ───────────────────────────

    [HttpPost("depreciation/post-gl")]
    [HasPermission(Permissions.FinanceJournalPost)]
    public async Task<IActionResult> RunDepreciationToGl([FromBody] PeriodRunBody body)
    {
        var total = await _mediator.Send(new RunMonthlyDepreciationToGlCommand(GetCurrentUserId(), body.BusinessUnitId, body.Year, body.Month));
        return Ok(new { totalDepreciationTzs = total, message = "Asset depreciation posted to General Ledger" });
    }

    [HttpPost("inventory/post-gl")]
    [HasPermission(Permissions.FinanceJournalPost)]
    public async Task<IActionResult> PostInventoryToGl([FromBody] InventoryGlBody body)
    {
        var entryId = await _mediator.Send(new PostBarInventoryToGlCommand(GetCurrentUserId(), body.BusinessUnitId, body.Reference, body.AmountTzs, body.IsPurchaseReceipt));
        return Ok(new { journalEntryId = entryId, message = "Inventory movement posted to General Ledger" });
    }

    // ── Phase 4: Payroll & Statutory ───────────────────────────────────────────

    [HttpGet("payroll/compensation")]
    [HasPermission(Permissions.FinancePayrollRead)]
    public async Task<IActionResult> GetCompensationProfiles([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetCompensationProfilesQuery(GetCurrentUserId(), businessUnitId)));
    }

    [HttpPost("payroll/compensation")]
    [HasPermission(Permissions.FinancePayrollRun)]
    public async Task<IActionResult> UpsertCompensation([FromBody] UpsertCompensationProfileCommand body)
    {
        var id = await _mediator.Send(body);
        return Ok(new { id, message = "Employee compensation profile saved" });
    }

    [HttpDelete("payroll/compensation/{id:guid}")]
    [HasPermission(Permissions.FinancePayrollRun)]
    public async Task<IActionResult> DeactivateCompensation(Guid id)
    {
        await _mediator.Send(new DeactivateCompensationProfileCommand(id));
        return Ok(new { message = "Employee compensation profile deactivated" });
    }

    [HttpGet("payroll/runs")]
    [HasPermission(Permissions.FinancePayrollRead)]
    public async Task<IActionResult> GetPayrollRuns([FromQuery] Guid? businessUnitId = null)
    {
        return Ok(await _mediator.Send(new GetPayrollRunsQuery(GetCurrentUserId(), businessUnitId)));
    }

    [HttpPost("payroll/runs")]
    [HasPermission(Permissions.FinancePayrollRun)]
    public async Task<IActionResult> CreatePayrollRun([FromBody] PeriodRunBody body)
    {
        var id = await _mediator.Send(new CreatePayrollRunCommand(GetCurrentUserId(), body.BusinessUnitId, body.Year, body.Month));
        return Ok(new { id, message = "Payroll run calculated" });
    }

    [HttpDelete("payroll/runs/{id:guid}")]
    [HasPermission(Permissions.FinancePayrollRun)]
    public async Task<IActionResult> DeleteDraftPayrollRun(Guid id)
    {
        await _mediator.Send(new DeleteDraftPayrollRunCommand(id));
        return Ok(new { message = "Draft payroll run deleted" });
    }

    [HttpPost("payroll/runs/{id:guid}/approve")]
    [HasPermission(Permissions.FinancePayrollApprove)]
    public async Task<IActionResult> ApprovePayrollRun(Guid id, [FromBody] PinOnlyBody? body = null)
    {
        await _mediator.Send(new ApprovePayrollRunCommand(id, GetCurrentUserId(), body?.Pin));
        return Ok(new { message = "Payroll run approved and posted to General Ledger" });
    }

    // ── Phase 5: Budgets & Suppliers (Vendors) ─────────────────────────────────

    [HttpGet("budgets")]
    [HasPermission(Permissions.FinanceReportsRead)]
    public async Task<IActionResult> GetBudgets([FromQuery] Guid? businessUnitId = null, [FromQuery] int? fiscalYear = null)
    {
        return Ok(await _mediator.Send(new GetBudgetsQuery(GetCurrentUserId(), businessUnitId, fiscalYear)));
    }

    [HttpPost("budgets")]
    [HasPermission(Permissions.FinanceBudgetsManage)]
    public async Task<IActionResult> CreateBudget([FromBody] CreateBudgetBody body)
    {
        var id = await _mediator.Send(new CreateBudgetCommand(GetCurrentUserId(), body.BusinessUnitId, body.FiscalYear, body.Name, body.Lines, body.DepartmentId));
        return Ok(new { id, message = "Budget created" });
    }

    [HttpPut("budgets/{id:guid}")]
    [HasPermission(Permissions.FinanceBudgetsManage)]
    public async Task<IActionResult> UpdateBudget(Guid id, [FromBody] UpdateBudgetBody body)
    {
        await _mediator.Send(new UpdateBudgetCommand(id, body.Name, body.Lines, body.DepartmentId));
        return Ok(new { message = "Budget updated" });
    }

    [HttpDelete("budgets/{id:guid}")]
    [HasPermission(Permissions.FinanceBudgetsManage)]
    public async Task<IActionResult> DeleteBudget(Guid id)
    {
        await _mediator.Send(new DeleteBudgetCommand(id));
        return Ok(new { message = "Budget deleted" });
    }

    [HttpGet("vendors")]
    [HasPermission(Permissions.FinanceRequestReadOwn)]
    public async Task<IActionResult> GetVendors([FromQuery] Guid? businessUnitId = null, [FromQuery] string? category = null)
    {
        return Ok(await _mediator.Send(new GetFinanceVendorsQuery(businessUnitId, category)));
    }

    [HttpPost("vendors")]
    [HasPermission(Permissions.FinanceApManage)]
    public async Task<IActionResult> CreateVendor([FromBody] CreateFinanceVendorBody body)
    {
        var created = await _mediator.Send(new CreateFinanceVendorCommand(
            body.Name,
            body.Category,
            body.Phone,
            body.ContactPerson,
            body.TinNumber,
            body.VrnNumber,
            body.Email,
            body.Address,
            body.BusinessUnitId));
        return Ok(created);
    }

    [HttpPut("vendors/{id:guid}")]
    [HasPermission(Permissions.FinanceApManage)]
    public async Task<IActionResult> UpdateVendor(Guid id, [FromBody] UpdateFinanceVendorBody body)
    {
        var updated = await _mediator.Send(new UpdateFinanceVendorCommand(
            id,
            body.Name,
            body.Category,
            body.Phone,
            body.ContactPerson,
            body.TinNumber,
            body.VrnNumber,
            body.Email,
            body.Address));
        return Ok(updated);
    }

    [HttpDelete("vendors/{id:guid}")]
    [HasPermission(Permissions.FinanceApManage)]
    public async Task<IActionResult> DeleteVendor(Guid id)
    {
        await _mediator.Send(new DeleteFinanceVendorCommand(id));
        return Ok(new { message = "Vendor deactivated" });
    }
}

public record UpdateFinanceRequestBody(
    string Title,
    string PlainCategory,
    decimal AmountTzs,
    string? Description = null,
    string? PayeeName = null,
    Guid? VendorId = null,
    string? AttachmentUrl = null,
    DateTime? ImprestDueDate = null
);

public record CreateChartOfAccountBody(
    Guid BusinessUnitId,
    string AccountCode,
    string Name,
    AccountCategory Category,
    NormalBalance NormalBalance,
    string? PlainLabel = null,
    Guid? ParentAccountId = null
);

public record UpdateChartOfAccountBody(
    string Name,
    string? PlainLabel = null,
    Guid? ParentAccountId = null,
    bool IsActive = true
);

public record CreateFinancialAccountBody(
    Guid BusinessUnitId,
    string Name,
    FinancialAccountType AccountType,
    Guid ChartOfAccountId,
    string? AccountNumber = null,
    string? BankOrProvider = null,
    string CurrencyCode = "TZS"
);

public record UpdateFinancialAccountBody(
    string Name,
    string? AccountNumber = null,
    string? BankOrProvider = null,
    bool IsActive = true
);

public record UpdateReconciliationBody(
    decimal StatementClosingBalanceTzs,
    List<BankReconciliationLineInput> Lines,
    string? Notes = null
);

public record UpdateVendorBillBody(
    Guid VendorId,
    List<VendorBillLineInput> Lines,
    DateTime? DueDate = null,
    string? Notes = null
);

public record UpdateBudgetBody(
    string Name,
    List<BudgetLineInput> Lines,
    Guid? DepartmentId = null
);

public record UpdateFinanceVendorBody(
    string Name,
    string Category = "BeverageSupplier",
    string? Phone = null,
    string? ContactPerson = null,
    string? TinNumber = null,
    string? VrnNumber = null,
    string? Email = null,
    string? Address = null
);

public record CreateFinanceVendorBody(
    string Name,
    string Category = "BeverageSupplier",
    string? Phone = null,
    string? ContactPerson = null,
    string? TinNumber = null,
    string? VrnNumber = null,
    string? Email = null,
    string? Address = null,
    Guid? BusinessUnitId = null
);

public record PinOnlyBody(string? Pin = null);
public record CreateCashTransferBody(Guid BusinessUnitId, Guid FromFinancialAccountId, Guid ToFinancialAccountId, decimal AmountTzs, string? ReferenceNote = null, string? Pin = null);
public record CreateReconciliationBody(Guid BusinessUnitId, Guid FinancialAccountId, decimal StatementClosingBalanceTzs, List<BankReconciliationLineInput> Lines, string? Notes = null);
public record CreateVendorBillBody(Guid BusinessUnitId, Guid VendorId, List<VendorBillLineInput> Lines, DateTime? DueDate = null, Guid? PurchaseOrderId = null, string? Notes = null);
public record PayVendorBillBody(decimal AmountTzs, string PaymentMethod, Guid? FinancialAccountId = null, string? Reference = null, string? Pin = null);
public record PeriodRunBody(Guid BusinessUnitId, int Year, int Month);
public record InventoryGlBody(Guid BusinessUnitId, string Reference, decimal AmountTzs, bool IsPurchaseReceipt);
public record CreateBudgetBody(Guid BusinessUnitId, int FiscalYear, string Name, List<BudgetLineInput> Lines, Guid? DepartmentId = null);

public record SubmitFinanceRequestBody(
    Guid BusinessUnitId,
    FinanceRequestType RequestType,
    string Title,
    string PlainCategory,
    decimal AmountTzs,
    string? Description = null,
    string? PayeeName = null,
    Guid? VendorId = null,
    string? AttachmentUrl = null,
    DateTime? ImprestDueDate = null
);

public record ApprovalDecisionBody(bool Approve, string? RejectionReason = null, string? Pin = null);
public record AccountantVerifyBody(bool Approve, Guid? ChartOfAccountId = null, Guid? TaxCodeId = null, Guid? FinancialAccountId = null, string? RejectionReason = null, string? Pin = null);
public record FinalApprovalBody(bool Approve, string? Pin = null, string? RejectionReason = null);
public record DisburseVoucherBody(string PaymentMethod, Guid? FinancialAccountId = null, string? PaymentReference = null, string? Pin = null);
public record RetireImprestBody(List<RetireImprestLineInput> Lines, decimal ReturnedCashTzs = 0m);
public record ClosePeriodBody(string? Pin = null);
