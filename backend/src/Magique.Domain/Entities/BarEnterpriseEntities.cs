using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Per-venue configurable thresholds for the Revenue Protection Centre.
/// </summary>
public class BarRevenueProtectionConfig
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public int CashReminderMinutes { get; set; } = 10;
    public int SupervisorAlertMinutes { get; set; } = 20;
    public int ManagerAlertMinutes { get; set; } = 30;
    public decimal MaxCashHoldTzs { get; set; } = 200_000m;
    public bool BlockShiftCloseWithUnresolvedCash { get; set; } = true;
    public int OpenTabMaxMinutes { get; set; } = 240;
    public int EmergencyShiftAlertThresholdPerWeek { get; set; } = 5;
    public DateTime UpdatedAtUtc { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Revenue Protection Centre investigation / anomaly record.
/// Alerts create investigation records and never automatically establish employee guilt.
/// </summary>
public class BarRevenueInvestigation
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string CaseCode { get; set; } = string.Empty; // e.g. RPC-20261217-0001
    public string RuleCode { get; set; } = string.Empty; // e.g. CASH_HOLD_TIMEOUT, PARTIAL_HANDOVER, DUPLICATE_REF
    public BarAlertSeverity Severity { get; set; } = BarAlertSeverity.Warning;
    public BarInvestigationStatus Status { get; set; } = BarInvestigationStatus.Open;
    public string Title { get; set; } = string.Empty;
    public string Description { get; set; } = string.Empty;
    public decimal AmountImpactTzs { get; set; }
    public Guid? SubjectUserId { get; set; }
    public string? SubjectUserName { get; set; }
    public string? RelatedEntityType { get; set; }
    public Guid? RelatedEntityId { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? ResolvedAtUtc { get; set; }
    public Guid? ResolvedByUserId { get; set; }
    public string? ResolutionNotes { get; set; }
}

/// <summary>
/// Venue manager daily financial and operational sign-off with PIN confirmation.
/// </summary>
public class BarDailyReportSignOff
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public DateTime ReportDateUtc { get; set; } // Date-only UTC (00:00:00Z)
    public Guid SignedByUserId { get; set; }
    public string SignedByName { get; set; } = string.Empty;
    public DateTime SignedAtUtc { get; set; } = DateTime.UtcNow;
    public decimal TotalSalesTzs { get; set; }
    public decimal CashConfirmedTzs { get; set; }
    public decimal MobileConfirmedTzs { get; set; }
    public decimal CashWithStaffTzs { get; set; }
    public decimal OutstandingBillsTzs { get; set; }
    public decimal StockShortageCostTzs { get; set; }
    public decimal CashDiscrepancyTzs { get; set; }
    public string? Notes { get; set; }
}

/// <summary>
/// Inter-venue or central warehouse -> venue store stock transfer with dispatch & receipt accountability.
/// </summary>
public class BarInterVenueTransfer
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string TransferCode { get; set; } = string.Empty; // e.g. IVT-20261217-0001
    public Guid FromBusinessUnitId { get; set; }
    public Guid ToBusinessUnitId { get; set; }
    public Guid SourceProductId { get; set; }
    public Guid? DestinationProductId { get; set; }
    public string ProductCode { get; set; } = string.Empty;
    public string ProductName { get; set; } = string.Empty;
    public int QuantityUnits { get; set; }
    public BarRestockStatus Status { get; set; } = BarRestockStatus.Pending;
    public Guid RequestedByUserId { get; set; }
    public string RequestedByName { get; set; } = string.Empty;
    public Guid? DispatchedByUserId { get; set; }
    public string? DispatchedByName { get; set; }
    public Guid? ReceivedByUserId { get; set; }
    public string? ReceivedByName { get; set; }
    public string? Notes { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? DispatchedAtUtc { get; set; }
    public DateTime? ReceivedAtUtc { get; set; }
}

/// <summary>
/// Manager-PIN-approved standalone inventory adjustment separated from breakage and shift audits.
/// </summary>
public class BarStockAdjustment
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid? BarStationId { get; set; }
    public Guid BarProductId { get; set; }
    public string AdjustmentCode { get; set; } = string.Empty; // e.g. ADJ-20261217-0001
    public int DeltaUnits { get; set; }
    public decimal CostImpactTzs { get; set; }
    public string Reason { get; set; } = string.Empty;
    public Guid ApprovedByUserId { get; set; }
    public string ApprovedByName { get; set; } = string.Empty;
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Idempotency ledger ensuring offline till transactions synchronize exactly once.
/// </summary>
public class BarOfflineSyncRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid? StationId { get; set; }
    public string DeviceId { get; set; } = string.Empty;
    public string ClientTransactionId { get; set; } = string.Empty;
    public string OperationType { get; set; } = string.Empty;
    public Guid? ResultEntityId { get; set; }
    public string Status { get; set; } = "Applied";
    public string? ErrorMessage { get; set; }
    public DateTime ClientTimestampUtc { get; set; }
    public DateTime ProcessedAtUtc { get; set; } = DateTime.UtcNow;
}
