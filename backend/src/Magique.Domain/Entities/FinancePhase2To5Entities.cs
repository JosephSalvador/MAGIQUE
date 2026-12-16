using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

// ── Phase 2: Cash & Treasury Management ────────────────────────────────────────

public class CashTransfer
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string TransferNumber { get; set; } = string.Empty;
    public Guid FromFinancialAccountId { get; set; }
    public Guid ToFinancialAccountId { get; set; }
    public decimal AmountTzs { get; set; }
    public DateTime TransferDate { get; set; } = DateTime.UtcNow;
    public string? ReferenceNote { get; set; }
    public Guid? JournalEntryId { get; set; }
    public Guid CreatedByUserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class BankReconciliation
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid FinancialAccountId { get; set; }
    public DateTime StatementDate { get; set; } = DateTime.UtcNow;
    public decimal StatementClosingBalanceTzs { get; set; }
    public decimal BookBalanceTzs { get; set; }
    public decimal VarianceTzs { get; set; }
    public ReconciliationStatus Status { get; set; } = ReconciliationStatus.InProgress;
    public Guid? ReconciledByUserId { get; set; }
    public DateTime? ReconciledAt { get; set; }
    public string? Notes { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<BankReconciliationLine> Lines { get; set; } = new List<BankReconciliationLine>();
}

public class BankReconciliationLine
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BankReconciliationId { get; set; }
    public BankReconciliation? BankReconciliation { get; set; }
    public DateTime TransactionDate { get; set; }
    public string Description { get; set; } = string.Empty;
    public string? Reference { get; set; }
    public decimal AmountTzs { get; set; }
    public bool IsMatched { get; set; } = false;
    public string? MatchedEntityType { get; set; }
    public Guid? MatchedEntityId { get; set; }
}

// ── Phase 2: Procurement & Accounts Payable (AP) ───────────────────────────────

public class PurchaseOrder
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string PoNumber { get; set; } = string.Empty;
    public Guid VendorId { get; set; }
    public Vendor? Vendor { get; set; }
    public DateTime OrderDate { get; set; } = DateTime.UtcNow;
    public DateTime? ExpectedDate { get; set; }
    public PurchaseOrderStatus Status { get; set; } = PurchaseOrderStatus.Draft;
    public decimal TotalTzs { get; set; }
    public string? Notes { get; set; }
    public Guid CreatedByUserId { get; set; }
    public Guid? ApprovedByUserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<PurchaseOrderLine> Lines { get; set; } = new List<PurchaseOrderLine>();
}

public class PurchaseOrderLine
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid PurchaseOrderId { get; set; }
    public PurchaseOrder? PurchaseOrder { get; set; }
    public string Description { get; set; } = string.Empty;
    public int Quantity { get; set; }
    public decimal UnitCostTzs { get; set; }
    public Guid? ChartOfAccountId { get; set; }
    public decimal LineTotalTzs => Quantity * UnitCostTzs;
}

public class VendorBill
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string BillNumber { get; set; } = string.Empty;
    public Guid VendorId { get; set; }
    public Vendor? Vendor { get; set; }
    public Guid? PurchaseOrderId { get; set; }
    public DateTime IssueDate { get; set; } = DateTime.UtcNow;
    public DateTime DueDate { get; set; } = DateTime.UtcNow.AddDays(30);
    public VendorBillStatus Status { get; set; } = VendorBillStatus.Draft;

    public decimal SubtotalTzs { get; set; }
    public decimal InputVatTzs { get; set; }
    public decimal WhtTzs { get; set; }
    public decimal GrandTotalTzs { get; set; }
    public decimal AmountPaidTzs { get; set; }
    public decimal BalanceDueTzs => Math.Max(0m, (GrandTotalTzs - WhtTzs) - AmountPaidTzs);

    public Guid? JournalEntryId { get; set; }
    public Guid CreatedByUserId { get; set; }
    public Guid? ApprovedByUserId { get; set; }
    public string? Notes { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<VendorBillLine> Lines { get; set; } = new List<VendorBillLine>();
    public ICollection<VendorPayment> Payments { get; set; } = new List<VendorPayment>();
}

public class VendorBillLine
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid VendorBillId { get; set; }
    public VendorBill? VendorBill { get; set; }
    public string Description { get; set; } = string.Empty;
    public int Quantity { get; set; } = 1;
    public decimal UnitCostTzs { get; set; }
    public bool ApplyInputVat { get; set; } = true;
    public decimal WhtRatePercent { get; set; } = 0m;
    public Guid? ChartOfAccountId { get; set; }

    public decimal SubtotalTzs => Quantity * UnitCostTzs;
    public decimal VatTzs => ApplyInputVat ? Math.Round(SubtotalTzs * 0.18m, 2, MidpointRounding.AwayFromZero) : 0m;
    public decimal WhtTzs => WhtRatePercent > 0 ? Math.Round(SubtotalTzs * (WhtRatePercent / 100m), 2, MidpointRounding.AwayFromZero) : 0m;
}

public class VendorPayment
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid VendorBillId { get; set; }
    public VendorBill? VendorBill { get; set; }
    public Guid? FinancialAccountId { get; set; }
    public decimal AmountTzs { get; set; }
    public DateTime PaymentDate { get; set; } = DateTime.UtcNow;
    public string PaymentMethod { get; set; } = "Bank Transfer";
    public string? Reference { get; set; }
    public Guid? JournalEntryId { get; set; }
    public Guid PaidByUserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

// ── Phase 4: Payroll & Statutory Deductions ────────────────────────────────────

public class EmployeeCompensationProfile
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid EmployeeUserId { get; set; }
    public string EmployeeName { get; set; } = string.Empty;
    public decimal BasicSalaryTzs { get; set; }
    public decimal HousingAllowanceTzs { get; set; } = 0m;
    public decimal TransportAllowanceTzs { get; set; } = 0m;
    public decimal OtherAllowanceTzs { get; set; } = 0m;
    public decimal NssfEmployeePercent { get; set; } = 10m;
    public decimal NssfEmployerPercent { get; set; } = 10m;
    public decimal SdlPercent { get; set; } = 3.5m;
    public bool IsActive { get; set; } = true;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

public class PayrollRun
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string RunNumber { get; set; } = string.Empty;
    public int Year { get; set; }
    public int Month { get; set; }
    public PayrollRunStatus Status { get; set; } = PayrollRunStatus.Draft;

    public decimal TotalGrossTzs { get; set; }
    public decimal TotalPayeTzs { get; set; }
    public decimal TotalNssfEmployeeTzs { get; set; }
    public decimal TotalNssfEmployerTzs { get; set; }
    public decimal TotalSdlTzs { get; set; }
    public decimal TotalAdvanceDeductionsTzs { get; set; }
    public decimal TotalNetPayTzs { get; set; }

    public Guid? JournalEntryId { get; set; }
    public Guid CreatedByUserId { get; set; }
    public Guid? ApprovedByUserId { get; set; }
    public DateTime? ApprovedAt { get; set; }
    public DateTime? PaidAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<PayrollPayslip> Payslips { get; set; } = new List<PayrollPayslip>();
}

public class PayrollPayslip
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid PayrollRunId { get; set; }
    public PayrollRun? PayrollRun { get; set; }
    public Guid EmployeeUserId { get; set; }
    public string EmployeeName { get; set; } = string.Empty;
    public decimal BasicSalaryTzs { get; set; }
    public decimal AllowancesTzs { get; set; }
    public decimal GrossPayTzs { get; set; }
    public decimal NssfEmployeeTzs { get; set; }
    public decimal TaxablePayTzs { get; set; }
    public decimal PayeTzs { get; set; }
    public decimal SalaryAdvanceDeductionTzs { get; set; }
    public decimal NetPayTzs { get; set; }
}

// ── Phase 5: Budgeting & Cost Centers ──────────────────────────────────────────

public class Budget
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public int FiscalYear { get; set; }
    public string Name { get; set; } = string.Empty;
    public Guid? DepartmentId { get; set; }
    public bool IsApproved { get; set; } = false;
    public Guid CreatedByUserId { get; set; }
    public Guid? ApprovedByUserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<BudgetLine> Lines { get; set; } = new List<BudgetLine>();
}

public class BudgetLine
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BudgetId { get; set; }
    public Budget? Budget { get; set; }
    public Guid ChartOfAccountId { get; set; }
    public ChartOfAccount? ChartOfAccount { get; set; }
    public decimal AnnualLimitTzs { get; set; }
}
