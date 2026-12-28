using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Independent service counter / station inside a lounge or club
/// (e.g. Local Beer &amp; Soda, Spirits / Pombe Kali, Cocktail Bar, Jiko, Chipsi, Shisha VIP).
/// </summary>
public class BarStation
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid? LocationId { get; set; }
    public string Code { get; set; } = string.Empty; // e.g. STN-BEER, STN-SPIRITS, STN-JIKO, STN-CHIPSI, STN-SHISHA
    public string Name { get; set; } = string.Empty;
    public BarStationType StationType { get; set; } = BarStationType.LocalBeerAndSoda;
    public BarPaymentMode DefaultPaymentMode { get; set; } = BarPaymentMode.OpenTab;

    /// <summary>
    /// True when this counter (e.g. Jiko, Chipsi, Shisha) settles its own revenue independently.
    /// </summary>
    public bool IsIndependentSettlement { get; set; } = false;
    public string? OperatorOrVendorName { get; set; }
    public Guid? ReceiptPrinterDeviceId { get; set; }
    public bool TracksStock { get; set; } = true;
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Physical floor zone (Main Floor, VIP Lounge, Garden) configuring Pay-First vs. Open Tab policy.
/// </summary>
public class VenueZone
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string Code { get; set; } = string.Empty; // e.g. ZN-MAIN, ZN-VIP, ZN-GARDEN
    public string Name { get; set; } = string.Empty;
    public BarPaymentMode PaymentMode { get; set; } = BarPaymentMode.OpenTab;
    public VenueZoneMode ZoneMode { get; set; } = VenueZoneMode.TableTracked;
    public bool AllowGuestSelfOrder { get; set; } = false;
    public Guid? DefaultBarStationId { get; set; } // Optional: route bar drinks ordered in this zone to this counter (e.g. VIP Zone -> VIP Bar)
    public decimal? MaxTabLimitTzs { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public List<VenueTable> Tables { get; set; } = new();
}

/// <summary>
/// Individual guest table or counter seat inside a VenueZone.
/// </summary>
public class VenueTable
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid VenueZoneId { get; set; }
    public VenueZone? VenueZone { get; set; }
    public string Label { get; set; } = string.Empty; // e.g. "T-01", "VIP-01"
    public int Capacity { get; set; } = 4;
    public bool IsActive { get; set; } = true;
    public VenueTableFloorStatus FloorStatus { get; set; } = VenueTableFloorStatus.Free;
    public DateTime? SeatedAtUtc { get; set; }
    public DateTime? LastOrderAtUtc { get; set; }
    public bool WaiterCallRequested { get; set; } = false;
    public bool BillRequested { get; set; } = false;
    public DateTime? ServiceRequestedAtUtc { get; set; }
    public string QrToken { get; set; } = Guid.NewGuid().ToString("N")[..12].ToUpperInvariant();
    public Guid? LockedByUserId { get; set; }
    public string? LockedByName { get; set; }
    public DateTime? LockedUntilUtc { get; set; }
}

/// <summary>
/// Per-station accountable stock balance supporting sealed units, pragmatic open-bottle fraction (0.00-1.00),
/// and empty bottle exchange tracking ("Chupa Tupu kwa Chupa Mpya").
/// </summary>
public class StationStockBalance
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid BarStationId { get; set; }
    public BarStation? BarStation { get; set; }
    public Guid BarProductId { get; set; }
    public BarProduct? BarProduct { get; set; }

    public int SealedUnits { get; set; } = 0;
    public decimal ReservedUnits { get; set; }
    public decimal AvailableUnits => Math.Max(0, SealedUnits + OpenFraction - ReservedUnits);

    /// <summary>
    /// Fractional remaining level of the single open bottle (0.00 = none open, 0.50 = half, 0.99 = nearly full).
    /// </summary>
    public decimal OpenFraction { get; set; } = 0m;

    /// <summary>
    /// Empty bottles retained under the counter awaiting exchange/handover verification.
    /// </summary>
    public int EmptyBottlesOnHand { get; set; } = 0;
    public int MinReorderPoint { get; set; } = 6;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public decimal TotalEquivalentUnits => SealedUnits + OpenFraction;

    public void DeductWholeUnits(int units)
    {
        if (units <= 0) return;
        // A negative balance records sales awaiting stock reconciliation.
        SealedUnits -= units;
        UpdatedAt = DateTime.UtcNow;
    }

    public void DeductTotFraction(decimal totUnits, int totsPerBottle)
    {
        if (totUnits <= 0) return;
        int yield = totsPerBottle > 0 ? totsPerBottle : 25;
        decimal bottlesNeeded = Math.Round(totUnits / yield, 4, MidpointRounding.AwayFromZero);

        decimal remaining = TotalEquivalentUnits - bottlesNeeded;

        int newSealed = (int)Math.Floor(remaining);
        decimal newOpen = Math.Round(remaining - newSealed, 4);

        // If an open bottle crossed 0 into a fresh bottle, increment empty bottle counter
        int previousTotalWholeDepleted = (int)Math.Floor(SealedUnits + (OpenFraction > 0m ? 1m : 0m));
        int currentTotalWholeRemaining = newSealed + (newOpen > 0.001m ? 1 : 0);
        int bottlesFinished = Math.Max(0, Math.Max(0, previousTotalWholeDepleted) - Math.Max(0, currentTotalWholeRemaining));

        SealedUnits = newSealed;
        OpenFraction = newOpen < 0.001m ? 0m : newOpen;
        EmptyBottlesOnHand += bottlesFinished;
        UpdatedAt = DateTime.UtcNow;
    }
}

/// <summary>
/// Two-Tier Supplier Goods Received Note (GRN): Pending by Store Keeper -> Approved with Manager/MD PIN.
/// </summary>
public class BarGrnReceipt
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string GrnNumber { get; set; } = string.Empty; // e.g. GRN-20261126-0001
    public Guid BarProductId { get; set; }
    public BarProduct? BarProduct { get; set; }
    public string SupplierName { get; set; } = string.Empty;
    public string? SupplierInvoiceRef { get; set; }
    public int CratesReceived { get; set; } = 0;
    public int LooseUnitsReceived { get; set; } = 0;
    public int TotalUnits { get; set; } = 0;
    public decimal UnitCostTzs { get; set; }
    public decimal TotalCostTzs { get; set; }
    public BarGrnStatus Status { get; set; } = BarGrnStatus.Pending;
    public Guid SubmittedByUserId { get; set; }
    public string SubmittedByName { get; set; } = string.Empty;
    public Guid? ApprovedByUserId { get; set; }
    public string? ApprovedByName { get; set; }
    public string? Notes { get; set; }
    public string? InvoiceAttachmentName { get; set; }
    public string? InvoiceAttachmentDataUrl { get; set; }
    public Guid? ReceivingLocationId { get; set; }
    public string? ReceivingLocationName { get; set; }
    public DateTime? DeliveryDateUtc { get; set; }
    public DateTime? PayDateUtc { get; set; }
    public string? ReferenceNumber { get; set; }
    public string? Note { get; set; }
    public decimal TaxPercent { get; set; }
    public decimal TaxAmountTzs { get; set; }
    public decimal PackSize { get; set; } = 1m;
    public decimal PiecesCount { get; set; }
    public string? PreparedByName { get; set; }
    public string? CheckedByName { get; set; }
    public string? ClientRequestId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? ApprovedAt { get; set; }
}

/// <summary>
/// Auditable Main Store -> Counter replenishment request & Dual-PIN transfer with Empty Bottle return check.
/// </summary>
public class BarRestockTransfer
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string TransferCode { get; set; } = string.Empty; // e.g. RST-20261126-0001
    public Guid BarStationId { get; set; }
    public BarStation? BarStation { get; set; }
    public Guid BarProductId { get; set; }
    public BarProduct? BarProduct { get; set; }
    public int RequestedUnits { get; set; }
    public int IssuedUnits { get; set; }
    public int EmptyBottlesReturned { get; set; }
    public BarRestockStatus Status { get; set; } = BarRestockStatus.Pending;
    public Guid RequestedByUserId { get; set; }
    public string RequestedByName { get; set; } = string.Empty;
    public Guid? DispatchedByUserId { get; set; }
    public string? DispatchedByName { get; set; }
    public Guid? ReceivedByUserId { get; set; }
    public string? ReceivedByName { get; set; }
    public string? ReceiverPinConfirmed { get; set; } // Dual-PIN verification of receiving bartender
    public string? Notes { get; set; }
    public string? SourceLocationName { get; set; }
    public string? DestinationLocationName { get; set; }
    public decimal UnitCostTzs { get; set; }
    public decimal RequestedValueTzs { get; set; }
    public decimal IssuedValueTzs { get; set; }
    public string? ReferenceNumber { get; set; }
    public string? Note { get; set; }
    public string? ClientRequestId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? DispatchedAt { get; set; }
    public DateTime? ReceivedAt { get; set; }
}

/// <summary>
/// Per-station fulfillment ticket auto-split from a unified BarOrder.
/// In PayFirst mode, starts AwaitingPayment and unlocks to Queued only after Cashier confirms payment.
/// </summary>
public class BarStationTicket
{
    public decimal RequiredPaymentTzs { get; set; }
    public bool RequiresCreditApproval { get; set; }
    public Guid? CreditApprovedBy { get; set; }
    public string? CreditApprovalReason { get; set; }
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string TicketNumber { get; set; } = string.Empty; // e.g. TKT-BEER-0001
    public Guid BarOrderId { get; set; }
    public BarOrder? BarOrder { get; set; }
    public Guid BarStationId { get; set; }
    public BarStation? BarStation { get; set; }
    public BarTicketStatus Status { get; set; } = BarTicketStatus.AwaitingPayment;
    public Guid? IssuedByUserId { get; set; }
    public string? IssuedByName { get; set; }
    public string? BillSnapshot { get; set; }
    [System.ComponentModel.DataAnnotations.ConcurrencyCheck]
    public string? PrintToken { get; set; }
    public string? PrintHistory { get; set; }
    [System.ComponentModel.DataAnnotations.ConcurrencyCheck]
    public string? PrepPhase { get; set; }
    public int PrintedCount { get; set; } = 0;
    public string PrintStatus { get; set; } = "Pending"; // Pending, SubmittedToSpooler, ConfirmedPrinted, Failed
    public string? LastPrintError { get; set; }
    public DateTime? LastPrintAttemptAtUtc { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? IssuedAt { get; set; }
}

/// <summary>
/// Payment settlement record supporting Cash, Lipa Namba (M-Pesa / Mixx / Airtel Money), Card, and split bills.
/// </summary>
public class BarOrderPayment
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid BarOrderId { get; set; }
    public BarOrder? BarOrder { get; set; }
    public string PaymentMethod { get; set; } = "Cash"; // Cash, M-Pesa, Mixx by Yas, Airtel Money, Card
    public string? ReferenceCode { get; set; }
    public decimal AmountTzs { get; set; }
    public Guid CashierUserId { get; set; }
    public string CashierName { get; set; } = string.Empty;
    public DateTime PaidAt { get; set; } = DateTime.UtcNow;
    public string? ClientRequestId { get; set; }
    public bool IsReversed { get; set; }
    public DateTime? ReversedAtUtc { get; set; }
    public Guid? ReversedByUserId { get; set; }
    public string? ReversalReason { get; set; }
}

/// <summary>
/// Photo-backed breakage/spillage record requiring Manager Step-Up PIN approval to separate from shrinkage.
/// </summary>
public class BarBreakageRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string BreakageCode { get; set; } = string.Empty; // e.g. BRK-20261126-0001
    public Guid? BarStationId { get; set; }
    public BarStation? BarStation { get; set; }
    public string? LocationName { get; set; }
    public string? BatchNumber { get; set; }
    public Guid BarProductId { get; set; }
    public BarProduct? BarProduct { get; set; }
    public int Quantity { get; set; } = 1;
    public decimal CostImpactTzs { get; set; }
    public string Reason { get; set; } = string.Empty;
    public string? PhotoUrl { get; set; }
    public BarBreakageStatus Status { get; set; } = BarBreakageStatus.Pending;
    public Guid ReportedByUserId { get; set; }
    public string ReportedByName { get; set; } = string.Empty;
    public Guid? ApprovedByUserId { get; set; }
    public string? ApprovedByName { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? ApprovedAt { get; set; }
}

/// <summary>
/// Per-station shift lifecycle &amp; Blind Shift Handover record.
/// </summary>
public class BarShift
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string ShiftCode { get; set; } = string.Empty; // e.g. SHF-20261126-001
    public Guid BarStationId { get; set; }
    public BarStation? BarStation { get; set; }
    public Guid OutgoingUserId { get; set; }
    public string OutgoingUserName { get; set; } = string.Empty;
    public Guid? IncomingUserId { get; set; }
    public string? IncomingUserName { get; set; }
    public BarShiftStatus Status { get; set; } = BarShiftStatus.Active;
    public decimal OpeningCashFloatTzs { get; set; } = 0m; // Cash float handed over at shift opening
    public decimal OvernightVarianceUnits { get; set; } = 0m; // Stock gap between previous shift close and this shift opening
    public decimal OvernightVarianceCostTzs { get; set; } = 0m; // Monetary loss of overnight shrinkage
    public decimal TotalVarianceCostTzs { get; set; } = 0m;
    public decimal TotalVarianceRetailTzs { get; set; } = 0m;
    public string? Notes { get; set; }
    public DateTime OpenedAt { get; set; } = DateTime.UtcNow;
    public DateTime? ClosedAt { get; set; }

    public List<BarShiftCountLine> CountLines { get; set; } = new();
}

/// <summary>
/// Blind physical count line for a single product in a BarShift handover.
/// Supports sealed units, empty bottles, and optional Visual Slider (0.0-1.0) or Gram Scale measurement.
/// </summary>
public class BarShiftCountLine
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BarShiftId { get; set; }
    public BarShift? BarShift { get; set; }
    public Guid BarProductId { get; set; }
    public BarProduct? BarProduct { get; set; }
    public string ProductName { get; set; } = string.Empty;

    public int ExpectedSealedUnits { get; set; }
    public decimal ExpectedOpenFraction { get; set; }

    public int CountedSealedUnits { get; set; }
    public int CountedEmptyBottles { get; set; }
    public OpenBottleMeasureMethod MeasureMethod { get; set; } = OpenBottleMeasureMethod.None;
    public int? CountedOpenGrams { get; set; }
    public decimal CountedOpenFraction { get; set; }

    /// <summary>
    /// Variance in whole-bottle equivalents (Physical - Expected). Negative means shortage.
    /// </summary>
    public decimal VarianceUnits { get; set; }
    public bool WithinTolerance { get; set; } = true;
    public decimal VarianceCostTzs { get; set; }
    public decimal VarianceRetailTzs { get; set; }
}

/// <summary>
/// Venue-wide guest QR/NFC hub configuration (Wi-Fi, Lipa Namba, loyalty stamp target, guest self-order policy).
/// </summary>
public class BarVenueGuestConfig
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string VenueDisplayName { get; set; } = "Magique Lounge";
    public string VenueQrToken { get; set; } = Guid.NewGuid().ToString("N")[..12].ToUpperInvariant();
    public string? WifiSsid { get; set; }
    public string? WifiPassword { get; set; }
    public string? LipaNambaCode { get; set; }
    public string? LipaNambaName { get; set; }
    public string? GoogleReviewUrl { get; set; }
    public int LoyaltyTargetStamps { get; set; } = 9;
    public string LoyaltyRewardTitle { get; set; } = "Free House Drink";
    public bool AllowGuestOrdering { get; set; } = false;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Standalone Bar & Lounge Guest Profile (strictly separate from finance ClientProfile / Invoices).
/// </summary>
public class BarGuestProfile
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string FullName { get; set; } = string.Empty;
    public string PhoneNumber { get; set; } = string.Empty;
    public string? Email { get; set; }
    public int? BirthdayMonth { get; set; }
    public int? BirthdayDay { get; set; }
    public bool MarketingOptIn { get; set; } = true;
    public int StampCount { get; set; } = 0;
    public int TotalVisits { get; set; } = 0;
    public decimal TotalSpentTzs { get; set; } = 0m;
    public string? FavoriteCategory { get; set; }
    public DateTime? LastVisitAtUtc { get; set; }
    public string? Notes { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Quick 3-emoji feedback from table QR/NFC hub.
/// </summary>
public class BarGuestFeedback
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid? VenueTableId { get; set; }
    public string? TableLabel { get; set; }
    public string? OrderNumber { get; set; }
    public int Rating { get; set; } = 3; // 1 = Unhappy, 2 = Neutral, 3 = Happy
    public string? Comment { get; set; }
    public bool Acknowledged { get; set; } = false;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Redeemable Bar promotional voucher issued to guests or campaigns (independent of Invoices).
/// </summary>
public class BarOfferVoucher
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid? BarGuestProfileId { get; set; }
    public BarGuestProfile? BarGuestProfile { get; set; }
    public string VoucherCode { get; set; } = string.Empty;
    public string Title { get; set; } = string.Empty;
    public BarDiscountType DiscountType { get; set; } = BarDiscountType.FreeDrink;
    public decimal DiscountValue { get; set; } = 0m;
    public bool IsRedeemed { get; set; } = false;
    public DateTime? RedeemedAtUtc { get; set; }
    public Guid? RedeemedOrderId { get; set; }
    public DateTime? ExpiresAtUtc { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
