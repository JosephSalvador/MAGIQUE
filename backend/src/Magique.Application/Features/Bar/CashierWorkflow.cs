namespace Magique.Application.Features.Bar;

/// <summary>Durable cashier workflow documents stored in the existing synced settings ledger.</summary>
public sealed class CashierWorkflow
{
    public HashSet<Guid> AppliedCommands { get; set; } = [];
    public Dictionary<Guid, Guid> AccountAliases { get; set; } = [];
    public List<CashierAccount> Accounts { get; set; } = [];
    public List<CashierSubmission> Submissions { get; set; } = [];
    public List<CashierApproval> Requests { get; set; } = [];
    public List<CashierReceipt> Receipts { get; set; } = [];
    public List<CashierAudit> Audit { get; set; } = [];
    public List<CashierWorkClose> Closures { get; set; } = [];
    public List<CashierDebtAllocation> DebtAllocations { get; set; } = [];
}
public record CashierAccount(Guid Id, string Name);
public sealed class CashierSubmission
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid WaiterId { get; set; }
    public string WaiterName { get; set; } = "";
    public Guid CashierId { get; set; }
    public string CashierName { get; set; } = "";
    public string Status { get; set; } = "Open";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? ClosedAt { get; set; }
    public decimal Difference { get; set; }
    public List<CashierReceipt> Entries { get; set; } = [];
}
public sealed class CashierApproval
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ClientRequestId { get; set; }
    public string Type { get; set; } = "";
    public Guid RequestedBy { get; set; }
    public string RequestedByName { get; set; } = "";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public Guid? SubmissionId { get; set; }
    public Guid? ResourceId { get; set; }
    public Guid? AccountId { get; set; }
    public List<Guid> OrderIds { get; set; } = [];
    public decimal Amount { get; set; }
    public string Reason { get; set; } = "";
    public string Status { get; set; } = "Pending";
    public Guid? DecidedBy { get; set; }
    public string? DecidedByName { get; set; }
    public DateTime? DecidedAt { get; set; }
    public string? Decision { get; set; }
    public decimal? ExpectedDifference { get; set; }
}
public record CashierReceipt(Guid Id, Guid ClientRequestId, Guid CashierId, string CashierName,
    Guid? WaiterId, string? WaiterName, string Kind, string Method, decimal Amount,
    string? Reference, string? AccountName, DateTime CreatedAt, Guid? SubmissionId = null,
    decimal Unallocated = 0, Guid? AccountId = null);
public record CashierAudit(Guid ActorId, string ActorName, string Action, Guid ResourceId, DateTime CreatedAt);
public record CashierWorkClose(Guid Id, Guid CashierId, string CashierName, DateTime FromUtc, DateTime ToUtc);
public record CashierDebtAllocation(Guid PaymentId, Guid CreditId, Guid AccountId, decimal Amount);

public static class CashierRules
{
    public static decimal Difference(decimal outstandingBills, decimal excessReceived) => outstandingBills - excessReceived;
    public static bool IsAmount(decimal amount) => amount > 0 && decimal.Round(amount, 2) == amount;
    public static string AccountName(string? name)
    {
        var value = string.Join(" ", (name ?? "").Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries));
        if (value.Length is < 1 or > 150) throw new InvalidOperationException("Enter an account name (maximum 150 characters).");
        return value;
    }
    public static string PaymentMethod(string? value) => value is "Cash" or "M-Pesa" or "Mixx by Yas" or "Airtel Money" or "Card"
        ? value : throw new InvalidOperationException("Choose a valid payment method.");
}

public record BarAdvanceAccount(Guid Id, string FullName, string? PhoneNumber, decimal BalanceTzs, DateTime CreatedAtUtc, DateTime UpdatedAtUtc);
