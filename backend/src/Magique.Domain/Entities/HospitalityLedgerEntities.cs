using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Immutable hospitality stock ledger capturing every receipt, transfer, recipe depletion, and audit variance.
/// </summary>
public class BarStockMovement
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid BarProductId { get; set; }
    public Guid? LocationId { get; set; }
    public BarStockMovementType MovementType { get; set; }

    public int DeltaMainStoreUnits { get; set; }
    public int DeltaFrontBarUnits { get; set; }
    public int DeltaOpenMl { get; set; }

    public int BalanceMainStoreAfter { get; set; }
    public int BalanceFrontBarAfter { get; set; }
    public int BalanceOpenMlAfter { get; set; }

    public decimal UnitCostTzs { get; set; }
    public Guid? PerformedByUserId { get; set; }
    public string? ReferenceCode { get; set; } // e.g. GRN ref or BarOrder number
    public Guid? ReferenceEntityId { get; set; } // e.g. BarOrder.Id
    public string? Notes { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Persisted hospitality POS order connecting drink sales, bartender accountability, and optional invoice tabs.
/// </summary>
public class BarOrder
{
    public decimal CashInTransitTzs { get; set; }
    public Guid Id { get; set; } = Guid.NewGuid();
    public string? ReceiptNumber { get; private set; }
    public string OrderNumber { get; set; } = string.Empty; // e.g. BAR-20261123-0001
    public Guid BusinessUnitId { get; set; }
    public Guid? LocationId { get; set; }
    public Guid? VenueTableId { get; set; }
    public string? TableOrTabLabel { get; set; }
    public Guid? BarGuestProfileId { get; set; }
    public string? AppliedVoucherCode { get; set; }
    public Guid? WaiterUserId { get; set; }
    public string? WaiterName { get; set; }
    public Guid? BartenderUserId { get; set; }
    public BarPaymentMode PaymentMode { get; set; } = BarPaymentMode.OpenTab;
    public BarPaymentStatus PaymentStatus { get; set; } = BarPaymentStatus.Paid;
    public decimal TotalAmountTzs { get; set; }
    public decimal PaidAmountTzs { get; set; }
    public decimal DiscountTzs { get; set; }
    public string PaymentMethod { get; set; } = "Cash";
    public BarOrderStatus Status { get; set; } = BarOrderStatus.Completed;
    public Guid? ManagerOverrideUserId { get; set; }
    public string? VoidReason { get; set; }
    public Guid? InvoiceId { get; set; }
    public string? ClientRequestId { get; set; }
    public DateTime? OpenTabExpiresAtUtc { get; set; }
    public bool IsComplimentary { get; set; }
    public Guid? ComplimentaryApprovedByUserId { get; set; }
    public string? ComplimentaryReason { get; set; }
    public int CustomerBillPrintCount { get; set; }
    public int PaymentReceiptPrintCount { get; set; }
    public Guid? StaffDutySessionId { get; set; }
    public DateOnly? BusinessDate { get; set; }
    public string? ReportingShiftName { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public List<BarOrderItem> Items { get; set; } = new();
    public List<BarStationTicket> Tickets { get; set; } = new();
    public List<BarOrderPayment> Payments { get; set; } = new();
}

public class BarOrderItem
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BarOrderId { get; set; }
    public BarOrder? BarOrder { get; set; }
    public Guid? BarStationId { get; set; }
    public Guid? BarStationTicketId { get; set; }
    public Guid? DrinkRecipeId { get; set; }
    public bool OfflineStockDeducted { get; set; }
    public Guid? BarProductId { get; set; }
    public BarOrderItemSaleMode SaleMode { get; set; } = BarOrderItemSaleMode.WholeUnit;
    public string ItemName { get; set; } = string.Empty;
    public int Quantity { get; set; } = 1;
    public decimal UnitPriceTzs { get; set; }
    public decimal LineTotalTzs { get; set; }
    public bool IsVoided { get; set; } = false;
    public Guid? VoidApprovedByUserId { get; set; }
    public string? VoidReason { get; set; }
    public Guid? ReplacedByItemId { get; set; }
    public string? AmendmentReason { get; set; }
    public Guid? AmendmentApprovedByUserId { get; set; }
    public DateTime? AmendedAtUtc { get; set; }
    public string? AmendmentDisposition { get; set; }
    public decimal DiscountTzs { get; set; }
    public decimal DiscountPercent { get; set; }
    public string? DiscountReason { get; set; }
    public Guid? DiscountApprovedByUserId { get; set; }
    public bool StockDeducted { get; set; }
    public bool StockReversed { get; set; }
    public string? StockReversalReason { get; set; }
    public Guid? ParentBrokenFromItemId { get; set; }
}
