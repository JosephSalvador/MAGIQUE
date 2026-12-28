namespace Magique.Application.Features.Bar;

/// <summary>Durable Manager operational workflow documents stored in the synced settings ledger.</summary>
public sealed class ManagerWorkflow
{
    public HashSet<Guid> AppliedCommands { get; set; } = [];
    public List<ManagerWaiterRequest> WaiterRequests { get; set; } = [];
    public List<StaffDebtRecord> StaffDebts { get; set; } = [];
    public List<ManagerShiftExtension> ShiftExtensions { get; set; } = [];
    public List<ManagerAudit> Audit { get; set; } = [];
}

public sealed class ManagerWaiterRequest
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid ClientRequestId { get; set; }
    public string Reference { get; set; } = "";
    public string Type { get; set; } = "VoidItem"; // VoidItem | Discount | MoveTable | ChangeWaiter
    public Guid OrderId { get; set; }
    public string OrderNumber { get; set; } = "";
    public Guid? OrderItemId { get; set; }
    public string? ItemName { get; set; }
    public decimal AmountTzs { get; set; }
    public string? NewTableLabel { get; set; }
    public Guid? NewWaiterId { get; set; }
    public string? NewWaiterName { get; set; }
    public string Reason { get; set; } = "";
    public string Status { get; set; } = "Pending"; // Pending | Approved | Rejected
    public Guid RequestedBy { get; set; }
    public string RequestedByName { get; set; } = "";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public Guid? DecidedBy { get; set; }
    public string? DecidedByName { get; set; }
    public DateTime? DecidedAt { get; set; }
    public string? Decision { get; set; }
}

public sealed class StaffDebtRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Number { get; set; } = "";
    public Guid StaffId { get; set; }
    public string StaffName { get; set; } = "";
    public string StaffRole { get; set; } = "";
    public string SourceType { get; set; } = "CashierShortage"; // CashierShortage | StockShortage | Damage | Other
    public Guid? SourceApprovalId { get; set; }
    public decimal OriginalAmountTzs { get; set; }
    public decimal PaidAmountTzs { get; set; }
    public decimal WrittenOffAmountTzs { get; set; }
    public decimal RemainingAmountTzs => Math.Max(0, OriginalAmountTzs - PaidAmountTzs - WrittenOffAmountTzs);
    public string Reason { get; set; } = "";
    public string Status { get; set; } = "Open"; // Open | Settled | WrittenOff
    public Guid CreatedBy { get; set; }
    public string CreatedByName { get; set; } = "";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public List<StaffDebtEntry> Entries { get; set; } = [];
}

public sealed record StaffDebtEntry(
    Guid Id,
    string Kind, // Charge | Payment | WriteOff
    string Method,
    decimal AmountTzs,
    string? Reference,
    string Reason,
    Guid ActorId,
    string ActorName,
    DateTime CreatedAt);

public sealed record ManagerShiftExtension(
    Guid Id,
    Guid StaffId,
    string StaffName,
    int AddedMinutes,
    DateTime ExtendedUntilUtc,
    string Reason,
    Guid ApprovedBy,
    string ApprovedByName,
    DateTime CreatedAt);

public sealed record ManagerAudit(
    Guid ActorId,
    string ActorName,
    string Source,
    string Action,
    Guid ResourceId,
    string Summary,
    DateTime CreatedAt);
