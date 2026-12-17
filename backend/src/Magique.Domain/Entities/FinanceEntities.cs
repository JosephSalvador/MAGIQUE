using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class ChartOfAccount
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string AccountCode { get; set; } = string.Empty;
    public string Name { get; set; } = string.Empty;
    public string? PlainLabel { get; set; } // Plain-language label for non-accountants (e.g. "Fuel & Transport")
    public AccountCategory Category { get; set; }
    public NormalBalance NormalBalance { get; set; }
    public Guid? ParentAccountId { get; set; }
    public bool IsSystemAccount { get; set; } = false;
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class FiscalPeriod
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public int Year { get; set; }
    public int Month { get; set; }
    public string Name { get; set; } = string.Empty; // e.g. "2026-12"
    public DateTime StartDate { get; set; }
    public DateTime EndDate { get; set; }
    public FiscalPeriodStatus Status { get; set; } = FiscalPeriodStatus.Open;
    public Guid? ClosedByUserId { get; set; }
    public DateTime? ClosedAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class TaxCode
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string Code { get; set; } = string.Empty; // e.g. "VAT18", "WHT5", "EXEMPT"
    public string Name { get; set; } = string.Empty;
    public TaxType TaxType { get; set; } = TaxType.Vat;
    public decimal RatePercent { get; set; } = 18m;
    public Guid? OutputAccountId { get; set; }
    public Guid? InputAccountId { get; set; }
    public bool IsDefault { get; set; } = false;
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class FinancialAccount
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string Name { get; set; } = string.Empty; // e.g. "CRDB Main Account", "M-Pesa Lipa", "HQ Petty Cash"
    public FinancialAccountType AccountType { get; set; } = FinancialAccountType.BankAccount;
    public string? AccountNumber { get; set; }
    public string? BankOrProvider { get; set; }
    public string CurrencyCode { get; set; } = "TZS";
    public Guid ChartOfAccountId { get; set; }
    public decimal CurrentBalanceTzs { get; set; } = 0m;
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class JournalEntry
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string EntryNumber { get; set; } = string.Empty; // JV-MQ-MEDIA-2612-0001
    public DateTime EntryDate { get; set; } = DateTime.UtcNow;
    public Guid? FiscalPeriodId { get; set; }
    public string SourceType { get; set; } = "Manual"; // TaxInvoice, PaymentRecord, CreditNote, PaymentVoid, FinanceRequest, Manual
    public Guid? SourceEntityId { get; set; }
    public string? ReferenceNumber { get; set; }
    public string Description { get; set; } = string.Empty;
    public JournalEntryStatus Status { get; set; } = JournalEntryStatus.Posted;
    public string CurrencyCode { get; set; } = "TZS";
    public decimal ExchangeRate { get; set; } = 1m;
    public Guid? CreatedByUserId { get; set; }
    public Guid? PostedByUserId { get; set; }
    public DateTime? PostedAt { get; set; }
    public Guid? ReversedEntryId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<JournalLine> Lines { get; set; } = new List<JournalLine>();
}

public class JournalLine
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid JournalEntryId { get; set; }
    public JournalEntry? JournalEntry { get; set; }
    public Guid ChartOfAccountId { get; set; }
    public ChartOfAccount? ChartOfAccount { get; set; }
    public string? Description { get; set; }
    public decimal DebitTzs { get; set; } = 0m;
    public decimal CreditTzs { get; set; } = 0m;
    public Guid? DepartmentId { get; set; }
    public string? CostCenter { get; set; }
}

public class FinanceRequest
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string RequestNumber { get; set; } = string.Empty; // PV-..., IMP-..., EXP-..., PR-..., SAL-...
    public FinanceRequestType RequestType { get; set; }
    public FinanceRequestStatus Status { get; set; } = FinanceRequestStatus.Submitted;

    public Guid BusinessUnitId { get; set; }
    public Guid? DepartmentId { get; set; }
    public string DepartmentName { get; set; } = string.Empty;

    public Guid RequesterUserId { get; set; }
    public string RequesterName { get; set; } = string.Empty;

    public string Title { get; set; } = string.Empty;
    public string PlainCategory { get; set; } = string.Empty; // e.g. "Fuel & Transport", "Supplier Payment"
    public string? Description { get; set; }
    public string? PayeeName { get; set; }
    public Guid? VendorId { get; set; }

    public decimal AmountTzs { get; set; }
    public string CurrencyCode { get; set; } = "TZS";
    public string? AttachmentUrl { get; set; }

    // Accountant Coding & Execution
    public Guid? ChartOfAccountId { get; set; }
    public Guid? TaxCodeId { get; set; }
    public Guid? FinancialAccountId { get; set; }
    public bool RequiresFinalApproval { get; set; } = false;

    // Maker-Checker Audit Trail
    public Guid? DeptApproverUserId { get; set; }
    public DateTime? DeptApprovedAt { get; set; }
    public Guid? AccountantVerifierUserId { get; set; }
    public DateTime? AccountantVerifiedAt { get; set; }
    public Guid? FinalApproverUserId { get; set; }
    public DateTime? FinalApprovedAt { get; set; }
    public Guid? DisbursedByUserId { get; set; }
    public DateTime? DisbursedAt { get; set; }

    public string? PaymentMethod { get; set; }
    public string? PaymentReference { get; set; }
    public Guid? JournalEntryId { get; set; }

    public string? RejectionReason { get; set; }
    public Guid? RejectedByUserId { get; set; }

    // Imprest Retirement Tracking
    public DateTime? ImprestDueDate { get; set; }
    public decimal RetiredAmountTzs { get; set; } = 0m;
    public decimal ReturnedCashTzs { get; set; } = 0m;
    public DateTime? RetiredAt { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<ImprestRetirementLine> RetirementLines { get; set; } = new List<ImprestRetirementLine>();
}

public class ImprestRetirementLine
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid FinanceRequestId { get; set; }
    public FinanceRequest? FinanceRequest { get; set; }
    public string Description { get; set; } = string.Empty;
    public string? ReceiptNumber { get; set; }
    public decimal AmountTzs { get; set; }
    public string? AttachmentUrl { get; set; }
    public Guid? ChartOfAccountId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
