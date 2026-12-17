using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class BarCashCustody
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid OrderId { get; set; }
    public Guid CollectorId { get; set; }
    public decimal Amount { get; set; }
    public string PaymentMethod { get; set; } = "Cash";
    public string? ReferenceCode { get; set; }
    public BarCashCustodyStatus Status { get; set; } = BarCashCustodyStatus.Collected;
    public DateTime CollectedAt { get; set; } = DateTime.UtcNow;
    public Guid? BatchId { get; set; }
    public DateTime? SubmittedAt { get; set; }
    public Guid? CashierId { get; set; }
    public DateTime? ReceivedAt { get; set; }
    public decimal Received { get; set; }
    public decimal DiscrepancyAmount { get; set; }
    public DateTime? ReversedAt { get; set; }
    public Guid? ReversedByUserId { get; set; }
    public string? ReversalReason { get; set; }
    public string? ClientRequestId { get; set; }
}

public class BarDuty
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid StationId { get; set; }
    public Guid EmployeeId { get; set; }
    public Guid ManagerId { get; set; }
    public BarShiftScheduleType ShiftType { get; set; } = BarShiftScheduleType.Evening;
    public bool IsEmergency { get; set; }
    public UserRole? AssignedRole { get; set; }
    public string Reason { get; set; } = "";
    public DateTime FromUtc { get; set; }
    public DateTime UntilUtc { get; set; }
    public DateTime? AcceptedAt { get; set; }
    public DateTime? ExtendedUntilUtc { get; set; }
    public Guid? ExtendedByManagerId { get; set; }
    public string? ExtensionReason { get; set; }
}

public class BarCounterPolicy
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid? BusinessUnitId { get; set; }
    public Guid StationId { get; set; }
    public Guid ManagerId { get; set; }
    public BarPolicyScope Scope { get; set; } = BarPolicyScope.CounterTemporary;
    public string Mode { get; set; } = "";
    public string? Preset { get; set; }
    public decimal? DepositMinPercent { get; set; }
    public string Reason { get; set; } = "";
    public DateTime FromUtc { get; set; }
    public DateTime? UntilUtc { get; set; }
}
