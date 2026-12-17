namespace Magique.Domain.Enums;

public enum AccountCategory
{
    Asset = 1,
    Liability = 2,
    Equity = 3,
    Revenue = 4,
    Expense = 5
}

public enum NormalBalance
{
    Debit = 1,
    Credit = 2
}

public enum FiscalPeriodStatus
{
    Open = 1,
    SoftClosed = 2,
    Locked = 3
}

public enum JournalEntryStatus
{
    Draft = 1,
    Posted = 2,
    Reversed = 3
}

public enum TaxType
{
    Vat = 1,
    WithholdingTax = 2,
    Exempt = 3,
    ZeroRated = 4
}

public enum FinancialAccountType
{
    CashTill = 1,
    PettyCash = 2,
    BankAccount = 3,
    MobileMoney = 4
}

public enum FinanceRequestType
{
    PaymentVoucher = 1,
    ImprestAdvance = 2,
    ExpenseClaim = 3,
    PurchaseRequisition = 4,
    SalaryAdvance = 5,
    BillingRequest = 6
}

public enum FinanceRequestStatus
{
    Submitted = 1,
    DeptApproved = 2,
    AccountantVerified = 3,
    FinalApproved = 4,
    Disbursed = 5,
    PendingRetirement = 6,
    Retired = 7,
    Rejected = 8,
    Cancelled = 9
}

public enum ReconciliationStatus
{
    InProgress = 1,
    Reconciled = 2
}

public enum PurchaseOrderStatus
{
    Draft = 1,
    Approved = 2,
    Received = 3,
    Billed = 4,
    Cancelled = 5
}

public enum VendorBillStatus
{
    Draft = 1,
    Approved = 2,
    PartiallyPaid = 3,
    Paid = 4,
    Overdue = 5,
    Cancelled = 6
}

public enum PayrollRunStatus
{
    Draft = 1,
    Approved = 2,
    Paid = 3
}

