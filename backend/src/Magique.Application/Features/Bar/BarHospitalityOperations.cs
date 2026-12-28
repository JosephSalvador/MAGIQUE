using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Bar;

// ─── DTOs ────────────────────────────────────────────────────────────────────

public record BarStationDto(
    Guid Id,
    Guid BusinessUnitId,
    string Code,
    string Name,
    string StationType,
    string DefaultPaymentMode,
    bool IsIndependentSettlement,
    string? OperatorOrVendorName,
    bool TracksStock,
    int ActiveTicketCount
);

public record ActiveTabSummaryDto(
    Guid OrderId,
    string OrderNumber,
    string TabLabel,
    decimal TotalAmountTzs,
    decimal BalanceDueTzs,
    DateTime CreatedAt,
    DateTime UpdatedAt,
    List<CreateBarOrderItemInput> LastRoundItems,
    string? WaiterName = null
);

public record VenueTableDto(
    Guid Id,
    Guid VenueZoneId,
    string Label,
    int Capacity,
    bool HasOpenTab,
    Guid? ActiveOrderId,
    decimal ActiveTabTotalTzs,
    string FloorStatus = "Free",
    DateTime? SeatedAtUtc = null,
    DateTime? LastOrderAtUtc = null,
    bool WaiterCallRequested = false,
    bool BillRequested = false,
    DateTime? ServiceRequestedAtUtc = null,
    string QrToken = "",
    List<ActiveTabSummaryDto>? ActiveTabs = null,
    Guid? LockedByUserId = null,
    string? LockedByName = null,
    DateTime? LockedUntilUtc = null
);

public record VenueZoneDto(
    Guid Id,
    string Code,
    string Name,
    string PaymentMode,
    decimal? MaxTabLimitTzs,
    List<VenueTableDto> Tables,
    string ZoneMode = "TableTracked",
    bool AllowGuestSelfOrder = false,
    Guid? DefaultBarStationId = null,
    string? DefaultBarStationName = null
);

public record BarStationBalanceDto(Guid StationId, int SealedUnits, decimal OpenFraction);

public record BarCatalogItemDto(
    Guid Id,
    Guid BusinessUnitId,
    Guid? DefaultStationId,
    string StationName,
    string Code,
    string Name,
    string Category,
    string UnitType,
    string TrackingMode,
    int UnitsPerCrate,
    int TotsPerBottle,
    bool AllowWholeBottleSale,
    bool AllowTotSale,
    decimal CostPriceTzs,
    decimal PriceTzs,
    decimal TotSellingPriceTzs,
    int? EmptyBottleWeightGrams,
    int? FullBottleWeightGrams,
    decimal PourToleranceTots,
    int MainStoreUnits,
    int CounterSealedUnits,
    decimal CounterOpenFraction,
    int EmptyBottlesOnHand,
    int MinReorderPoint,
    bool NeedsRestock,
    bool RequiresEmptyBottleReturn = true,
    string? ImageUrl = null,
    string? AllergenTags = null,
    bool IsPopularQuickPick = false,
    double SalesScore = 0,
    int? AvailablePortions = null,
    List<BarStationBalanceDto>? StationBalances = null,
    Guid? KitchenSourceId = null,
    int KitchenUnitsPerSale = 1
);

public record BarGrnDto(
    Guid Id,
    string GrnNumber,
    Guid BarProductId,
    string ProductName,
    string SupplierName,
    string? SupplierInvoiceRef,
    int CratesReceived,
    int LooseUnitsReceived,
    int TotalUnits,
    decimal UnitCostTzs,
    decimal TotalCostTzs,
    string Status,
    string SubmittedByName,
    string? ApprovedByName,
    DateTime CreatedAt,
    DateTime? ApprovedAt,
    string? InvoiceAttachmentName = null,
    string? InvoiceAttachmentDataUrl = null
);

public record BarRestockDto(
    Guid Id,
    string TransferCode,
    Guid BarStationId,
    string StationName,
    Guid BarProductId,
    string ProductName,
    int RequestedUnits,
    int IssuedUnits,
    int EmptyBottlesReturned,
    string Status,
    string RequestedByName,
    string? DispatchedByName,
    string? ReceivedByName,
    DateTime CreatedAt
);

public record BarOrderItemDto(
    Guid Id,
    Guid? BarStationId,
    string StationName,
    Guid? BarStationTicketId,
    string SaleMode,
    string ItemName,
    int Quantity,
    decimal UnitPriceTzs,
    decimal LineTotalTzs,
    bool IsVoided,
    Guid? ReplacedByItemId = null,
    string? AmendmentReason = null,
    Guid? AmendmentApprovedByUserId = null,
    DateTime? AmendedAtUtc = null,
    string? AmendmentDisposition = null,
    Guid? BarProductId = null,
    Guid? DrinkRecipeId = null,
    bool OfflineStockDeducted = false
);

public record BarStationTicketDto(
    Guid Id,
    string TicketNumber,
    Guid BarOrderId,
    string OrderNumber,
    string TableOrTabLabel,
    string WaiterName,
    string PaymentMode,
    string PaymentStatus,
    Guid BarStationId,
    string StationName,
    string Status,
    string? IssuedByName,
    DateTime CreatedAt,
    DateTime? IssuedAt,
    List<BarOrderItemDto> Items
);

public record BarOrderDto(
    Guid Id,
    string OrderNumber,
    string TableOrTabLabel,
    string WaiterName,
    string PaymentMode,
    string PaymentStatus,
    string Status,
    decimal TotalAmountTzs,
    decimal PaidAmountTzs,
    decimal BalanceDueTzs,
    DateTime CreatedAt,
    List<BarOrderItemDto> Items,
    List<BarStationTicketDto> Tickets,
    Guid? VenueTableId = null,
    Guid? BarGuestProfileId = null,
    string? AppliedVoucherCode = null,
    decimal DiscountTzs = 0m,
    Guid? WaiterUserId = null,
    bool HasSplitBills = false,
    List<Guid>? NewTicketIds = null
);

public record BarBreakageDto(
    Guid Id,
    string BreakageCode,
    Guid BarStationId,
    string StationName,
    Guid BarProductId,
    string ProductName,
    int Quantity,
    decimal CostImpactTzs,
    string Reason,
    string? PhotoUrl,
    string Status,
    string ReportedByName,
    string? ApprovedByName,
    DateTime CreatedAt
);

public record BlindShiftSheetItemDto(
    Guid BarProductId,
    string ProductCode,
    string ProductName,
    string Category,
    string TrackingMode,
    int TotsPerBottle,
    int? EmptyBottleWeightGrams,
    int? FullBottleWeightGrams,
    decimal PourToleranceTots
);

public record BarShiftCountLineDto(
    Guid BarProductId,
    string ProductName,
    int ExpectedSealedUnits,
    decimal ExpectedOpenFraction,
    int CountedSealedUnits,
    int CountedEmptyBottles,
    string MeasureMethod,
    int? CountedOpenGrams,
    decimal CountedOpenFraction,
    decimal VarianceUnits,
    bool WithinTolerance,
    decimal VarianceCostTzs,
    decimal VarianceRetailTzs
);

public record BarShiftSummaryDto(
    Guid Id,
    string ShiftCode,
    Guid BarStationId,
    string StationName,
    string OutgoingUserName,
    string? IncomingUserName,
    string Status,
    decimal TotalVarianceCostTzs,
    decimal TotalVarianceRetailTzs,
    DateTime OpenedAt,
    DateTime? ClosedAt,
    List<BarShiftCountLineDto> Lines,
    decimal OpeningCashFloatTzs = 0m,
    decimal OvernightVarianceUnits = 0m,
    decimal OvernightVarianceCostTzs = 0m
);

public record BarPaymentBreakdownDto(string PaymentMethod, int TransactionCount, decimal TotalAmountTzs);

public record BarStationSettlementDto(
    Guid BarStationId,
    string StationCode,
    string StationName,
    string StationType,
    bool IsIndependentSettlement,
    string? OperatorOrVendorName,
    int OrdersCount,
    int ItemsIssuedCount,
    decimal GrossRevenueTzs,
    decimal EstimatedCogsTzs,
    decimal GrossMarginTzs
);

public record BarHourlyBreakdownDto(int Hour, int OrderCount, decimal RevenueTzs);

public record BarStationSlaDto(
    Guid BarStationId,
    string StationName,
    int TicketsIssued,
    double AvgPrepMinutes
);

public record BarVenueGuestConfigDto(
    Guid Id,
    Guid BusinessUnitId,
    string VenueDisplayName,
    string VenueQrToken,
    string? WifiSsid,
    string? WifiPassword,
    string? LipaNambaCode,
    string? LipaNambaName,
    string? GoogleReviewUrl,
    int LoyaltyTargetStamps,
    string LoyaltyRewardTitle,
    bool AllowGuestOrdering
);

public record BarGuestFeedbackDto(
    Guid Id,
    Guid? VenueTableId,
    string? TableLabel,
    string? OrderNumber,
    int Rating,
    string? Comment,
    bool Acknowledged,
    DateTime CreatedAt
);

public record BarStaffSummaryDto(Guid? UserId, string Name, decimal CashTzs,
    decimal OtherTzs, decimal OutstandingTzs);

public record BarReceiptRow(string Reference, string Venue, string Label, decimal AmountTzs, string PaymentStatus, decimal Paid, decimal Discount, List<GuestBillItemDto> Items);

public record BarReportsDto(
    DateTime FromUtc,
    DateTime ToUtc,
    decimal TotalSalesTzs,
    decimal TotalCollectedTzs,
    decimal OpenTabsBalanceTzs,
    decimal TotalBreakageCostTzs,
    decimal TotalShiftShrinkageCostTzs,
    List<BarPaymentBreakdownDto> PaymentBreakdown,
    List<BarStationSettlementDto> StationSettlements,
    List<BarShiftSummaryDto> RecentShifts,
    List<BarHourlyBreakdownDto>? HourlyBreakdown = null,
    List<BarStationSlaDto>? StationSlaStats = null,
    List<BarStaffSummaryDto>? StaffSummary = null,
    List<BarReceiptRow>? Receipts = null
);

public record BarWorkspaceSnapshotDto(
    Guid? BusinessUnitId,
    List<BarStationDto> Stations,
    List<VenueZoneDto> Zones,
    List<BarCatalogItemDto> Products,
    List<DrinkRecipeDto> Recipes,
    List<BarGrnDto> GrnReceipts,
    List<BarRestockDto> RestockTransfers,
    List<BarOrderDto> ActiveOrders,
    List<BarStationTicketDto> StationTickets,
    List<BarBreakageDto> Breakages,
    List<BarShiftSummaryDto> RecentShifts,
    BarVenueGuestConfigDto? GuestConfig = null,
    List<BarGuestFeedbackDto>? RecentFeedback = null,
    FloorPlan? TablePlan = null,
    DateTime? StockOverrideUntilUtc = null
);

// ─── 1. WORKSPACE SNAPSHOT QUERY ─────────────────────────────────────────────

public record GetBarWorkspaceQuery(Guid? BusinessUnitId = null) : IRequest<BarWorkspaceSnapshotDto>;

public class GetBarWorkspaceQueryHandler : IRequestHandler<GetBarWorkspaceQuery, BarWorkspaceSnapshotDto>
{
    private readonly IMagiqueDbContext _db;

    public GetBarWorkspaceQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarWorkspaceSnapshotDto> Handle(GetBarWorkspaceQuery request, CancellationToken ct)
    {
        var buId = request.BusinessUnitId;
        if (!buId.HasValue)
        {
            buId = await _db.BarStations.AsNoTracking().Where(x => _db.BusinessUnits.Any(b => b.Id == x.BusinessUnitId && b.IsActive && !b.IsDeleted)).Select(s => (Guid?)s.BusinessUnitId).FirstOrDefaultAsync(ct)
                ?? await _db.BarProducts.AsNoTracking().Where(x => _db.BusinessUnits.Any(b => b.Id == x.BusinessUnitId && b.IsActive && !b.IsDeleted)).Select(p => (Guid?)p.BusinessUnitId).FirstOrDefaultAsync(ct)
                ?? await _db.BusinessUnits.AsNoTracking()
                    .Where(b => b.IsActive)
                    .OrderByDescending(b => b.BusinessType.Contains("Hospitality") || b.Name.Contains("Lounge"))
                    .ThenBy(b => b.Code)
                    .Select(b => (Guid?)b.Id)
                    .FirstOrDefaultAsync(ct);
        }

        var stationsQuery = _db.BarStations.AsNoTracking().Where(s => s.IsActive);
        if (buId.HasValue) stationsQuery = stationsQuery.Where(s => s.BusinessUnitId == buId.Value);
        var stations = await stationsQuery.OrderBy(s => s.StationType).ThenBy(s => s.Name).ToListAsync(ct);
        var stationMap = stations.ToDictionary(s => s.Id, s => s);

        var activeTickets = await _db.BarStationTickets.AsNoTracking()
            .Where(t => (!buId.HasValue || t.BusinessUnitId == buId.Value) &&
                        (t.Status == BarTicketStatus.AwaitingPayment || t.Status == BarTicketStatus.Queued))
            .OrderByDescending(t => t.CreatedAt)
            .Take(100)
            .ToListAsync(ct);

        var currentModes = await BarCounterRules.ModesAsync(_db, stations, ct);
        var stationDtos = stations.Select(s => new BarStationDto(
            s.Id, s.BusinessUnitId, s.Code, s.Name, s.StationType.ToString(),
            currentModes[s.Id].ToString(), s.IsIndependentSettlement,
            s.OperatorOrVendorName, s.TracksStock,
            activeTickets.Count(t => t.BarStationId == s.Id && t.Status == BarTicketStatus.Queued)
        )).ToList();

        var recent = _db.BarOrders.Where(o => (!buId.HasValue || o.BusinessUnitId == buId.Value) &&
                o.Status != BarOrderStatus.Open && o.CreatedAt >= DateTime.UtcNow.AddHours(-18))
            .OrderByDescending(o => o.CreatedAt).Take(60).Select(o => o.Id);
        var openOrders = await _db.BarOrders.AsNoTracking()
            .Include(o => o.Items)
            .Include(o => o.Tickets)
            .Where(o => (!buId.HasValue || o.BusinessUnitId == buId.Value) &&
                        (o.Status == BarOrderStatus.Open || recent.Contains(o.Id)))
            .OrderByDescending(o => o.CreatedAt)
            .ToListAsync(ct);

        var zones = await _db.VenueZones.AsNoTracking()
            .Include(z => z.Tables)
            .Where(z => z.IsActive && (!buId.HasValue || z.BusinessUnitId == buId.Value))
            .OrderBy(z => z.Code)
            .ToListAsync(ct);

        var zoneDtos = zones.Select(z => new VenueZoneDto(
            z.Id, z.Code, z.Name, z.PaymentMode.ToString(), z.MaxTabLimitTzs,
            z.Tables.Where(t => t.IsActive).OrderBy(t => VenueTableLabelHelper.NaturalSortKey(t.Label)).Select(t =>
            {
                var tableOpenOrders = openOrders.Where(o =>
                    o.VenueTableId == t.Id && o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid).ToList();
                var primaryOrder = tableOpenOrders.FirstOrDefault();
                var activeTabs = tableOpenOrders.Select(o =>
                {
                    var latestTicketId = o.Tickets.OrderByDescending(tk => tk.CreatedAt).Select(tk => (Guid?)tk.Id).FirstOrDefault();
                    var roundItems = (latestTicketId.HasValue
                            ? o.Items.Where(i => !i.IsVoided && i.BarStationTicketId == latestTicketId.Value)
                            : o.Items.Where(i => !i.IsVoided))
                        .Select(i => new CreateBarOrderItemInput(i.BarProductId, i.DrinkRecipeId, i.SaleMode.ToString(), i.Quantity))
                        .ToList();
                    return new ActiveTabSummaryDto(
                        o.Id, o.ReceiptNumber ?? o.OrderNumber, o.TableOrTabLabel ?? t.Label,
                        o.TotalAmountTzs, Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs),
                        o.CreatedAt, o.UpdatedAt, roundItems, o.WaiterName);
                }).ToList();

                var floorStatus = tableOpenOrders.Count > 0
                    ? VenueTableFloorStatus.Occupied.ToString()
                    : t.FloorStatus.ToString();

                var nowUtc = DateTime.UtcNow;
                var lockActive = t.LockedByUserId.HasValue && t.LockedUntilUtc.HasValue && t.LockedUntilUtc.Value > nowUtc;

                return new VenueTableDto(
                    t.Id, t.VenueZoneId, t.Label, t.Capacity,
                    tableOpenOrders.Count > 0, primaryOrder?.Id,
                    tableOpenOrders.Sum(o => Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs)),
                    floorStatus, t.SeatedAtUtc, t.LastOrderAtUtc,
                    t.WaiterCallRequested, t.BillRequested, t.ServiceRequestedAtUtc, t.QrToken,
                    activeTabs,
                    lockActive ? t.LockedByUserId : null,
                    lockActive ? t.LockedByName : null,
                    lockActive ? t.LockedUntilUtc : null);
            }).ToList(),
            z.ZoneMode.ToString(),
            z.AllowGuestSelfOrder,
            z.DefaultBarStationId,
            z.DefaultBarStationId.HasValue && stationMap.TryGetValue(z.DefaultBarStationId.Value, out var zst)
                ? zst.Name
                : null
        )).ToList();

        var products = await _db.BarProducts.AsNoTracking()
            .Where(p => p.IsActive && !p.IsDeleted && (!buId.HasValue || p.BusinessUnitId == buId.Value))
            .OrderBy(p => p.Category).ThenBy(p => p.Name)
            .ToListAsync(ct);

        var balances = await _db.StationStockBalances.AsNoTracking()
            .Where(b => !buId.HasValue || b.BusinessUnitId == buId.Value)
            .ToListAsync(ct);
        var balanceByProduct = balances
            .GroupBy(b => b.BarProductId)
            .ToDictionary(g => g.Key, g => g.ToList());
        var portions = await _db.KitchenBatches.AsNoTracking()
            .Where(b => !buId.HasValue || b.BusinessUnitId == buId.Value)
            .GroupBy(b => b.BarProductId)
            .Select(g => new { ProductId = g.Key, Remaining = g.Sum(b => b.RemainingPortions) })
            .ToDictionaryAsync(x => x.ProductId, x => x.Remaining, ct);

        // Aggregate in the database. Compare completed business days, keeping buttons stable during service.
        var end = DateTime.UtcNow.AddHours(-3).Date.AddHours(3);
        var month = end.AddDays(-30);
        var week = end.AddDays(-7);
        var weekday2 = end.AddDays(-14);
        var weekday3 = end.AddDays(-21);
        var weekday4 = end.AddDays(-28);
        var demand = await (from item in _db.BarOrderItems.AsNoTracking()
            join ticket in _db.BarStationTickets on item.BarStationTicketId equals ticket.Id
            where (!buId.HasValue || ticket.BusinessUnitId == buId.Value) &&
                ticket.Status == BarTicketStatus.Issued && ticket.IssuedAt >= month && ticket.IssuedAt < end &&
                !item.IsVoided && item.BarProductId != null
            group new { item.Quantity, ticket.IssuedAt } by new { item.BarProductId, ticket.BarStationId } into g
            select new {
                Product = g.Key.BarProductId!.Value, Station = g.Key.BarStationId,
                Recent = g.Sum(x => x.IssuedAt >= week ? x.Quantity : 0),
                Monthly = g.Sum(x => x.Quantity),
                Comparable = g.Sum(x => (x.IssuedAt >= week && x.IssuedAt < week.AddDays(1)) ||
                    (x.IssuedAt >= weekday2 && x.IssuedAt < weekday2.AddDays(1)) ||
                    (x.IssuedAt >= weekday3 && x.IssuedAt < weekday3.AddDays(1)) ||
                    (x.IssuedAt >= weekday4 && x.IssuedAt < weekday4.AddDays(1)) ? x.Quantity : 0)
            }).ToListAsync(ct);
        var scores = demand.ToDictionary(x => (x.Product, x.Station),
            x => .5 * x.Recent / 7 + .3 * x.Monthly / 30 + .2 * x.Comparable / 4);
        var venueScores = demand.GroupBy(x => x.Product).ToDictionary(
            g => g.Key,
            g => .5 * g.Sum(x => x.Recent) / 7.0 + .3 * g.Sum(x => x.Monthly) / 30.0 + .2 * g.Sum(x => x.Comparable) / 4.0);

        var kitchenLinks = new Dictionary<Guid, BarStockPolicy.SourceLink>();
        if (buId.HasValue)
        {
            var links = await _db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == buId &&
                s.Key.StartsWith("bar.kitchen.link.")).ToListAsync(ct);
            foreach (var link in links)
                if (Guid.TryParse(link.Key["bar.kitchen.link.".Length..], out var id))
                {
                    var parsed = System.Text.Json.JsonSerializer.Deserialize<BarStockPolicy.SourceLink>(link.Value);
                    if (parsed != null) kitchenLinks[id] = parsed;
                }
        }
        var serviceAvailability = new Dictionary<Guid, bool>();
        foreach (var p in products.Where(p => p.UnitType.Equals("SERVICE", StringComparison.OrdinalIgnoreCase)))
            serviceAvailability[p.Id] = await BarStockPolicy.ServiceAvailableAsync(_db, p.BusinessUnitId, p.Id, ct);
        var productDtos = products.Select(p =>
        {
            balanceByProduct.TryGetValue(p.Id, out var prodBalances);
            // A sale is routed to the product's station, not to the combined
            // balance of every station. Never advertise another station's stock.
            var primaryBal = p.DefaultStationId.HasValue
                ? prodBalances?.FirstOrDefault(b => b.BarStationId == p.DefaultStationId.Value)
                : null;
            bool hasStationBalances = prodBalances is { Count: > 0 };
            int counterSealed = primaryBal?.SealedUnits ?? (hasStationBalances ? 0 : p.FrontBarUnits);
            decimal counterOpen = primaryBal?.OpenFraction ?? (!hasStationBalances && p.VolumeMl > 0 && p.FrontBarOpenMl > 0 ? Math.Min(0.99m, Math.Round((decimal)p.FrontBarOpenMl / p.VolumeMl, 2)) : 0m);
            int empties = primaryBal?.EmptyBottlesOnHand ?? 0;
            int minRop = primaryBal?.MinReorderPoint ?? p.MinReorderPoint;
            string stationName = p.DefaultStationId.HasValue && stationMap.TryGetValue(p.DefaultStationId.Value, out var st)
                ? st.Name
                : "General Counter";
            bool needsRestock = p.TrackingMode != BarProductTrackingMode.PortionOrService && counterSealed <= minRop;

            return new BarCatalogItemDto(
                p.Id, p.BusinessUnitId, p.DefaultStationId, stationName, p.Code, p.Name,
                p.Category, p.UnitType, p.TrackingMode.ToString(),
                p.UnitsPerCrate, p.TotsPerBottle, p.AllowWholeBottleSale, p.AllowTotSale,
                p.CostPriceTzs, p.PriceTzs, p.TotSellingPriceTzs,
                p.EmptyBottleWeightGrams, p.FullBottleWeightGrams, p.PourToleranceTots,
                p.MainStoreUnits, counterSealed, counterOpen, empties, minRop, needsRestock,
                p.RequiresEmptyBottleReturn, p.ImageUrl, p.AllergenTags, p.IsPopularQuickPick,
                scores.TryGetValue((p.Id, p.DefaultStationId ?? Guid.Empty), out var stationScore)
                    ? stationScore
                    : venueScores.GetValueOrDefault(p.Id, 0d),
                kitchenLinks.TryGetValue(p.Id, out var link)
                    ? Math.Max(0, portions.GetValueOrDefault(link.SourceId) / link.UnitsPerSale)
                    : serviceAvailability.TryGetValue(p.Id, out var available) ? (available ? 1 : 0)
                    : portions.TryGetValue(p.Id, out var remaining) ? remaining : null,
                prodBalances?.Select(b => new BarStationBalanceDto(b.BarStationId, b.SealedUnits, b.OpenFraction)).ToList(),
                link?.SourceId, link?.UnitsPerSale ?? 1);
        }).ToList();

        var recipes = await _db.DrinkRecipes.AsNoTracking()
            .Include(r => r.Ingredients).ThenInclude(i => i.BarProduct)
            .Where(r => r.IsActive && (!buId.HasValue || r.BusinessUnitId == buId.Value))
            .OrderBy(r => r.Name)
            .ToListAsync(ct);

        var recipeDtos = recipes.Select(r => new DrinkRecipeDto(
            r.Id, r.BusinessUnitId, r.BusinessUnitName, r.Code, r.Name, r.Category, r.SellingPriceTzs, r.IsActive,
            r.Ingredients.Select(i => new DrinkRecipeIngredientDto(
                i.BarProductId, i.BarProduct?.Code ?? "", i.BarProduct?.Name ?? "", i.PortionMl, i.ServingsCount, i.TotUnits
            )).ToList(), r.DefaultStationId
        )).ToList();

        var grns = await _db.BarGrnReceipts.AsNoTracking()
            .Include(g => g.BarProduct)
            .Where(g => !buId.HasValue || g.BusinessUnitId == buId.Value)
            .OrderByDescending(g => g.CreatedAt)
            .Take(40)
            .ToListAsync(ct);

        var grnDtos = grns.Select(g => new BarGrnDto(
            g.Id, g.GrnNumber, g.BarProductId, g.BarProduct?.Name ?? "", g.SupplierName,
            g.SupplierInvoiceRef, g.CratesReceived, g.LooseUnitsReceived, g.TotalUnits,
            g.UnitCostTzs, g.TotalCostTzs, g.Status.ToString(), g.SubmittedByName,
            g.ApprovedByName, g.CreatedAt, g.ApprovedAt,
            g.InvoiceAttachmentName, g.InvoiceAttachmentDataUrl
        )).ToList();

        var restocks = await _db.BarRestockTransfers.AsNoTracking()
            .Include(r => r.BarStation)
            .Include(r => r.BarProduct)
            .Where(r => !buId.HasValue || r.BusinessUnitId == buId.Value)
            .Where(r => r.Status == BarRestockStatus.Pending || r.Status == BarRestockStatus.Dispatched
                || r.CreatedAt >= DateTime.UtcNow.AddDays(-2))
            .OrderByDescending(r => r.CreatedAt)
            .ToListAsync(ct);

        var restockDtos = restocks.Select(r => new BarRestockDto(
            r.Id, r.TransferCode, r.BarStationId, r.BarStation?.Name ?? "",
            r.BarProductId, r.BarProduct?.Name ?? "", r.RequestedUnits, r.IssuedUnits,
            r.EmptyBottlesReturned, r.Status.ToString(), r.RequestedByName,
            r.DispatchedByName, r.ReceivedByName, r.CreatedAt
        )).ToList();

        var orderMap = openOrders.ToDictionary(o => o.Id);
        List<BarOrderItemDto> MapOrderItems(IEnumerable<BarOrderItem> items) =>
            items.Select(i => new BarOrderItemDto(
                i.Id, i.BarStationId,
                i.BarStationId.HasValue && stationMap.TryGetValue(i.BarStationId.Value, out var st) ? st.Name : "General",
                i.BarStationTicketId, i.SaleMode.ToString(), i.ItemName, i.Quantity,
                i.UnitPriceTzs, i.LineTotalTzs, i.IsVoided, BarProductId: i.BarProductId, DrinkRecipeId: i.DrinkRecipeId, OfflineStockDeducted: i.OfflineStockDeducted
            )).ToList();

        var orderIds = openOrders.Select(o => o.Id).ToList();
        var splitOrderIds = (await _db.BarSplitBills.AsNoTracking()
            .Where(b => orderIds.Contains(b.BarOrderId)).Select(b => b.BarOrderId).Distinct().ToListAsync(ct)).ToHashSet();
        var allTicketDtos = new List<BarStationTicketDto>();
        var orderDtos = openOrders.Select(o =>
        {
            var ticketDtos = o.Tickets.Select(t =>
            {
                var stName = stationMap.TryGetValue(t.BarStationId, out var st) ? st.Name : "Counter";
                var tItems = MapOrderItems(o.Items.Where(i => i.BarStationTicketId == t.Id));
                var dto = new BarStationTicketDto(
                    t.Id, t.TicketNumber, o.Id, o.ReceiptNumber ?? o.OrderNumber, o.TableOrTabLabel ?? "Walk-in",
                    o.WaiterName ?? "Staff", o.PaymentMode.ToString(), o.PaymentStatus.ToString(),
                    t.BarStationId, stName, t.Status.ToString(), t.IssuedByName, t.CreatedAt, t.IssuedAt, tItems);
                if (t.Status == BarTicketStatus.AwaitingPayment || t.Status == BarTicketStatus.Queued || t.CreatedAt >= DateTime.UtcNow.AddHours(-12))
                {
                    allTicketDtos.Add(dto);
                }
                return dto;
            }).ToList();

            return new BarOrderDto(
                o.Id, o.ReceiptNumber ?? o.OrderNumber, o.TableOrTabLabel ?? "Walk-in", o.WaiterName ?? "Staff",
                o.PaymentMode.ToString(), o.PaymentStatus.ToString(), o.Status.ToString(),
                o.TotalAmountTzs, o.PaidAmountTzs, Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs),
                o.CreatedAt, MapOrderItems(o.Items), ticketDtos,
                o.VenueTableId, o.BarGuestProfileId, o.AppliedVoucherCode, o.DiscountTzs,
                o.WaiterUserId, splitOrderIds.Contains(o.Id));
        }).ToList();

        var breakages = await _db.BarBreakageRecords.AsNoTracking()
            .Include(b => b.BarStation)
            .Include(b => b.BarProduct)
            .Where(b => !buId.HasValue || b.BusinessUnitId == buId.Value)
            .OrderByDescending(b => b.CreatedAt)
            .Take(30)
            .ToListAsync(ct);

        var breakageDtos = breakages.Select(b => new BarBreakageDto(
            b.Id, b.BreakageCode, b.BarStationId ?? Guid.Empty, b.LocationName ?? b.BarStation?.Name ?? "MAIN STORE",
            b.BarProductId, b.BarProduct?.Name ?? "", b.Quantity, b.CostImpactTzs,
            b.Reason, b.PhotoUrl, b.Status.ToString(), b.ReportedByName, b.ApprovedByName, b.CreatedAt
        )).ToList();

        var shifts = await _db.BarShifts.AsNoTracking()
            .Include(s => s.BarStation)
            .Include(s => s.CountLines)
            .Where(s => !buId.HasValue || s.BusinessUnitId == buId.Value)
            .OrderByDescending(s => s.OpenedAt)
            .Take(20)
            .ToListAsync(ct);

        var shiftDtos = shifts.Select(s => new BarShiftSummaryDto(
            s.Id, s.ShiftCode, s.BarStationId, s.BarStation?.Name ?? "",
            s.OutgoingUserName, s.IncomingUserName, s.Status.ToString(),
            s.TotalVarianceCostTzs, s.TotalVarianceRetailTzs, s.OpenedAt, s.ClosedAt,
            s.CountLines.Select(l => new BarShiftCountLineDto(
                l.BarProductId, l.ProductName, l.ExpectedSealedUnits, l.ExpectedOpenFraction,
                l.CountedSealedUnits, l.CountedEmptyBottles, l.MeasureMethod.ToString(),
                l.CountedOpenGrams, l.CountedOpenFraction, l.VarianceUnits, l.WithinTolerance,
                l.VarianceCostTzs, l.VarianceRetailTzs
            )).ToList()
        )).ToList();

        BarVenueGuestConfigDto? guestConfigDto = null;
        if (buId.HasValue)
        {
            var cfg = await _db.BarVenueGuestConfigs.AsNoTracking()
                .FirstOrDefaultAsync(c => c.BusinessUnitId == buId.Value, ct);
            if (cfg != null)
            {
                guestConfigDto = new BarVenueGuestConfigDto(
                    cfg.Id, cfg.BusinessUnitId, cfg.VenueDisplayName, cfg.VenueQrToken,
                    cfg.WifiSsid, cfg.WifiPassword, cfg.LipaNambaCode, cfg.LipaNambaName,
                    cfg.GoogleReviewUrl, cfg.LoyaltyTargetStamps, cfg.LoyaltyRewardTitle, cfg.AllowGuestOrdering);
            }
        }

        var feedbackList = await _db.BarGuestFeedbacks.AsNoTracking()
            .Where(f => !buId.HasValue || f.BusinessUnitId == buId.Value)
            .OrderByDescending(f => f.CreatedAt)
            .Take(25)
            .Select(f => new BarGuestFeedbackDto(f.Id, f.VenueTableId, f.TableLabel, f.OrderNumber, f.Rating, f.Comment, f.Acknowledged, f.CreatedAt))
            .ToListAsync(ct);

        return new BarWorkspaceSnapshotDto(
            buId, stationDtos, zoneDtos, productDtos, recipeDtos,
            grnDtos, restockDtos, orderDtos,
            allTicketDtos.OrderByDescending(t => t.CreatedAt).ToList(),
            breakageDtos, shiftDtos, guestConfigDto, feedbackList,
            buId.HasValue ? await FloorPlan.LoadAsync(_db, buId.Value, zoneDtos, ct) : null,
            buId.HasValue ? await BarStockPolicy.OverrideUntilAsync(_db, buId.Value, ct) : null);
    }
}

// ─── 2. TWO-TIER GRN (CRATES + LOOSE -> PENDING -> MANAGER PIN APPROVE) ──────

public record SubmitBarGrnCommand(
    Guid BarProductId,
    string SupplierName,
    string? SupplierInvoiceRef,
    int CratesReceived,
    int LooseUnitsReceived,
    decimal UnitCostTzs,
    string? Notes,
    Guid ActorUserId,
    string? InvoiceAttachmentName = null,
    string? InvoiceAttachmentDataUrl = null
) : IRequest<BarGrnDto>;

public class SubmitBarGrnCommandHandler : IRequestHandler<SubmitBarGrnCommand, BarGrnDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly INotificationService? _notifications;
    public SubmitBarGrnCommandHandler(IMagiqueDbContext db, INotificationService? notifications = null)
    {
        _db = db;
        _notifications = notifications;
    }

    public async Task<BarGrnDto> Handle(SubmitBarGrnCommand request, CancellationToken ct)
    {
        var product = await _db.BarProducts.FirstOrDefaultAsync(p => p.Id == request.BarProductId, ct)
            ?? throw new KeyNotFoundException("Bar product not found.");

        int unitsPerCrate = product.UnitsPerCrate > 0 ? product.UnitsPerCrate : 1;
        int totalUnits = (Math.Max(0, request.CratesReceived) * unitsPerCrate) + Math.Max(0, request.LooseUnitsReceived);
        if (totalUnits <= 0)
            throw new InvalidOperationException("Total received units must be greater than zero.");

        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        int countToday = await _db.BarGrnReceipts.CountAsync(g => g.CreatedAt.Date == DateTime.UtcNow.Date, ct) + 1;
        decimal unitCost = request.UnitCostTzs > 0 ? request.UnitCostTzs : product.CostPriceTzs;

        var grn = new BarGrnReceipt
        {
            BusinessUnitId = product.BusinessUnitId,
            GrnNumber = $"GRN-{DateTime.UtcNow:yyyyMMdd}-{countToday:D4}",
            BarProductId = product.Id,
            SupplierName = string.IsNullOrWhiteSpace(request.SupplierName) ? "Approved Supplier" : request.SupplierName.Trim(),
            SupplierInvoiceRef = request.SupplierInvoiceRef?.Trim(),
            CratesReceived = Math.Max(0, request.CratesReceived),
            LooseUnitsReceived = Math.Max(0, request.LooseUnitsReceived),
            TotalUnits = totalUnits,
            UnitCostTzs = unitCost,
            TotalCostTzs = totalUnits * unitCost,
            Status = BarGrnStatus.Pending,
            SubmittedByUserId = request.ActorUserId,
            SubmittedByName = actor?.FullName ?? "Store Keeper",
            Notes = request.Notes?.Trim(),
            InvoiceAttachmentName = request.InvoiceAttachmentName?.Trim(),
            InvoiceAttachmentDataUrl = request.InvoiceAttachmentDataUrl
        };

        await _db.BarGrnReceipts.AddAsync(grn, ct);
        await _db.SaveChangesAsync(ct);

        await BarNotificationEmitter.NotifyGrnSubmittedAsync(
            _notifications, grn.BusinessUnitId, grn.Id, grn.GrnNumber, grn.SupplierName, request.ActorUserId, ct);

        return new BarGrnDto(
            grn.Id, grn.GrnNumber, product.Id, product.Name, grn.SupplierName, grn.SupplierInvoiceRef,
            grn.CratesReceived, grn.LooseUnitsReceived, grn.TotalUnits, grn.UnitCostTzs, grn.TotalCostTzs,
            grn.Status.ToString(), grn.SubmittedByName, null, grn.CreatedAt, null,
            grn.InvoiceAttachmentName, grn.InvoiceAttachmentDataUrl);
    }
}

public record ApproveBarGrnCommand(Guid GrnId, bool Approve, string? Pin, Guid ActorUserId,
    decimal? UnitCostTzs = null) : IRequest<BarGrnDto>;

public class ApproveBarGrnCommandHandler : IRequestHandler<ApproveBarGrnCommand, BarGrnDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly ISecurityAuditService _audit;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly IGeneralLedgerService? _glService;

    public ApproveBarGrnCommandHandler(IMagiqueDbContext db, ISecurityAuditService audit, IStepUpPinVerifier? pinVerifier = null, IGeneralLedgerService? glService = null)
    {
        _db = db;
        _audit = audit;
        _pinVerifier = pinVerifier;
        _glService = glService;
    }

    public async Task<BarGrnDto> Handle(ApproveBarGrnCommand request, CancellationToken ct)
    {
        var grn = await _db.BarGrnReceipts.Include(g => g.BarProduct).FirstOrDefaultAsync(g => g.Id == request.GrnId, ct)
            ?? throw new KeyNotFoundException("GRN receipt not found.");

        if (grn.Status != BarGrnStatus.Pending)
            throw new InvalidOperationException($"GRN {grn.GrnNumber} is already {grn.Status}.");

        var reviewer = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == request.ActorUserId, ct);
        if (_pinVerifier != null &&
            (!reviewer.GetAllAssignedRoles().Contains(UserRole.MainStoreManager) ||
             !string.IsNullOrWhiteSpace(request.Pin)))
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: request.Approve ? "BAR_GRN_APPROVED" : "BAR_GRN_REJECTED",
                category: "BAR_INVENTORY",
                resource: "BarGrnReceipt",
                resourceId: grn.GrnNumber,
                notes: $"{(request.Approve ? "Approved" : "Rejected")} {grn.TotalUnits} unit(s) of {grn.BarProduct?.Name}",
                cancellationToken: ct);
        }

        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        if (request.Approve)
        {
            var cost = request.UnitCostTzs ?? grn.UnitCostTzs;
            if (cost <= 0 || cost > 999999999)
                throw new InvalidOperationException("Enter a valid purchase price per unit before approval.");
            grn.UnitCostTzs = cost;
            grn.TotalCostTzs = cost * grn.TotalUnits;
        }
        grn.Status = request.Approve ? BarGrnStatus.Approved : BarGrnStatus.Rejected;
        grn.ApprovedByUserId = request.ActorUserId;
        grn.ApprovedByName = actor?.FullName ?? "Manager";
        grn.ApprovedAt = DateTime.UtcNow;

        if (request.Approve && grn.BarProduct != null)
        {
            grn.BarProduct.ReceiveStockToMainStore(grn.TotalUnits);
            if (grn.UnitCostTzs > 0) grn.BarProduct.CostPriceTzs = grn.UnitCostTzs;

            await _db.BarStockMovements.AddAsync(new BarStockMovement
            {
                BusinessUnitId = grn.BusinessUnitId,
                BarProductId = grn.BarProductId,
                MovementType = BarStockMovementType.PurchaseReceive,
                DeltaMainStoreUnits = grn.TotalUnits,
                BalanceMainStoreAfter = grn.BarProduct.MainStoreUnits,
                BalanceFrontBarAfter = grn.BarProduct.FrontBarUnits,
                BalanceOpenMlAfter = grn.BarProduct.FrontBarOpenMl,
                UnitCostTzs = grn.UnitCostTzs,
                PerformedByUserId = request.ActorUserId,
                ReferenceCode = grn.GrnNumber,
                ReferenceEntityId = grn.Id,
                Notes = $"Two-tier GRN approved ({grn.CratesReceived} crates + {grn.LooseUnitsReceived} loose) from {grn.SupplierName}"
            }, ct);

            if (_glService != null && grn.TotalCostTzs > 0)
            {
                await _glService.PostInventoryCogsAsync(grn.BusinessUnitId, grn.GrnNumber, grn.TotalCostTzs, isPurchaseReceipt: true, request.ActorUserId, ct);
            }
        }

        await _db.SaveChangesAsync(ct);

        await _audit.LogAsync(
            action: request.Approve ? "BAR_GRN_COMMITTED" : "BAR_GRN_REJECTED",
            category: "BAR_INVENTORY",
            resource: "BarGrnReceipt",
            resourceId: grn.GrnNumber,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: grn.BusinessUnitId,
            isSuccess: true,
            cancellationToken: ct);

        return new BarGrnDto(
            grn.Id, grn.GrnNumber, grn.BarProductId, grn.BarProduct?.Name ?? "", grn.SupplierName,
            grn.SupplierInvoiceRef, grn.CratesReceived, grn.LooseUnitsReceived, grn.TotalUnits,
            grn.UnitCostTzs, grn.TotalCostTzs, grn.Status.ToString(), grn.SubmittedByName,
            grn.ApprovedByName, grn.CreatedAt, grn.ApprovedAt,
            grn.InvoiceAttachmentName, grn.InvoiceAttachmentDataUrl);
    }
}

// ─── 3. RESTOCK REQUESTS & DUAL-PIN TRANSFERS + EMPTY BOTTLE EXCHANGE ────────

public record CreateBarRestockCommand(
    Guid BarStationId,
    Guid BarProductId,
    int RequestedUnits,
    string? Notes,
    Guid ActorUserId
) : IRequest<BarRestockDto>;

public class CreateBarRestockCommandHandler : IRequestHandler<CreateBarRestockCommand, BarRestockDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly INotificationService? _notifications;
    public CreateBarRestockCommandHandler(IMagiqueDbContext db, INotificationService? notifications = null)
    {
        _db = db;
        _notifications = notifications;
    }

    public async Task<BarRestockDto> Handle(CreateBarRestockCommand request, CancellationToken ct)
    {
        if (request.RequestedUnits <= 0) throw new InvalidOperationException("Requested units must be greater than zero.");
        var station = await _db.BarStations.FirstOrDefaultAsync(s => s.Id == request.BarStationId, ct)
            ?? throw new KeyNotFoundException("Bar station not found.");
        var product = await _db.BarProducts.FirstOrDefaultAsync(p => p.Id == request.BarProductId, ct)
            ?? throw new KeyNotFoundException("Bar product not found.");

        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        int count = await _db.BarRestockTransfers.CountAsync(r => r.CreatedAt.Date == DateTime.UtcNow.Date, ct) + 1;

        var transfer = new BarRestockTransfer
        {
            BusinessUnitId = product.BusinessUnitId,
            TransferCode = $"RST-{DateTime.UtcNow:yyyyMMdd}-{count:D4}",
            BarStationId = station.Id,
            BarProductId = product.Id,
            RequestedUnits = request.RequestedUnits,
            Status = BarRestockStatus.Pending,
            RequestedByUserId = request.ActorUserId,
            RequestedByName = actor?.FullName ?? "Counter Staff",
            Notes = request.Notes?.Trim()
        };

        await _db.BarRestockTransfers.AddAsync(transfer, ct);
        await _db.SaveChangesAsync(ct);

        await BarNotificationEmitter.NotifyRestockRequestedAsync(
            _notifications, transfer.BusinessUnitId, transfer.Id, product.Name, transfer.RequestedUnits, request.ActorUserId, ct);

        return new BarRestockDto(
            transfer.Id, transfer.TransferCode, station.Id, station.Name, product.Id, product.Name,
            transfer.RequestedUnits, transfer.IssuedUnits, transfer.EmptyBottlesReturned,
            transfer.Status.ToString(), transfer.RequestedByName, null, null, transfer.CreatedAt);
    }
}

public record FulfillBarRestockCommand(
    Guid TransferId,
    int IssuedUnits,
    int EmptyBottlesReturned,
    string? Pin,
    Guid ActorUserId,
    string? ReceiverPin = null,
    string? AllocationDeviceId = null,
    int AllocationUnits = 0
) : IRequest<BarRestockDto>;

public class FulfillBarRestockCommandHandler : IRequestHandler<FulfillBarRestockCommand, BarRestockDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly INotificationService? _notifications;

    public FulfillBarRestockCommandHandler(IMagiqueDbContext db, IStepUpPinVerifier? pinVerifier = null, INotificationService? notifications = null)
    {
        _db = db;
        _pinVerifier = pinVerifier;
        _notifications = notifications;
    }

    public async Task<BarRestockDto> Handle(FulfillBarRestockCommand request, CancellationToken ct)
    {
        var transfer = await _db.BarRestockTransfers
            .Include(r => r.BarStation)
            .Include(r => r.BarProduct)
            .FirstOrDefaultAsync(r => r.Id == request.TransferId, ct)
            ?? throw new KeyNotFoundException("Restock transfer not found.");

        if (transfer.Status != BarRestockStatus.Pending)
            throw new InvalidOperationException($"Transfer {transfer.TransferCode} is already {transfer.Status} and cannot be dispatched again.");

        var product = transfer.BarProduct ?? throw new KeyNotFoundException("Product not found.");
        int units = request.IssuedUnits > 0 ? request.IssuedUnits : transfer.RequestedUnits;
        if (request.AllocationUnits < 0 || request.AllocationUnits > units ||
            (request.AllocationUnits > 0 && string.IsNullOrWhiteSpace(request.AllocationDeviceId)))
            throw new InvalidOperationException("Check terminal allocation quantity.");
        if (request.AllocationUnits > 0)
        {
            if (!await _db.SystemSettings.AnyAsync(s => s.BusinessUnitId == transfer.BusinessUnitId &&
                s.Key == "offline-terminal-" + request.AllocationDeviceId && s.Value != "disabled", ct))
                throw new InvalidOperationException("Select a prepared POS terminal.");
        }

        var dispatcher = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == request.ActorUserId, ct);
        if (_pinVerifier != null && !dispatcher.GetAllAssignedRoles().Contains(UserRole.MainStoreManager))
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "BAR_RESTOCK_DISPATCHED",
                category: "BAR_INVENTORY",
                resource: "BarRestockTransfer",
                resourceId: transfer.TransferCode,
                notes: $"Dispatched {units} unit(s) of {product.Name} to {transfer.BarStation?.Name} (Empties returned: {request.EmptyBottlesReturned}); awaiting storekeeper receipt",
                cancellationToken: ct);
        }

        // Two-step asynchronous handshake: deduct from Main Store into In-Transit (`Dispatched`).
        // Counter balances stay unchanged until an authorized storekeeper or manager confirms receipt.
        product.DispatchFromMainStore(units);

        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        transfer.IssuedUnits = units;
        transfer.EmptyBottlesReturned = Math.Max(0, request.EmptyBottlesReturned);
        transfer.Status = BarRestockStatus.Dispatched;
        transfer.DispatchedByUserId = request.ActorUserId;
        transfer.DispatchedByName = actor?.FullName ?? "Store Manager";
        transfer.DispatchedAt = DateTime.UtcNow;

        await _db.BarStockMovements.AddAsync(new BarStockMovement
        {
            BusinessUnitId = transfer.BusinessUnitId,
            BarProductId = transfer.BarProductId,
            MovementType = BarStockMovementType.TransferToFrontBar,
            DeltaMainStoreUnits = -units,
            DeltaFrontBarUnits = 0,
            BalanceMainStoreAfter = product.MainStoreUnits,
            BalanceFrontBarAfter = product.FrontBarUnits,
            BalanceOpenMlAfter = product.FrontBarOpenMl,
            UnitCostTzs = product.CostPriceTzs > 0 ? product.CostPriceTzs : product.PriceTzs,
            PerformedByUserId = request.ActorUserId,
            ReferenceCode = transfer.TransferCode,
            ReferenceEntityId = transfer.Id,
            Notes = $"Dispatched from Main Store to {transfer.BarStation?.Name}; direct transfer"
        }, ct);

        // The store manager's transfer immediately credits the destination counter.
        var counterBalance = await _db.StationStockBalances.FirstOrDefaultAsync(
            b => b.BarStationId == transfer.BarStationId && b.BarProductId == transfer.BarProductId, ct);
        if (counterBalance == null)
        {
            counterBalance = new StationStockBalance
            {
                BusinessUnitId = transfer.BusinessUnitId,
                BarStationId = transfer.BarStationId,
                BarProductId = transfer.BarProductId,
                MinReorderPoint = product.MinReorderPoint
            };
            await _db.StationStockBalances.AddAsync(counterBalance, ct);
        }
        counterBalance.SealedUnits += units;
        if (request.AllocationUnits > 0)
        {
            counterBalance.ReservedUnits += request.AllocationUnits;
            _db.BarTerminalStockAllocations.Add(new BarTerminalStockAllocation
            {
                BusinessUnitId = transfer.BusinessUnitId, DeviceId = request.AllocationDeviceId!,
                BarProductId = transfer.BarProductId, StationStockBalanceId = counterBalance.Id,
                RemainingUnits = request.AllocationUnits
            });
        }
        counterBalance.EmptyBottlesOnHand = Math.Max(0, counterBalance.EmptyBottlesOnHand - transfer.EmptyBottlesReturned);
        counterBalance.UpdatedAt = DateTime.UtcNow;
        product.ReceiveToFrontBar(units);
        transfer.Status = BarRestockStatus.Received;
        transfer.ReceivedByUserId = request.ActorUserId;
        transfer.ReceivedByName = actor?.FullName ?? "Store Manager";
        transfer.ReceivedAt = DateTime.UtcNow;
        transfer.ReceiverPinConfirmed = "DIRECT_TRANSFER";
        await _db.BarStockMovements.AddAsync(new BarStockMovement
        {
            BusinessUnitId = transfer.BusinessUnitId,
            BarProductId = transfer.BarProductId,
            MovementType = BarStockMovementType.TransferToFrontBar,
            DeltaFrontBarUnits = units,
            BalanceMainStoreAfter = product.MainStoreUnits,
            BalanceFrontBarAfter = product.FrontBarUnits,
            BalanceOpenMlAfter = product.FrontBarOpenMl,
            UnitCostTzs = product.CostPriceTzs > 0 ? product.CostPriceTzs : product.PriceTzs,
            PerformedByUserId = request.ActorUserId,
            ReferenceCode = transfer.TransferCode,
            ReferenceEntityId = transfer.Id,
            Notes = $"Direct transfer to {transfer.BarStation?.Name}"
        }, ct);
        await _db.SaveChangesAsync(ct);

        await BarNotificationEmitter.NotifyRestockFulfilledAsync(
            _notifications, transfer.BusinessUnitId, transfer.Id, product.Name, transfer.IssuedUnits, request.ActorUserId, ct);

        return new BarRestockDto(
            transfer.Id, transfer.TransferCode, transfer.BarStationId, transfer.BarStation?.Name ?? "",
            transfer.BarProductId, product.Name, transfer.RequestedUnits, transfer.IssuedUnits,
            transfer.EmptyBottlesReturned, transfer.Status.ToString(), transfer.RequestedByName,
            transfer.DispatchedByName, transfer.ReceivedByName, transfer.CreatedAt);
    }
}

public record ConfirmBarRestockReceiptCommand(
    Guid TransferId,
    string? Pin,
    Guid ActorUserId,
    string? Notes = null
) : IRequest<BarRestockDto>;

public class ConfirmBarRestockReceiptCommandHandler : IRequestHandler<ConfirmBarRestockReceiptCommand, BarRestockDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public ConfirmBarRestockReceiptCommandHandler(IMagiqueDbContext db, IStepUpPinVerifier? pinVerifier = null)
    {
        _db = db;
        _pinVerifier = pinVerifier;
    }

    public async Task<BarRestockDto> Handle(ConfirmBarRestockReceiptCommand request, CancellationToken ct)
    {
        var transfer = await _db.BarRestockTransfers
            .Include(r => r.BarStation)
            .Include(r => r.BarProduct)
            .FirstOrDefaultAsync(r => r.Id == request.TransferId, ct)
            ?? throw new KeyNotFoundException("Restock transfer not found.");

        if (transfer.Status != BarRestockStatus.Dispatched)
            throw new InvalidOperationException($"Transfer {transfer.TransferCode} must be Dispatched before counter receipt can be confirmed (current: {transfer.Status}).");

        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct)
            ?? throw new KeyNotFoundException("Receiving user not found.");

        if (!actor.GetAllAssignedRoles().Any(role => role is UserRole.MainStoreManager or UserRole.BarOperationsManager or
            UserRole.BarSupervisor or UserRole.GroupBarManager or UserRole.DirectorOfOperations or UserRole.SystemAdministrator))
            throw new InvalidOperationException("Only an authorized storekeeper or manager can confirm counter stock deliveries.");

        if (transfer.DispatchedByUserId.HasValue && transfer.DispatchedByUserId.Value == request.ActorUserId)
            throw new InvalidOperationException("The dispatcher cannot confirm receipt of their own restock transfer.");

        var product = transfer.BarProduct ?? throw new KeyNotFoundException("Product not found.");
        int units = transfer.IssuedUnits > 0 ? transfer.IssuedUnits : transfer.RequestedUnits;

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "BAR_RESTOCK_RECEIVED",
                category: "BAR_INVENTORY",
                resource: "BarRestockTransfer",
                resourceId: transfer.TransferCode,
                notes: $"Storekeeper or manager {actor.FullName} confirmed counter receipt of {units} unit(s) of {product.Name} at {transfer.BarStation?.Name}",
                cancellationToken: ct);
        }

        product.ReceiveToFrontBar(units);

        var balance = await _db.StationStockBalances.FirstOrDefaultAsync(
            b => b.BarStationId == transfer.BarStationId && b.BarProductId == transfer.BarProductId, ct);
        if (balance == null)
        {
            balance = new StationStockBalance
            {
                BusinessUnitId = transfer.BusinessUnitId,
                BarStationId = transfer.BarStationId,
                BarProductId = transfer.BarProductId,
                SealedUnits = units,
                MinReorderPoint = product.MinReorderPoint
            };
            await _db.StationStockBalances.AddAsync(balance, ct);
        }
        else
        {
            balance.SealedUnits += units;
            balance.EmptyBottlesOnHand = Math.Max(0, balance.EmptyBottlesOnHand - transfer.EmptyBottlesReturned);
            balance.UpdatedAt = DateTime.UtcNow;
        }

        var allocationPlan = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == transfer.BusinessUnitId &&
            s.Key == "restock-allocation-" + transfer.Id, ct);
        if (allocationPlan != null)
        {
            using var plan = System.Text.Json.JsonDocument.Parse(allocationPlan.Value);
            var device = plan.RootElement.GetProperty("device").GetString()!;
            var reserved = plan.RootElement.GetProperty("units").GetInt32();
            if (reserved <= 0 || reserved > units || !await _db.SystemSettings.AnyAsync(s =>
                s.BusinessUnitId == transfer.BusinessUnitId && s.Key == "offline-terminal-" + device && s.Value != "disabled", ct))
                throw new InvalidOperationException("Terminal allocation is no longer valid. Review the transfer.");
            balance.ReservedUnits += reserved;
            _db.BarTerminalStockAllocations.Add(new BarTerminalStockAllocation { BusinessUnitId = transfer.BusinessUnitId,
                DeviceId = device, BarProductId = transfer.BarProductId, StationStockBalanceId = balance.Id, RemainingUnits = reserved });
            _db.SystemSettings.Remove(allocationPlan);
        }
        transfer.Status = BarRestockStatus.Received;
        transfer.ReceivedByUserId = actor.Id;
        transfer.ReceivedByName = actor.FullName;
        transfer.ReceiverPinConfirmed = _pinVerifier != null ? "VERIFIED_BARTENDER_PIN" : "UNVERIFIED_PIN_DEV";
        transfer.ReceivedAt = DateTime.UtcNow;
        if (!string.IsNullOrWhiteSpace(request.Notes))
        {
            transfer.Notes = string.IsNullOrWhiteSpace(transfer.Notes)
                ? request.Notes.Trim()
                : $"{transfer.Notes} | Receipt: {request.Notes.Trim()}";
        }

        await _db.BarStockMovements.AddAsync(new BarStockMovement
        {
            BusinessUnitId = transfer.BusinessUnitId,
            BarProductId = transfer.BarProductId,
            MovementType = BarStockMovementType.TransferToFrontBar,
            DeltaMainStoreUnits = 0,
            DeltaFrontBarUnits = units,
            BalanceMainStoreAfter = product.MainStoreUnits,
            BalanceFrontBarAfter = product.FrontBarUnits,
            BalanceOpenMlAfter = product.FrontBarOpenMl,
            UnitCostTzs = product.CostPriceTzs > 0 ? product.CostPriceTzs : product.PriceTzs,
            PerformedByUserId = actor.Id,
            ReferenceCode = transfer.TransferCode,
            ReferenceEntityId = transfer.Id,
            Notes = $"Counter receipt confirmed by Bartender {actor.FullName} at {transfer.BarStation?.Name}"
        }, ct);

        await _db.SaveChangesAsync(ct);

        return new BarRestockDto(
            transfer.Id, transfer.TransferCode, transfer.BarStationId, transfer.BarStation?.Name ?? "",
            transfer.BarProductId, product.Name, transfer.RequestedUnits, transfer.IssuedUnits,
            transfer.EmptyBottlesReturned, transfer.Status.ToString(), transfer.RequestedByName,
            transfer.DispatchedByName, transfer.ReceivedByName, transfer.CreatedAt);
    }
}

// ─── 4. UNIFIED MULTI-COUNTER POS ORDER + PAY-FIRST / OPEN TAB ROUTING ───────

public record CreateBarOrderItemInput(
    Guid? BarProductId,
    Guid? DrinkRecipeId,
    string SaleMode, // WholeUnit, SingleTot, DoubleTot, CocktailRecipe, Portion
    int Quantity
);

public record CreateBarOrderCommand(
    Guid? BusinessUnitId,
    Guid? VenueTableId,
    string? TableOrTabLabel,
    string? PaymentModeOverride, // Optional: "PayFirst" or "OpenTab"
    List<CreateBarOrderItemInput> Items,
    Guid WaiterUserId,
    Guid? ActiveOrderId = null,
    Guid? BarGuestProfileId = null,
    bool ManagerAmendment = false,
    string? OfflineDeviceId = null
) : IRequest<BarOrderDto>;

public class CreateBarOrderCommandHandler : IRequestHandler<CreateBarOrderCommand, BarOrderDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly INotificationService? _notifications;
    private readonly ISecurityAuditService? _stockAudit;
    public CreateBarOrderCommandHandler(IMagiqueDbContext db, INotificationService? notifications = null, ISecurityAuditService? stockAudit = null)
    {
        _db = db;
        _notifications = notifications;
        _stockAudit = stockAudit;
    }

    public async Task<BarOrderDto> Handle(CreateBarOrderCommand request, CancellationToken ct)
    {
        if (request.Items == null || request.Items.Count == 0)
            throw new InvalidOperationException("Order must contain at least one item.");

        BarOrder? existingOrder = null;
        if (request.ActiveOrderId.HasValue)
        {
            existingOrder = await _db.BarOrders
                .Include(o => o.Items)
                .Include(o => o.Tickets)
                .FirstOrDefaultAsync(o => o.Id == request.ActiveOrderId.Value, ct)
                ?? throw new KeyNotFoundException("Active tab order not found.");
            if (await _db.BarSplitBills.AnyAsync(b => b.BarOrderId == existingOrder.Id, ct))
                throw new InvalidOperationException("This order has split bills. Finish or remove the split before adding items.");

            if (!request.ManagerAmendment && existingOrder.WaiterUserId != request.WaiterUserId) throw new UnauthorizedAccessException("Only the bill owner can append items.");
            if (existingOrder.Status != BarOrderStatus.Open ||
                (!request.ManagerAmendment && existingOrder.PaymentStatus == BarPaymentStatus.Paid))
                throw new InvalidOperationException("Cannot append items to a closed or paid order.");
        }

        VenueTable? table = null;
        var effectiveTableId = request.VenueTableId ?? existingOrder?.VenueTableId;
        if (effectiveTableId.HasValue)
        {
            table = await _db.VenueTables.Include(t => t.VenueZone)
                .FirstOrDefaultAsync(t => t.Id == effectiveTableId.Value, ct);
        }

        Guid buId = request.BusinessUnitId
            ?? existingOrder?.BusinessUnitId
            ?? table?.BusinessUnitId
            ?? await _db.BarStations.Select(s => s.BusinessUnitId).FirstOrDefaultAsync(ct);

        if (request.BarGuestProfileId.HasValue && !await _db.BarGuestProfiles.AnyAsync(
            g => g.Id == request.BarGuestProfileId && g.BusinessUnitId == buId, ct))
            throw new InvalidOperationException("Select a guest from this venue.");

        var stations = await _db.BarStations.AsNoTracking()
            .Where(s => s.BusinessUnitId == buId && s.IsActive).ToListAsync(ct);
        var defaultStation = stations.FirstOrDefault()
            ?? throw new InvalidOperationException("No active bar stations configured for this business unit.");
        var stationMap = stations.ToDictionary(s => s.Id);

        if ((table != null && table.BusinessUnitId != buId) ||
            (effectiveTableId.HasValue && table == null) ||
            (existingOrder != null && existingOrder.BusinessUnitId != buId))
            throw new InvalidOperationException("Select a table and order from the same venue.");
        if (existingOrder != null && existingOrder.VenueTableId != effectiveTableId)
            throw new InvalidOperationException("Cannot change the table while adding items.");
        if (table != null && (!table.IsActive || await _db.BarOrders.AnyAsync(o =>
            o.VenueTableId == table.Id && o.Status == BarOrderStatus.Open &&
            o.PaymentStatus != BarPaymentStatus.Paid && o.WaiterUserId != request.WaiterUserId, ct)))
            throw new InvalidOperationException("Meza haipatikani. Chagua meza nyingine. / Table unavailable.");
        if (table != null && table.LockedByUserId.HasValue && table.LockedByUserId != request.WaiterUserId &&
            table.LockedUntilUtc.HasValue && table.LockedUntilUtc.Value > DateTime.UtcNow)
            throw new InvalidOperationException(
                $"Meza {table.Label} inahudumiwa na {table.LockedByName ?? "mhudumu mwingine"}. / Table {table.Label} is currently held by {table.LockedByName ?? "another waiter"}.");
        if (table != null && table.LockedByUserId.HasValue)
        {
            table.LockedByUserId = null;
            table.LockedByName = null;
            table.LockedUntilUtc = null;
        }
        // Clients can request stricter payment only. Never downgrade the counter or zone.
        var paymentMode = existingOrder?.PaymentMode ?? table?.VenueZone?.PaymentMode ?? BarPaymentMode.OpenTab;
        if (existingOrder == null && string.Equals(request.PaymentModeOverride, "PayFirst", StringComparison.OrdinalIgnoreCase))
            paymentMode = BarPaymentMode.PayFirst;

        var waiter = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.WaiterUserId, ct);
        BarOrder order;
        if (existingOrder != null)
        {
            order = existingOrder;
            if (request.BarGuestProfileId.HasValue && !order.BarGuestProfileId.HasValue)
                order.BarGuestProfileId = request.BarGuestProfileId;
            order.UpdatedAt = DateTime.UtcNow;
        }
        else
        {
            order = new BarOrder
            {
                BusinessUnitId = buId,
                OrderNumber = $"ORD-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid():N}",
                VenueTableId = table?.Id,
                TableOrTabLabel = !string.IsNullOrWhiteSpace(request.TableOrTabLabel)
                    ? request.TableOrTabLabel.Trim()
                    : table?.Label ?? "Counter Walk-in",
                BarGuestProfileId = request.BarGuestProfileId,
                WaiterUserId = request.WaiterUserId,
                WaiterName = waiter?.FullName ?? "Waiter",
                PaymentMode = paymentMode,
                PaymentStatus = BarPaymentStatus.Unpaid,
                Status = BarOrderStatus.Open,
                PaymentMethod = paymentMode == BarPaymentMode.PayFirst ? "Pending Payment" : "Open Tab"
            };
        }

        var newOrderItems = new List<BarOrderItem>();

        foreach (var line in request.Items)
        {
            if (line.Quantity <= 0)
                throw new InvalidOperationException("Order item quantity must be greater than zero.");
            Enum.TryParse<BarOrderItemSaleMode>(line.SaleMode, true, out var saleMode);
            if (saleMode == 0) saleMode = BarOrderItemSaleMode.WholeUnit;

            if (line.DrinkRecipeId.HasValue)
            {
                var recipe = await _db.DrinkRecipes.FirstOrDefaultAsync(r => r.Id == line.DrinkRecipeId.Value && r.BusinessUnitId == buId, ct)
                    ?? throw new KeyNotFoundException("Drink recipe not found.");
                Guid stationId = recipe.DefaultStationId
                    ?? stations.FirstOrDefault(s => s.StationType == BarStationType.Cocktail)?.Id
                    ?? defaultStation.Id;

                newOrderItems.Add(new BarOrderItem
                {
                    BarOrderId = order.Id,
                    BarStationId = stationId,
                    DrinkRecipeId = recipe.Id,
                    SaleMode = BarOrderItemSaleMode.CocktailRecipe,
                    ItemName = recipe.Name,
                    Quantity = line.Quantity,
                    UnitPriceTzs = recipe.SellingPriceTzs,
                    LineTotalTzs = recipe.SellingPriceTzs * line.Quantity
                });
            }
            else if (line.BarProductId.HasValue)
            {
                var prod = await _db.BarProducts.FirstOrDefaultAsync(p => p.Id == line.BarProductId.Value && p.BusinessUnitId == buId && p.IsActive, ct)
                    ?? throw new KeyNotFoundException("Bar product not found.");
                Guid stationId = prod.DefaultStationId ?? defaultStation.Id;
                // Zone -> Counter routing: if this table's zone has a dedicated bar counter (e.g. VIP Zone -> VIP Bar),
                // route bar drinks there automatically while keeping Kitchen / Chipsi / Shisha items on their own stations.
                if (table?.VenueZone?.DefaultBarStationId is Guid zoneStationId &&
                    stationMap.TryGetValue(zoneStationId, out var zoneStation) &&
                    prod.TrackingMode != BarProductTrackingMode.PortionOrService)
                {
                    var prodDefaultType = prod.DefaultStationId.HasValue && stationMap.TryGetValue(prod.DefaultStationId.Value, out var pd)
                        ? pd.StationType
                        : BarStationType.LocalBeerAndSoda;
                    if (prodDefaultType is not (BarStationType.Kitchen or BarStationType.Chipsi or BarStationType.Shisha))
                    {
                        stationId = zoneStation.Id;
                    }
                }

                if ((saleMode == BarOrderItemSaleMode.SingleTot || saleMode == BarOrderItemSaleMode.DoubleTot) && !prod.AllowTotSale)
                    throw new InvalidOperationException($"Tot sales are not enabled for {prod.Name}.");

                decimal unitPrice;
                string suffix = "";
                if (saleMode == BarOrderItemSaleMode.SingleTot)
                {
                    unitPrice = prod.TotSellingPriceTzs > 0 ? prod.TotSellingPriceTzs : Math.Round(prod.PriceTzs / Math.Max(1, prod.TotsPerBottle), 0);
                    suffix = " (Single Tot)";
                }
                else if (saleMode == BarOrderItemSaleMode.DoubleTot)
                {
                    decimal single = prod.TotSellingPriceTzs > 0 ? prod.TotSellingPriceTzs : Math.Round(prod.PriceTzs / Math.Max(1, prod.TotsPerBottle), 0);
                    unitPrice = single * 2m;
                    suffix = " (Double Tot)";
                }
                else
                {
                    saleMode = prod.TrackingMode == BarProductTrackingMode.PortionOrService
                        ? BarOrderItemSaleMode.Portion
                        : BarOrderItemSaleMode.WholeUnit;
                    unitPrice = prod.PriceTzs;
                }

                newOrderItems.Add(new BarOrderItem
                {
                    BarOrderId = order.Id,
                    BarStationId = stationId,
                    BarProductId = prod.Id,
                    SaleMode = saleMode,
                    ItemName = prod.Name + suffix,
                    Quantity = line.Quantity,
                    UnitPriceTzs = unitPrice,
                    LineTotalTzs = unitPrice * line.Quantity
                });
            }
        }

        if (newOrderItems.Count != request.Items.Count || newOrderItems.Any(i =>
            i.UnitPriceTzs <= 0 || !stationMap.ContainsKey(i.BarStationId ?? Guid.Empty)))
            throw new InvalidOperationException("Check product prices and active counters.");

        if (request.OfflineDeviceId != null)
        {
            foreach (var item in newOrderItems)
                await BarTerminalStock.ConsumeAsync(_db, buId, request.OfflineDeviceId, item, order.OrderNumber, request.WaiterUserId, ct);
        }
        else
        {
            if (!request.ManagerAmendment)
            {
                var dutyCheck = await StaffDutyEngine.ValidateAndEnsureDutyForOrderAsync(
                    _db, buId, request.WaiterUserId,
                    newOrderItems.Where(i => i.BarStationId.HasValue).Select(i => i.BarStationId!.Value).Distinct(),
                    DateTime.UtcNow, ct);
                if (!dutyCheck.Allowed)
                    throw new DutyEnforcementException(dutyCheck);
                order.BusinessDate ??= dutyCheck.BusinessDate;
                order.ReportingShiftName ??= dutyCheck.ReportingShiftName;
            }
            await BarStationStockHelper.ValidateOrderAvailabilityAsync(_db, buId, newOrderItems, ct);
        }

        var effectiveModes = await BarCounterRules.ModesAsync(_db, stations, ct);
        bool requiresPrepayment = newOrderItems.All(i =>
            effectiveModes[i.BarStationId!.Value] is BarPaymentMode.PayFirst or BarPaymentMode.DepositFirst);
        if (existingOrder == null && requiresPrepayment)
        {
            var firstMode = effectiveModes[newOrderItems.First().BarStationId!.Value];
            paymentMode = order.PaymentMode = firstMode;
            order.PaymentMethod = firstMode == BarPaymentMode.DepositFirst ? "Deposit Required" : "Pending Payment";
        }

        // A guest profile alone does not establish a credit authorization.
        // Require prepayment until a separately approved credit facility is available.
        if (newOrderItems.Any(i => effectiveModes[i.BarStationId!.Value] == BarPaymentMode.AuthorizedCreditOnly))
        {
            if (existingOrder != null)
                throw new InvalidOperationException("This counter requires approved credit. Create a prepaid order.");
            paymentMode = order.PaymentMode = BarPaymentMode.PayFirst;
            order.PaymentMethod = "Authorized Credit Required";
        }

        decimal projectedTotal = order.Items.Where(i => !i.IsVoided).Sum(i => i.LineTotalTzs) + newOrderItems.Sum(i => i.LineTotalTzs);

        // Enforce VIP Open Tab credit limit if configured on the zone
        if (paymentMode == BarPaymentMode.OpenTab && table?.VenueZone?.MaxTabLimitTzs is decimal maxLimit && projectedTotal > maxLimit)
        {
            throw new InvalidOperationException($"Order total ({projectedTotal:N0} TZS) exceeds zone Open Tab limit ({maxLimit:N0} TZS). Please collect payment first.");
        }

        order.TotalAmountTzs = projectedTotal;
        if (existingOrder != null && request.ManagerAmendment)
        {
            var adjustedDue = Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs);
            order.PaymentStatus = adjustedDue == 0m
                ? BarPaymentStatus.Paid
                : order.PaidAmountTzs > 0m ? BarPaymentStatus.PartiallyPaid : BarPaymentStatus.Unpaid;
        }

        // AUTO-SPLIT: Generate one BarStationTicket per unique station in this round!
        BarTicketStatus initialTicketStatus = paymentMode is BarPaymentMode.PayFirst or BarPaymentMode.DepositFirst
            ? BarTicketStatus.AwaitingPayment
            : BarTicketStatus.Queued;

        var groupedByStation = newOrderItems.GroupBy(i => i.BarStationId ?? defaultStation.Id);
        foreach (var group in groupedByStation)
        {
            stationMap.TryGetValue(group.Key, out var st);
            string codePrefix = st?.Code.Replace("STN-", "") ?? "BAR";
            var stationMode = effectiveModes[group.Key];
            var ticketStatus = stationMode is BarPaymentMode.PayFirst or BarPaymentMode.DepositFirst or BarPaymentMode.AuthorizedCreditOnly
                ? BarTicketStatus.AwaitingPayment : initialTicketStatus;
            var ticketTotal = group.Sum(i => i.LineTotalTzs);
            var requiredPayment = ticketStatus != BarTicketStatus.AwaitingPayment ? 0m :
                stationMode == BarPaymentMode.DepositFirst
                    ? decimal.Round(ticketTotal * await BarCounterRules.DepositPercentAsync(_db, st!, ct) / 100m, 2,
                        MidpointRounding.AwayFromZero)
                    : ticketTotal;
            var ticket = new BarStationTicket
            {
                BusinessUnitId = buId,
                TicketNumber = $"TKT-{codePrefix[..Math.Min(10, codePrefix.Length)]}-{Guid.NewGuid():N}",
                BarOrderId = order.Id,
                BarStationId = group.Key,
                Status = ticketStatus,
                RequiredPaymentTzs = requiredPayment,
                RequiresCreditApproval = stationMode == BarPaymentMode.AuthorizedCreditOnly
            };
            order.Tickets.Add(ticket);
            if (existingOrder != null)
            {
                await _db.BarStationTickets.AddAsync(ticket, ct);
            }
            foreach (var item in group)
            {
                item.BarStationTicketId = ticket.Id;
                // Punched/confirmed OpenTab orders deduct stock immediately ONCE on send (with concurrency lock).
                // PayFirst tickets remain AwaitingPayment and deduct upon release/issue (never twice).
                if (ticketStatus == BarTicketStatus.Queued &&
                    request.OfflineDeviceId == null &&
                    !request.ManagerAmendment &&
                    !item.StockDeducted &&
                    !item.OfflineStockDeducted &&
                    st != null &&
                    st.TracksStock)
                {
                    using var _ = await BarConcurrencyGuard.AcquireAsync($"stock:{group.Key}:{item.BarProductId ?? item.DrinkRecipeId}", ct);
                    await BarStationStockHelper.DeductOrderItemAsync(_db, group.Key, item, order.OrderNumber, order.Id, request.WaiterUserId, ct);
                    item.StockDeducted = true;
                }
            }
        }

        if (request.OfflineDeviceId == null && !request.ManagerAmendment && order.StaffDutySessionId == null)
        {
            var dutySession = await StaffDutyEngine.EnsureOrStartSessionOnAcceptedOrderAsync(
                _db, buId, request.WaiterUserId, order.Id, DateTime.UtcNow, ct);
            order.StaffDutySessionId = dutySession.Id;
            order.BusinessDate = dutySession.BusinessDate;
            order.ReportingShiftName = dutySession.ReportingShiftName;
        }

        order.Items.AddRange(newOrderItems);
        if (existingOrder != null)
        {
            await _db.BarOrderItems.AddRangeAsync(newOrderItems, ct);
        }
        else
        {
            await _db.BarOrders.AddAsync(order, ct);
        }

        if (table != null)
        {
            table.FloorStatus = VenueTableFloorStatus.Occupied;
            table.SeatedAtUtc ??= DateTime.UtcNow;
            table.LastOrderAtUtc = DateTime.UtcNow;
        }

        await _db.SaveChangesAsync(ct);

        if (_stockAudit != null && request.OfflineDeviceId == null &&
            await BarStockPolicy.OverrideUntilAsync(_db, buId, ct) is DateTime overrideUntil)
        {
            await _stockAudit.LogAsync(action: "BAR_ORDER_DURING_STOCK_EMERGENCY", category: "BAR_INVENTORY",
                resource: "BarOrder", resourceId: order.OrderNumber, actorUserId: request.WaiterUserId,
                businessUnitId: buId, isSuccess: true,
                metadataJson: System.Text.Json.JsonSerializer.Serialize(new { overrideUntil, orderId = order.Id }), cancellationToken: ct);
        }

        bool hasKitchen = order.Tickets.Any(t =>
            stationMap.TryGetValue(t.BarStationId, out var st) && st.StationType == BarStationType.Kitchen);
        bool hasBar = order.Tickets.Any(t =>
            !stationMap.TryGetValue(t.BarStationId, out var st) || st.StationType != BarStationType.Kitchen);
        await BarNotificationEmitter.NotifyNewOrderAsync(
            _notifications, buId, order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "Counter",
            hasBar, hasKitchen, request.WaiterUserId, ct);

        var itemDtos = order.Items.Select(i => new BarOrderItemDto(
            i.Id, i.BarStationId,
            i.BarStationId.HasValue && stationMap.TryGetValue(i.BarStationId.Value, out var st) ? st.Name : "Counter",
            i.BarStationTicketId, i.SaleMode.ToString(), i.ItemName, i.Quantity,
            i.UnitPriceTzs, i.LineTotalTzs, i.IsVoided, i.ReplacedByItemId, i.AmendmentReason,
            i.AmendmentApprovedByUserId, i.AmendedAtUtc, i.AmendmentDisposition)).ToList();

        var ticketDtos = order.Tickets.Select(t => new BarStationTicketDto(
            t.Id, t.TicketNumber, order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "",
            order.WaiterName ?? "", order.PaymentMode.ToString(), order.PaymentStatus.ToString(),
            t.BarStationId, stationMap.TryGetValue(t.BarStationId, out var st) ? st.Name : "Counter",
            t.Status.ToString(), t.IssuedByName, t.CreatedAt, t.IssuedAt,
            itemDtos.Where(i => i.BarStationTicketId == t.Id).ToList())).ToList();

        return new BarOrderDto(
            order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "", order.WaiterName ?? "",
            order.PaymentMode.ToString(), order.PaymentStatus.ToString(), order.Status.ToString(),
            order.TotalAmountTzs, order.PaidAmountTzs,
            Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs),
            order.CreatedAt, itemDtos, ticketDtos,
            order.VenueTableId, order.BarGuestProfileId, order.AppliedVoucherCode, order.DiscountTzs,
            NewTicketIds: newOrderItems.Where(i => i.BarStationTicketId.HasValue)
                .Select(i => i.BarStationTicketId!.Value).Distinct().ToList());
    }
}

// ─── 5. CASHIER PAYMENT CONFIRMATION (UNLOCKS PAY-FIRST COUNTER TICKETS!) ────

internal static class BarPaymentRules
{
    private static readonly string[] Methods = ["Cash", "M-Pesa", "Mixx by Yas", "Airtel Money", "Card", "HaloPesa", "Bank Transfer", "Prepaid"];

    public static async Task<(Guid Id, string Method, string? Reference)> ValidateAsync(
        IMagiqueDbContext db, Guid unit, string method, string? reference, CancellationToken ct)
    {
        var name = Methods.FirstOrDefault(m => m.Equals(method?.Trim(), StringComparison.OrdinalIgnoreCase))
            ?? throw new InvalidOperationException("Choose a valid payment method.");
        if (name == "Cash") return (Guid.NewGuid(), name, null);

        var code = reference?.Trim().ToUpperInvariant();
        if (string.IsNullOrEmpty(code))
            return (Guid.NewGuid(), name, null);
        if (code.Length > 120 || code.Any(char.IsWhiteSpace))
            throw new InvalidOperationException("Enter the transaction reference without spaces.");

        // Stable primary key also prevents concurrent submissions on different tills.
        var key = System.Text.Encoding.UTF8.GetBytes($"{unit:N}|{name}|{code}");
        var id = new Guid(System.Security.Cryptography.SHA256.HashData(key).AsSpan(0, 16));
        if (await db.BarOrderPayments.AnyAsync(p => p.Id == id ||
            (p.BusinessUnitId == unit && p.PaymentMethod == name && p.ReferenceCode != null &&
             p.ReferenceCode.Trim().ToUpper() == code), ct))
            throw new InvalidOperationException("Reference already used. Check the previous payment.");
        return (id, name, code);
    }
}

public record RecordBarOrderPaymentCommand(
    Guid BarOrderId,
    decimal AmountTzs,
    string PaymentMethod, // Cash, M-Pesa, Mixx by Yas, Airtel Money, Card
    string? ReferenceCode,
    Guid CashierUserId,
    string? ClientRequestId = null,
    Guid? SplitBillId = null,
    Guid? DebtorCreditId = null,
    Guid? PrepaidAccountId = null
) : IRequest<BarOrderDto>;

public class RecordBarOrderPaymentCommandHandler : IRequestHandler<RecordBarOrderPaymentCommand, BarOrderDto>
{
    private readonly IMagiqueDbContext _db;
    public RecordBarOrderPaymentCommandHandler(IMagiqueDbContext db) => _db = db;

    public Task<BarOrderDto> Handle(RecordBarOrderPaymentCommand request, CancellationToken ct) =>
        ApplyAsync(request, true, ct);

    internal async Task<BarOrderDto> ApplyAsync(RecordBarOrderPaymentCommand request, bool commit, CancellationToken ct)
    {
        if (request.AmountTzs <= 0) throw new InvalidOperationException("Payment amount must be positive.");
        var requestId = request.ClientRequestId?.Trim();
        if (requestId != null && (requestId.Length == 0 || requestId.Length > 120))
            throw new InvalidOperationException("Invalid payment request identifier.");
        if (requestId != null && await _db.BarOrderPayments.AnyAsync(p => p.ClientRequestId == requestId, ct))
            throw new InvalidOperationException("Payment request already processed. Refresh the bill.");

        var order = await _db.BarOrders
            .Include(o => o.Items)
            .Include(o => o.Tickets).ThenInclude(t => t.BarStation)
            .Include(o => o.Payments)
            .FirstOrDefaultAsync(o => o.Id == request.BarOrderId, ct)
            ?? throw new KeyNotFoundException("Bar order not found.");

        if (order.Status == BarOrderStatus.Voided)
            throw new InvalidOperationException("Cannot accept payment on a voided order.");

        var splits = await _db.BarSplitBills.Where(b => b.BarOrderId == order.Id).ToListAsync(ct);
        if (splits.Count > 0)
        {
            var split = splits.SingleOrDefault(b => b.Id == request.SplitBillId);
            if (split == null || split.Paid || split.AmountTzs != request.AmountTzs)
                throw new InvalidOperationException("Select an unpaid split bill and pay its exact amount.");
            split.Paid = true;
        }
        else if (request.SplitBillId.HasValue)
            throw new InvalidOperationException("Split bill not found.");

        var credits = await BarDebtorCredits.LoadAsync(_db, order.BusinessUnitId, ct);
        decimal reservedCredit = credits.Values.Where(c => c.OrderId == order.Id).Sum(c => c.Remaining + c.WrittenOff);
        if (request.DebtorCreditId.HasValue)
        {
            if (!credits.TryGetValue(request.DebtorCreditId.Value, out var credit) || credit.OrderId != order.Id ||
                request.AmountTzs > credit.Remaining) throw new InvalidOperationException("Invalid debtor payment.");
            reservedCredit -= credit.Remaining;
        }
        if (request.AmountTzs > order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs - order.CashInTransitTzs - reservedCredit ||
            request.AmountTzs != decimal.Round(request.AmountTzs, 2))
            throw new InvalidOperationException("Check the amount. Payment cannot exceed the remaining bill.");

        var verifiedInput = await BarPaymentRules.ValidateAsync(_db, order.BusinessUnitId,
            request.PaymentMethod, request.ReferenceCode, ct);
        var cashier = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.CashierUserId, ct);

        if (string.Equals(verifiedInput.Method, "Prepaid", StringComparison.OrdinalIgnoreCase))
        {
            if (!request.PrepaidAccountId.HasValue)
                throw new InvalidOperationException("Apply prepaid funds through the customer advance account workflow.");
            var accountRow = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == order.BusinessUnitId &&
                s.Category == "BarPrepaidAccount" && s.Key == "prepaid-acct-" + request.PrepaidAccountId.Value.ToString("N"), ct)
                ?? throw new InvalidOperationException("Customer advance account not found.");
            var account = System.Text.Json.JsonSerializer.Deserialize<BarAdvanceAccount>(accountRow.Value)
                ?? throw new InvalidOperationException("Customer advance account cannot be read.");
            if (account.BalanceTzs < request.AmountTzs)
                throw new InvalidOperationException("Insufficient customer advance balance.");
            accountRow.Value = System.Text.Json.JsonSerializer.Serialize(account with {
                BalanceTzs = account.BalanceTzs - request.AmountTzs, UpdatedAtUtc = DateTime.UtcNow });
            accountRow.UpdatedAt = DateTime.UtcNow;
            accountRow.UpdatedByUserId = request.CashierUserId;
        }

        var payment = new BarOrderPayment
        {
            BusinessUnitId = order.BusinessUnitId,
            BarOrderId = order.Id,
            Id = verifiedInput.Id,
            PaymentMethod = verifiedInput.Method,
            ReferenceCode = verifiedInput.Reference,
            AmountTzs = request.AmountTzs,
            ClientRequestId = requestId,
            CashierUserId = request.CashierUserId,
            CashierName = cashier?.FullName ?? "Cashier"
        };
        order.Payments.Add(payment);
        await _db.BarOrderPayments.AddAsync(payment, ct);

        order.PaidAmountTzs += request.AmountTzs;
        order.PaymentMethod = payment.PaymentMethod;
        order.UpdatedAt = DateTime.UtcNow;

        decimal netPayable = Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs);
        // Release deposit tickets only once the combined reserved amounts are
        // covered. Older tickets have no snapshot and require full payment.
        var waiting = order.Tickets.Where(t => t.Status == BarTicketStatus.AwaitingPayment).ToList();
        if (waiting.Count > 0 && waiting.All(t => t.RequiredPaymentTzs > 0) &&
            order.PaidAmountTzs >= order.Tickets.Where(t => t.Status != BarTicketStatus.Voided)
                .Sum(t => t.RequiredPaymentTzs))
        {
            foreach (var ticket in waiting) ticket.Status = BarTicketStatus.Queued;
        }
        if (order.PaidAmountTzs >= netPayable)
        {
            order.PaymentStatus = BarPaymentStatus.Paid;
            // Unlock any Pay-First tickets that were waiting for Cashier confirmation!
            foreach (var ticket in order.Tickets.Where(t => t.Status == BarTicketStatus.AwaitingPayment))
            {
                ticket.Status = BarTicketStatus.Queued;
            }
            // If all tickets are already issued, close the order
            if (order.Tickets.All(t => t.Status == BarTicketStatus.Issued || t.Status == BarTicketStatus.Voided))
            {
                order.Status = BarOrderStatus.Completed;
            }

            if (order.VenueTableId.HasValue)
            {
                bool otherUnpaidOnTable = await _db.BarOrders.AnyAsync(
                    o => o.Id != order.Id && o.VenueTableId == order.VenueTableId.Value &&
                         o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid, ct);
                if (!otherUnpaidOnTable)
                {
                    var tbl = await _db.VenueTables.FirstOrDefaultAsync(t => t.Id == order.VenueTableId.Value, ct);
                    if (tbl != null)
                    {
                        tbl.FloorStatus = VenueTableFloorStatus.NeedsClearing;
                        tbl.WaiterCallRequested = false;
                        tbl.BillRequested = false;
                        tbl.ServiceRequestedAtUtc = null;
                    }
                }
            }

            await BarGuestStatsHelper.RecordPaidOrderAsync(_db, order, ct);
        }
        else
        {
            order.PaymentStatus = BarPaymentStatus.PartiallyPaid;
        }

        if (commit) await _db.SaveChangesAsync(ct);

        var itemDtos = order.Items.Select(i => new BarOrderItemDto(
            i.Id, i.BarStationId,
            order.Tickets.FirstOrDefault(t => t.Id == i.BarStationTicketId)?.BarStation?.Name ?? "Counter",
            i.BarStationTicketId, i.SaleMode.ToString(), i.ItemName, i.Quantity,
            i.UnitPriceTzs, i.LineTotalTzs, i.IsVoided, i.ReplacedByItemId, i.AmendmentReason,
            i.AmendmentApprovedByUserId, i.AmendedAtUtc, i.AmendmentDisposition)).ToList();

        var ticketDtos = order.Tickets.Select(t => new BarStationTicketDto(
            t.Id, t.TicketNumber, order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "",
            order.WaiterName ?? "", order.PaymentMode.ToString(), order.PaymentStatus.ToString(),
            t.BarStationId, t.BarStation?.Name ?? "Counter", t.Status.ToString(),
            t.IssuedByName, t.CreatedAt, t.IssuedAt,
            itemDtos.Where(i => i.BarStationTicketId == t.Id).ToList())).ToList();

        return new BarOrderDto(
            order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "", order.WaiterName ?? "",
            order.PaymentMode.ToString(), order.PaymentStatus.ToString(), order.Status.ToString(),
            order.TotalAmountTzs, order.PaidAmountTzs,
            Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs),
            order.CreatedAt, itemDtos, ticketDtos,
            order.VenueTableId, order.BarGuestProfileId, order.AppliedVoucherCode, order.DiscountTzs);
    }
}

// ─── 6. STATION BDS TICKET ISSUE (ENFORCES PAY-FIRST LOCK & DEDUCTS STOCK) ───

public record IssueStationTicketCommand(Guid TicketId, Guid ActorUserId) : IRequest<BarStationTicketDto>;

public class IssueStationTicketCommandHandler : IRequestHandler<IssueStationTicketCommand, BarStationTicketDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly INotificationService? _notifications;
    public IssueStationTicketCommandHandler(IMagiqueDbContext db, INotificationService? notifications = null)
    {
        _db = db;
        _notifications = notifications;
    }

    public async Task<BarStationTicketDto> Handle(IssueStationTicketCommand request, CancellationToken ct)
    {
        var ticket = await _db.BarStationTickets
            .Include(t => t.BarStation)
            .Include(t => t.BarOrder).ThenInclude(o => o!.Items)
            .FirstOrDefaultAsync(t => t.Id == request.TicketId, ct)
            ?? throw new KeyNotFoundException("Station ticket not found.");

        if (ticket.Status == BarTicketStatus.AwaitingPayment)
            throw new InvalidOperationException("PAY-FIRST LOCK: This ticket cannot be dispensed until Cashier confirms payment.");
        if (ticket.Status == BarTicketStatus.Issued)
            throw new InvalidOperationException($"Ticket {ticket.TicketNumber} was already issued.");
        if (ticket.Status == BarTicketStatus.Voided)
            throw new InvalidOperationException($"Ticket {ticket.TicketNumber} is voided.");

        var order = ticket.BarOrder!;
        var station = ticket.BarStation!;
        var items = order.Items.Where(i => i.BarStationTicketId == ticket.Id && !i.IsVoided).ToList();

        if (items.Count == 0) throw new InvalidOperationException("No items to issue.");
        var itemsNeedingDeduction = items.Where(i => !i.OfflineStockDeducted && !i.StockDeducted).ToList();
        await BarStationStockHelper.ValidateOrderAvailabilityAsync(_db, order.BusinessUnitId, itemsNeedingDeduction, ct);
        // Stock deduction runs ONLY for items not already deducted on order punch/send or offline allocation.
        if (itemsNeedingDeduction.Count > 0 && (station.StationType is BarStationType.Kitchen or BarStationType.Chipsi || station.TracksStock))
        {
            foreach (var item in itemsNeedingDeduction)
            {
                using var _ = await BarConcurrencyGuard.AcquireAsync($"stock:{station.Id}:{item.BarProductId ?? item.DrinkRecipeId}", ct);
                await BarStationStockHelper.DeductOrderItemAsync(_db, station.Id, item, order.OrderNumber, order.Id, request.ActorUserId, ct);
                item.StockDeducted = true;
            }
        }

        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        ticket.Status = BarTicketStatus.Issued;
        ticket.IssuedByUserId = request.ActorUserId;
        ticket.IssuedByName = actor?.FullName ?? "Counter Staff";
        ticket.IssuedAt = DateTime.UtcNow;

        // If paid & all tickets issued, complete order
        var allTickets = await _db.BarStationTickets.Where(t => t.BarOrderId == order.Id).ToListAsync(ct);
        // Freeze the hand-off in the same transaction as the stock deduction.
        var issued = allTickets.Where(t => t.Status == BarTicketStatus.Issued).Select(t => t.Id).ToHashSet();
        var delivered = order.Items.Where(i => !i.IsVoided && i.BarStationTicketId.HasValue &&
            issued.Contains(i.BarStationTicketId.Value)).Sum(i => i.LineTotalTzs);
        ticket.BillSnapshot = System.Text.Json.JsonSerializer.Serialize(new {
            number = order.ReceiptNumber ?? order.OrderNumber, table = order.TableOrTabLabel,
            waiter = order.WaiterName, counter = station.Name, time = ticket.IssuedAt,
            sequence = issued.Count, paid = order.PaymentStatus == BarPaymentStatus.Paid,
            total = items.Sum(i => i.LineTotalTzs),
            balance = Math.Max(0m, Math.Min(delivered, order.TotalAmountTzs - order.DiscountTzs) - order.PaidAmountTzs),
            items = items.Select(i => new { name = i.ItemName, qty = i.Quantity, amount = i.LineTotalTzs })
        });
        if (order.PaymentStatus == BarPaymentStatus.Paid &&
            allTickets.All(t => t.Id == ticket.Id || t.Status == BarTicketStatus.Issued || t.Status == BarTicketStatus.Voided))
        {
            order.Status = BarOrderStatus.Completed;
        }

        await _db.SaveChangesAsync(ct);

        if (order.WaiterUserId.HasValue && order.WaiterUserId.Value != Guid.Empty && order.WaiterUserId.Value != request.ActorUserId)
        {
            await BarNotificationEmitter.NotifyTicketIssuedAsync(
                _notifications, order.WaiterUserId.Value, order.BusinessUnitId, order.Id, order.ReceiptNumber ?? order.OrderNumber, station.Name, ct);
        }

        var itemDtos = items.Select(i => new BarOrderItemDto(
            i.Id, i.BarStationId, station.Name, i.BarStationTicketId, i.SaleMode.ToString(),
            i.ItemName, i.Quantity, i.UnitPriceTzs, i.LineTotalTzs, i.IsVoided)).ToList();

        return new BarStationTicketDto(
            ticket.Id, ticket.TicketNumber, order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "",
            order.WaiterName ?? "", order.PaymentMode.ToString(), order.PaymentStatus.ToString(),
            ticket.BarStationId, station.Name, ticket.Status.ToString(),
            ticket.IssuedByName, ticket.CreatedAt, ticket.IssuedAt, itemDtos);
    }
}

internal static class BarStationStockHelper
{
    public static async Task ValidateOrderAvailabilityAsync(
        IMagiqueDbContext db, Guid unit, List<BarOrderItem> items, CancellationToken ct)
    {
        bool emergency = await BarStockPolicy.OverrideUntilAsync(db, unit, ct) is not null;
        var needs = new Dictionary<(Guid Product, Guid Station), decimal>();
        foreach (var item in items)
        {
            if (!item.BarStationId.HasValue) throw new InvalidOperationException("Counter is required.");
            if (item.BarProductId.HasValue)
            {
                var p = await db.BarProducts.AsNoTracking().SingleAsync(p => p.Id == item.BarProductId && p.BusinessUnitId == unit, ct);
                if (p.UnitType.Equals("SERVICE", StringComparison.OrdinalIgnoreCase) &&
                    !await BarStockPolicy.ServiceAvailableAsync(db, unit, p.Id, ct))
                    throw new InvalidOperationException($"Imeisha: {p.Name}.");
            }
            foreach (var need in await BarTerminalStock.NeedsAsync(db, item, ct))
            {
                var key = (need.Product, item.BarStationId.Value);
                needs[key] = needs.GetValueOrDefault(key) + need.Units;
            }
        }
        foreach (var (key, required) in needs)
        {
            var product = await db.BarProducts.AsNoTracking().SingleAsync(p => p.Id == key.Product && p.BusinessUnitId == unit, ct);
            if (product.TrackingMode == BarProductTrackingMode.PortionOrService || BarStockPolicy.IsSource(product.Category))
            {
                var batches = await db.KitchenBatches.AsNoTracking()
                    .Where(b => b.BusinessUnitId == unit && b.BarProductId == product.Id)
                    .Select(b => b.RemainingPortions - b.ReservedPortions).ToListAsync(ct);
                if (batches.Count == 0 && product.UnitType.Equals("SERVICE", StringComparison.OrdinalIgnoreCase)) continue;
                var reserved = await db.KitchenBatches.AsNoTracking().Where(b => b.BusinessUnitId == unit && b.BarProductId == product.Id)
                    .SumAsync(b => b.ReservedPortions, ct);
                if (!BarStockPolicy.CanSell(batches.Sum() + reserved, reserved, required, emergency))
                    throw new InvalidOperationException($"Hakuna stoo ya kutosha: {product.Name}.");
                continue;
            }
            var balance = await db.StationStockBalances.AsNoTracking()
                .FirstOrDefaultAsync(b => b.BarStationId == key.Station && b.BarProductId == product.Id, ct);
            bool other = balance == null && await db.StationStockBalances.AnyAsync(b => b.BarProductId == product.Id, ct);
            decimal available = balance != null ? balance.SealedUnits + balance.OpenFraction - balance.ReservedUnits
                : other ? 0m : product.FrontBarUnits + (product.VolumeMl > 0 ? (decimal)product.FrontBarOpenMl / product.VolumeMl : 0m);
            // Never consume stock reserved for an offline terminal, even in emergency mode.
            if (!BarStockPolicy.CanSell(available + (balance?.ReservedUnits ?? 0), balance?.ReservedUnits ?? 0, required, emergency))
                throw new InvalidOperationException($"Hakuna stoo ya kutosha: {product.Name}.");
        }
    }

    private static bool IsKitchenFood(BarProduct product) =>
        product.UnitType.Equals("PLATE", StringComparison.OrdinalIgnoreCase) ||
        product.Category.Equals("Food", StringComparison.OrdinalIgnoreCase) ||
        product.Category.Equals("Chipsi", StringComparison.OrdinalIgnoreCase) ||
        product.Category.Equals("Kitchen", StringComparison.OrdinalIgnoreCase);

    public static async Task DeductOrderItemAsync(
        IMagiqueDbContext db, Guid stationId, BarOrderItem item,
        string orderRef, Guid orderId, Guid actorId, CancellationToken ct)
    {
        if (item.OfflineStockDeducted) return;
        if (item.DrinkRecipeId.HasValue)
        {
            var recipe = await db.DrinkRecipes.Include(r => r.Ingredients).ThenInclude(i => i.BarProduct)
                .FirstOrDefaultAsync(r => r.Id == item.DrinkRecipeId.Value, ct);
            if (recipe == null) return;
            foreach (var ing in recipe.Ingredients)
            {
                if (ing.BarProduct == null) continue;
                await DeductProductFromStationAsync(db, stationId, ing.BarProduct,
                    ing.TotUnits > 0 ? ing.TotUnits * item.Quantity : 0m,
                    ing.TotUnits == 0 ? ing.ServingsCount * item.Quantity : 0,
                    orderRef, orderId, actorId, ct);
            }
        }
        else if (item.BarProductId.HasValue)
        {
            var prod = await db.BarProducts.FirstOrDefaultAsync(p => p.Id == item.BarProductId.Value, ct);
            if (prod != null && BarStockPolicy.IsSource(prod.Category))
                throw new InvalidOperationException("Stock material cannot be sold directly.");
            if (prod != null && await BarStockPolicy.LinkAsync(db, prod.BusinessUnitId, prod.Id, ct) is { } link)
            {
                var source = await db.BarProducts.SingleAsync(p => p.Id == link.SourceId && p.BusinessUnitId == prod.BusinessUnitId, ct);
                await KitchenPortionStock.DeductAsync(db, source, item, ct, checked(item.Quantity * link.UnitsPerSale));
                return;
            }
            if (prod != null && (prod.TrackingMode == BarProductTrackingMode.PortionOrService || IsKitchenFood(prod)))
            {
                await KitchenPortionStock.DeductAsync(db, prod, item, ct);
                return;
            }
            if (prod == null ||
                prod.TrackingMode == BarProductTrackingMode.PortionOrService) return;

            if (item.SaleMode == BarOrderItemSaleMode.SingleTot)
                await DeductProductFromStationAsync(db, stationId, prod, item.Quantity * 1.0m, 0, orderRef, orderId, actorId, ct);
            else if (item.SaleMode == BarOrderItemSaleMode.DoubleTot)
                await DeductProductFromStationAsync(db, stationId, prod, item.Quantity * 2.0m, 0, orderRef, orderId, actorId, ct);
            else
                await DeductProductFromStationAsync(db, stationId, prod, 0m, item.Quantity, orderRef, orderId, actorId, ct);
        }
    }

    public static async Task RestoreOrderItemAsync(
        IMagiqueDbContext db, Guid stationId, BarOrderItem item,
        string orderRef, Guid orderId, Guid actorId, CancellationToken ct)
    {
        if (item.DrinkRecipeId.HasValue)
        {
            var recipe = await db.DrinkRecipes.Include(r => r.Ingredients).ThenInclude(i => i.BarProduct)
                .FirstOrDefaultAsync(r => r.Id == item.DrinkRecipeId.Value, ct);
            if (recipe == null) return;
            foreach (var ing in recipe.Ingredients)
            {
                if (ing.BarProduct == null) continue;
                await RestoreProductToStationAsync(db, stationId, ing.BarProduct,
                    ing.TotUnits > 0 ? ing.TotUnits * item.Quantity : 0m,
                    ing.TotUnits == 0 ? ing.ServingsCount * item.Quantity : 0,
                    orderRef, orderId, actorId, ct);
            }
        }
        else if (item.BarProductId.HasValue)
        {
            var prod = await db.BarProducts.FirstOrDefaultAsync(p => p.Id == item.BarProductId.Value, ct);
            if (await db.KitchenPortionAllocations.AnyAsync(a => a.OrderItemId == item.Id, ct))
            {
                await KitchenPortionStock.RestoreAsync(db, item.Id, ct);
                return;
            }
            if (prod != null && (prod.TrackingMode == BarProductTrackingMode.PortionOrService || IsKitchenFood(prod)))
            {
                await KitchenPortionStock.RestoreAsync(db, item.Id, ct);
                return;
            }
            if (prod == null ||
                prod.TrackingMode == BarProductTrackingMode.PortionOrService) return;

            if (item.SaleMode == BarOrderItemSaleMode.SingleTot)
                await RestoreProductToStationAsync(db, stationId, prod, item.Quantity * 1.0m, 0, orderRef, orderId, actorId, ct);
            else if (item.SaleMode == BarOrderItemSaleMode.DoubleTot)
                await RestoreProductToStationAsync(db, stationId, prod, item.Quantity * 2.0m, 0, orderRef, orderId, actorId, ct);
            else
                await RestoreProductToStationAsync(db, stationId, prod, 0m, item.Quantity, orderRef, orderId, actorId, ct);
        }
    }

    public static async Task DeductProductFromStationAsync(
        IMagiqueDbContext db, Guid stationId, BarProduct prod, decimal totUnits, int wholeUnits,
        string orderRef, Guid orderId, Guid actorId, CancellationToken ct)
    {
        var bal = await db.StationStockBalances.FirstOrDefaultAsync(
            b => b.BarStationId == stationId && b.BarProductId == prod.Id, ct);

        if (bal == null)
        {
            bool hasOtherBalances = await db.StationStockBalances.AsNoTracking()
                .AnyAsync(b => b.BarProductId == prod.Id, ct);
            bal = new StationStockBalance
            {
                BusinessUnitId = prod.BusinessUnitId,
                BarStationId = stationId,
                BarProductId = prod.Id,
                SealedUnits = hasOtherBalances ? 0 : prod.FrontBarUnits,
                OpenFraction = !hasOtherBalances && prod.VolumeMl > 0 && prod.FrontBarOpenMl > 0
                    ? Math.Min(0.99m, Math.Round((decimal)prod.FrontBarOpenMl / prod.VolumeMl, 2))
                    : 0m,
                MinReorderPoint = prod.MinReorderPoint
            };
            await db.StationStockBalances.AddAsync(bal, ct);
        }

        int beforeSealed = bal.SealedUnits;
        if (wholeUnits > 0)
            bal.DeductWholeUnits(wholeUnits);
        if (totUnits > 0)
            bal.DeductTotFraction(totUnits, prod.TotsPerBottle);

        // Keep aggregate BarProduct.FrontBarUnits synchronized
        prod.FrontBarUnits = bal.SealedUnits;
        prod.FrontBarOpenMl = prod.VolumeMl > 0 ? (int)Math.Round(bal.OpenFraction * prod.VolumeMl) : 0;
        prod.UpdatedAt = DateTime.UtcNow;

        await db.BarStockMovements.AddAsync(new BarStockMovement
        {
            BusinessUnitId = prod.BusinessUnitId,
            BarProductId = prod.Id,
            MovementType = totUnits > 0 ? BarStockMovementType.RecipeDepletion : BarStockMovementType.DirectSale,
            DeltaFrontBarUnits = bal.SealedUnits - beforeSealed,
            BalanceMainStoreAfter = prod.MainStoreUnits,
            BalanceFrontBarAfter = bal.SealedUnits,
            BalanceOpenMlAfter = prod.FrontBarOpenMl,
            UnitCostTzs = prod.CostPriceTzs > 0 ? prod.CostPriceTzs : prod.PriceTzs,
            PerformedByUserId = actorId,
            ReferenceCode = orderRef,
            ReferenceEntityId = orderId,
            Notes = totUnits > 0 ? $"Dispensed {totUnits:0.##} tot(s) of {prod.Name}" : $"Dispensed {wholeUnits} unit(s) of {prod.Name}"
        }, ct);
    }

    public static async Task RestoreProductToStationAsync(
        IMagiqueDbContext db, Guid stationId, BarProduct prod, decimal totUnits, int wholeUnits,
        string orderRef, Guid orderId, Guid actorId, CancellationToken ct)
    {
        var bal = await db.StationStockBalances.FirstOrDefaultAsync(
            b => b.BarStationId == stationId && b.BarProductId == prod.Id, ct);
        if (bal == null) return;

        int beforeSealed = bal.SealedUnits;
        if (wholeUnits > 0)
            bal.SealedUnits += wholeUnits;
        if (totUnits > 0 && prod.TotsPerBottle > 0)
        {
            decimal total = bal.OpenFraction + (totUnits / prod.TotsPerBottle);
            int extraWhole = (int)Math.Floor(total);
            bal.SealedUnits += extraWhole;
            bal.OpenFraction = Math.Round(total - extraWhole, 2);
        }
        bal.UpdatedAt = DateTime.UtcNow;

        prod.FrontBarUnits = bal.SealedUnits;
        prod.FrontBarOpenMl = prod.VolumeMl > 0 ? (int)Math.Round(bal.OpenFraction * prod.VolumeMl) : 0;
        prod.UpdatedAt = DateTime.UtcNow;

        await db.BarStockMovements.AddAsync(new BarStockMovement
        {
            BusinessUnitId = prod.BusinessUnitId,
            BarProductId = prod.Id,
            MovementType = BarStockMovementType.VoidReversal,
            DeltaFrontBarUnits = bal.SealedUnits - beforeSealed,
            BalanceMainStoreAfter = prod.MainStoreUnits,
            BalanceFrontBarAfter = bal.SealedUnits,
            BalanceOpenMlAfter = prod.FrontBarOpenMl,
            UnitCostTzs = prod.CostPriceTzs > 0 ? prod.CostPriceTzs : prod.PriceTzs,
            PerformedByUserId = actorId,
            ReferenceCode = orderRef,
            ReferenceEntityId = orderId,
            Notes = $"Void reversal for {orderRef}"
        }, ct);
    }
}

// ─── 7. MANAGER OVERRIDE VOID ITEM ───────────────────────────────────────────

public record VoidBarOrderItemCommand(
    Guid BarOrderId,
    Guid BarOrderItemId,
    string Reason,
    string? ManagerPin,
    Guid ManagerUserId,
    bool PreserveOrderOpen = false,
    bool ReturnToStock = false
) : IRequest<BarOrderDto>;

public class VoidBarOrderItemCommandHandler : IRequestHandler<VoidBarOrderItemCommand, BarOrderDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly INotificationService? _notifications;

    public VoidBarOrderItemCommandHandler(IMagiqueDbContext db, IStepUpPinVerifier? pinVerifier = null, INotificationService? notifications = null)
    {
        _db = db;
        _pinVerifier = pinVerifier;
        _notifications = notifications;
    }

    public async Task<BarOrderDto> Handle(VoidBarOrderItemCommand request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Reason))
            throw new InvalidOperationException("A mandatory reason is required to void an order item.");

        var order = await _db.BarOrders
            .Include(o => o.Items)
            .Include(o => o.Tickets).ThenInclude(t => t.BarStation)
            .FirstOrDefaultAsync(o => o.Id == request.BarOrderId, ct)
            ?? throw new KeyNotFoundException("Bar order not found.");

        if (order.CashInTransitTzs > 0)
            throw new InvalidOperationException("Reconcile cash in transit before making adjustments.");
        if (await _db.BarSplitBills.AnyAsync(b => b.BarOrderId == order.Id, ct))
            throw new InvalidOperationException("Remove the split before adjusting this order.");
        var item = order.Items.FirstOrDefault(i => i.Id == request.BarOrderItemId)
            ?? throw new KeyNotFoundException("Order item not found.");
        if (item.IsVoided)
            throw new InvalidOperationException("Order item is already voided.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ManagerUserId,
                pin: request.ManagerPin,
                actionName: "BAR_ORDER_ITEM_VOIDED",
                category: "BAR_POS",
                resource: "BarOrder",
                resourceId: order.OrderNumber,
                notes: $"Voided {item.Quantity}x {item.ItemName} ({item.LineTotalTzs:N0} TZS). Reason: {request.Reason}",
                cancellationToken: ct);
        }

        item.IsVoided = true;
        item.VoidApprovedByUserId = request.ManagerUserId;
        item.VoidReason = request.Reason.Trim();
        item.AmendmentReason = request.Reason.Trim();
        item.AmendmentApprovedByUserId = request.ManagerUserId;
        item.AmendedAtUtc = DateTime.UtcNow;
        item.AmendmentDisposition = item.OfflineStockDeducted || item.StockDeducted || order.Tickets.FirstOrDefault(t =>
            t.Id == item.BarStationTicketId)?.Status == BarTicketStatus.Issued
            ? (request.ReturnToStock ? "ReversedToStock" : "ConsumedAfterIssue")
            : "RemovedBeforeIssue";

        if (request.ReturnToStock && (item.StockDeducted || item.OfflineStockDeducted) && !item.StockReversed && item.BarStationId.HasValue)
        {
            await BarStationStockHelper.RestoreOrderItemAsync(
                _db, item.BarStationId.Value, item, order.ReceiptNumber ?? order.OrderNumber, order.Id, request.ManagerUserId, ct);
            item.StockReversed = true;
            item.StockReversalReason = request.Reason.Trim();
        }
        order.ManagerOverrideUserId = request.ManagerUserId;
        order.TotalAmountTzs = order.Items.Where(i => !i.IsVoided).Sum(i => i.LineTotalTzs);
        order.PaymentStatus = request.PreserveOrderOpen
            ? BarPaymentStatus.Unpaid
            : order.PaidAmountTzs >= order.TotalAmountTzs
            ? BarPaymentStatus.Paid
            : order.PaidAmountTzs > 0 ? BarPaymentStatus.PartiallyPaid : BarPaymentStatus.Unpaid;

        var ticket = order.Tickets.FirstOrDefault(t => t.Id == item.BarStationTicketId);
        if (ticket != null)
        {
            if (order.Items.Where(i => i.BarStationTicketId == ticket.Id).All(i => i.IsVoided))
            {
                if (ticket.Status != BarTicketStatus.Issued)
                    ticket.Status = BarTicketStatus.Voided;
            }
        }

        if (order.Items.All(i => i.IsVoided) && !request.PreserveOrderOpen)
        {
            order.Status = BarOrderStatus.Voided;
            foreach (var t in order.Tickets) t.Status = BarTicketStatus.Voided;
        }

        await _db.SaveChangesAsync(ct);

        await BarNotificationEmitter.NotifyItemVoidedAsync(
            _notifications, order.BusinessUnitId, order.Id, item.ItemName, request.Reason, request.ManagerUserId, ct);

        var itemDtos = order.Items.Select(i => new BarOrderItemDto(
            i.Id, i.BarStationId,
            order.Tickets.FirstOrDefault(t => t.Id == i.BarStationTicketId)?.BarStation?.Name ?? "Counter",
            i.BarStationTicketId, i.SaleMode.ToString(), i.ItemName, i.Quantity,
            i.UnitPriceTzs, i.LineTotalTzs, i.IsVoided, i.ReplacedByItemId, i.AmendmentReason,
            i.AmendmentApprovedByUserId, i.AmendedAtUtc, i.AmendmentDisposition)).ToList();

        var ticketDtos = order.Tickets.Select(t => new BarStationTicketDto(
            t.Id, t.TicketNumber, order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "",
            order.WaiterName ?? "", order.PaymentMode.ToString(), order.PaymentStatus.ToString(),
            t.BarStationId, t.BarStation?.Name ?? "Counter", t.Status.ToString(),
            t.IssuedByName, t.CreatedAt, t.IssuedAt,
            itemDtos.Where(i => i.BarStationTicketId == t.Id).ToList())).ToList();

        return new BarOrderDto(
            order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "", order.WaiterName ?? "",
            order.PaymentMode.ToString(), order.PaymentStatus.ToString(), order.Status.ToString(),
            order.TotalAmountTzs, order.PaidAmountTzs, Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs),
            order.CreatedAt, itemDtos, ticketDtos);
    }
}

// ─── 8. BREAKAGE & WASTAGE GOVERNANCE ────────────────────────────────────────

public record ReportBarBreakageCommand(
    Guid BarStationId,
    Guid BarProductId,
    int Quantity,
    string Reason,
    string? PhotoUrl,
    Guid ActorUserId
) : IRequest<BarBreakageDto>;

public class ReportBarBreakageCommandHandler : IRequestHandler<ReportBarBreakageCommand, BarBreakageDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly INotificationService? _notifications;
    public ReportBarBreakageCommandHandler(IMagiqueDbContext db, INotificationService? notifications = null)
    {
        _db = db;
        _notifications = notifications;
    }

    public async Task<BarBreakageDto> Handle(ReportBarBreakageCommand request, CancellationToken ct)
    {
        if (request.Quantity <= 0) throw new InvalidOperationException("Breakage quantity must be greater than zero.");
        if (string.IsNullOrWhiteSpace(request.Reason)) throw new InvalidOperationException("Reason is required.");

        var station = await _db.BarStations.FirstOrDefaultAsync(s => s.Id == request.BarStationId, ct)
            ?? throw new KeyNotFoundException("Bar station not found.");
        var product = await _db.BarProducts.FirstOrDefaultAsync(p => p.Id == request.BarProductId, ct)
            ?? throw new KeyNotFoundException("Bar product not found.");
        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);

        int seq = await _db.BarBreakageRecords.CountAsync(b => b.CreatedAt.Date == DateTime.UtcNow.Date, ct) + 1;
        decimal unitCost = product.CostPriceTzs > 0 ? product.CostPriceTzs : product.PriceTzs;

        var record = new BarBreakageRecord
        {
            BusinessUnitId = product.BusinessUnitId,
            BreakageCode = $"BRK-{DateTime.UtcNow:yyyyMMdd}-{seq:D4}",
            BarStationId = station.Id,
            BarProductId = product.Id,
            Quantity = request.Quantity,
            CostImpactTzs = unitCost * request.Quantity,
            Reason = request.Reason.Trim(),
            PhotoUrl = request.PhotoUrl?.Trim(),
            Status = BarBreakageStatus.Pending,
            ReportedByUserId = request.ActorUserId,
            ReportedByName = actor?.FullName ?? "Bar Staff"
        };

        await _db.BarBreakageRecords.AddAsync(record, ct);
        await _db.SaveChangesAsync(ct);

        await BarNotificationEmitter.NotifyBreakageReportedAsync(
            _notifications, record.BusinessUnitId, record.Id, product.Name, record.Quantity, request.ActorUserId, ct);

        return new BarBreakageDto(
            record.Id, record.BreakageCode, station.Id, station.Name, product.Id, product.Name,
            record.Quantity, record.CostImpactTzs, record.Reason, record.PhotoUrl,
            record.Status.ToString(), record.ReportedByName, null, record.CreatedAt);
    }
}

public record ApproveBarBreakageCommand(Guid BreakageId, bool Approve, string? Pin, Guid ManagerUserId) : IRequest<BarBreakageDto>;

public class ApproveBarBreakageCommandHandler : IRequestHandler<ApproveBarBreakageCommand, BarBreakageDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public ApproveBarBreakageCommandHandler(IMagiqueDbContext db, IStepUpPinVerifier? pinVerifier = null)
    {
        _db = db;
        _pinVerifier = pinVerifier;
    }

    public async Task<BarBreakageDto> Handle(ApproveBarBreakageCommand request, CancellationToken ct)
    {
        var rec = await _db.BarBreakageRecords
            .Include(b => b.BarStation)
            .Include(b => b.BarProduct)
            .FirstOrDefaultAsync(b => b.Id == request.BreakageId, ct)
            ?? throw new KeyNotFoundException("Breakage record not found.");

        if (rec.Status != BarBreakageStatus.Pending)
            throw new InvalidOperationException($"Breakage {rec.BreakageCode} is already {rec.Status}.");

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ManagerUserId,
                pin: request.Pin,
                actionName: request.Approve ? "BAR_BREAKAGE_APPROVED" : "BAR_BREAKAGE_REJECTED",
                category: "BAR_INVENTORY",
                resource: "BarBreakageRecord",
                resourceId: rec.BreakageCode,
                notes: $"{(request.Approve ? "Approved" : "Rejected")} breakage of {rec.Quantity}x {rec.BarProduct?.Name}",
                cancellationToken: ct);
        }

        var mgr = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ManagerUserId, ct);
        rec.Status = request.Approve ? BarBreakageStatus.Approved : BarBreakageStatus.Rejected;
        rec.ApprovedByUserId = request.ManagerUserId;
        rec.ApprovedByName = mgr?.FullName ?? "Manager";
        rec.ApprovedAt = DateTime.UtcNow;

        if (request.Approve && rec.BarProduct != null)
        {
            var bal = await _db.StationStockBalances.FirstOrDefaultAsync(
                b => b.BarStationId == rec.BarStationId && b.BarProductId == rec.BarProductId, ct);
            if (bal == null || bal.SealedUnits < rec.Quantity)
            {
                throw new InvalidOperationException(
                    $"Insufficient sealed counter stock to approve breakage. Available: {bal?.SealedUnits ?? 0}, Required: {rec.Quantity}.");
            }

            bal.SealedUnits -= rec.Quantity;
            bal.UpdatedAt = DateTime.UtcNow;
            rec.BarProduct.FrontBarUnits = bal.SealedUnits;

            await _db.BarStockMovements.AddAsync(new BarStockMovement
            {
                BusinessUnitId = rec.BusinessUnitId,
                BarProductId = rec.BarProductId,
                MovementType = BarStockMovementType.WastageOrBreakage,
                DeltaFrontBarUnits = -rec.Quantity,
                BalanceMainStoreAfter = rec.BarProduct.MainStoreUnits,
                BalanceFrontBarAfter = rec.BarProduct.FrontBarUnits,
                BalanceOpenMlAfter = rec.BarProduct.FrontBarOpenMl,
                UnitCostTzs = rec.BarProduct.CostPriceTzs > 0 ? rec.BarProduct.CostPriceTzs : rec.BarProduct.PriceTzs,
                PerformedByUserId = request.ManagerUserId,
                ReferenceCode = rec.BreakageCode,
                ReferenceEntityId = rec.Id,
                Notes = $"Approved breakage: {rec.Reason}"
            }, ct);
        }

        await _db.SaveChangesAsync(ct);

        return new BarBreakageDto(
            rec.Id, rec.BreakageCode, rec.BarStationId ?? Guid.Empty, rec.LocationName ?? rec.BarStation?.Name ?? "MAIN STORE",
            rec.BarProductId, rec.BarProduct?.Name ?? "", rec.Quantity, rec.CostImpactTzs,
            rec.Reason, rec.PhotoUrl, rec.Status.ToString(), rec.ReportedByName, rec.ApprovedByName, rec.CreatedAt);
    }
}

// ─── 9. REAL BLIND SHIFT HANDOVER (VISUAL SLIDER OR GRAM SCALE) ──────────────

public record GetBlindShiftSheetQuery(Guid BarStationId) : IRequest<List<BlindShiftSheetItemDto>>;

public class GetBlindShiftSheetQueryHandler : IRequestHandler<GetBlindShiftSheetQuery, List<BlindShiftSheetItemDto>>
{
    private readonly IMagiqueDbContext _db;
    public GetBlindShiftSheetQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<List<BlindShiftSheetItemDto>> Handle(GetBlindShiftSheetQuery request, CancellationToken ct)
    {
        var products = await _db.BarProducts.AsNoTracking()
            .Where(p => p.IsActive && !p.IsDeleted &&
                        p.DefaultStationId == request.BarStationId &&
                        p.TrackingMode != BarProductTrackingMode.PortionOrService)
            .OrderBy(p => p.Category).ThenBy(p => p.Name)
            .ToListAsync(ct);

        // STRICTLY BLIND: Notice zero expected quantities are returned here!
        return products.Select(p => new BlindShiftSheetItemDto(
            p.Id, p.Code, p.Name, p.Category, p.TrackingMode.ToString(),
            p.TotsPerBottle, p.EmptyBottleWeightGrams, p.FullBottleWeightGrams, p.PourToleranceTots
        )).ToList();
    }
}

public record BlindShiftLineInput(
    Guid BarProductId,
    int CountedSealedUnits,
    int CountedEmptyBottles,
    string MeasureMethod, // None, VisualSlider, GramScale
    decimal? VisualOpenFraction, // 0.0 - 1.0
    int? OpenBottleGrams // e.g. 870g
);

public record CompleteBlindShiftHandoverCommand(
    Guid BarStationId,
    List<BlindShiftLineInput> Lines,
    string? IncomingStaffName,
    string? Pin,
    string? Notes,
    Guid ActorUserId
) : IRequest<BarShiftSummaryDto>;

public class CompleteBlindShiftHandoverCommandHandler : IRequestHandler<CompleteBlindShiftHandoverCommand, BarShiftSummaryDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly ISecurityAuditService _audit;
    private readonly IStepUpPinVerifier? _pinVerifier;
    private readonly IGeneralLedgerService? _glService;

    public CompleteBlindShiftHandoverCommandHandler(IMagiqueDbContext db, ISecurityAuditService audit, IStepUpPinVerifier? pinVerifier = null, IGeneralLedgerService? glService = null)
    {
        _db = db;
        _audit = audit;
        _pinVerifier = pinVerifier;
        _glService = glService;
    }

    public async Task<BarShiftSummaryDto> Handle(CompleteBlindShiftHandoverCommand request, CancellationToken ct)
    {
        var station = await _db.BarStations.FirstOrDefaultAsync(s => s.Id == request.BarStationId, ct)
            ?? throw new KeyNotFoundException("Bar station not found.");
        if (request.Lines == null || request.Lines.Count == 0)
            throw new InvalidOperationException("At least one counted line is required.");

        if (request.Lines == null || request.Lines.Any(l => l.CountedEmptyBottles < 0 || l.OpenBottleGrams < 0))
            throw new InvalidOperationException("Check the empty bottles and bottle weight.");
        if (request.Lines is { Count: > 0 })
        {
            var ids = request.Lines.Select(l => l.BarProductId).Distinct().ToList();
            if (ids.Count != request.Lines.Count || request.Lines.Any(l =>
                l.CountedSealedUnits < 0 || l.VisualOpenFraction is < 0 or > 1))
                throw new InvalidOperationException("Count each product once. Check quantities and bottle levels.");
            if (await _db.BarProducts.CountAsync(p => ids.Contains(p.Id) && p.BusinessUnitId == station.BusinessUnitId, ct) != ids.Count)
                throw new InvalidOperationException("A product does not belong to this venue. Refresh the count sheet.");
        }

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "BAR_BLIND_SHIFT_HANDOVER",
                category: "BAR_INVENTORY",
                resource: "BarStation",
                resourceId: station.Code,
                notes: $"Blind shift handover submitted for {station.Name} ({request.Lines.Count} SKUs)",
                cancellationToken: ct);
        }

        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);

        // Revenue protection: block normal shift closure if outgoing employee has unresolved cash custody
        var protectionCfg = await BarCounterRules.GetOrDefaultProtectionConfigAsync(_db, station.BusinessUnitId, ct);
        if (protectionCfg.BlockShiftCloseWithUnresolvedCash)
        {
            var unresolvedCash = await _db.BarCashCustodies.AsNoTracking()
                .Where(c => c.BusinessUnitId == station.BusinessUnitId && c.CollectorId == request.ActorUserId &&
                            c.Received < c.Amount && c.Status != BarCashCustodyStatus.Reversed)
                .SumAsync(c => c.Amount - c.Received, ct);
            if (unresolvedCash > 0m)
            {
                _db.BarRevenueInvestigations.Add(new BarRevenueInvestigation
                {
                    BusinessUnitId = station.BusinessUnitId,
                    CaseCode = $"RPC-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
                    RuleCode = "UNRESOLVED_CASH_AT_SHIFT_CLOSE",
                    Severity = BarAlertSeverity.Critical,
                    Status = BarInvestigationStatus.Open,
                    Title = "Shift closure blocked: unresolved cash",
                    Description = $"{actor?.FullName ?? "Staff"} attempted shift closure at {station.Name} with TZS {unresolvedCash:N0} unhanded/unresolved cash.",
                    AmountImpactTzs = unresolvedCash,
                    SubjectUserId = request.ActorUserId,
                    SubjectUserName = actor?.FullName ?? "Staff",
                    RelatedEntityType = "BarStation",
                    RelatedEntityId = station.Id,
                    CreatedAtUtc = DateTime.UtcNow
                });
                await _db.SaveChangesAsync(ct);
                throw new InvalidOperationException(
                    $"Kufunga zamu kumezuiwa: bado una TZS {unresolvedCash:N0} ambazo hazijakabidhiwa kwa keshia / Shift closure blocked: TZS {unresolvedCash:N0} unresolved cash must be handed over first.");
            }
        }

        var activeShift = await _db.BarShifts
            .Include(s => s.CountLines)
            .Where(s => s.BarStationId == station.Id && s.Status == BarShiftStatus.Active)
            .OrderByDescending(s => s.OpenedAt)
            .FirstOrDefaultAsync(ct);

        BarShift shift;
        if (activeShift != null)
        {
            shift = activeShift;
            shift.CountLines.Clear();
            shift.OutgoingUserId = request.ActorUserId;
            shift.OutgoingUserName = actor?.FullName ?? "Outgoing Bartender";
            shift.IncomingUserName = string.IsNullOrWhiteSpace(request.IncomingStaffName) ? "Incoming Shift Custodian" : request.IncomingStaffName.Trim();
            shift.Notes = request.Notes?.Trim() ?? shift.Notes;
            shift.ClosedAt = DateTime.UtcNow;
        }
        else
        {
            int seq = await _db.BarShifts.CountAsync(s => s.OpenedAt.Date == DateTime.UtcNow.Date, ct) + 1;
            shift = new BarShift
            {
                BusinessUnitId = station.BusinessUnitId,
                ShiftCode = $"SHF-{DateTime.UtcNow:yyyyMMdd}-{seq:D3}",
                BarStationId = station.Id,
                OutgoingUserId = request.ActorUserId,
                OutgoingUserName = actor?.FullName ?? "Outgoing Bartender",
                IncomingUserName = string.IsNullOrWhiteSpace(request.IncomingStaffName) ? "Incoming Shift Custodian" : request.IncomingStaffName.Trim(),
                Notes = request.Notes?.Trim(),
                OpenedAt = DateTime.UtcNow.AddHours(-8),
                ClosedAt = DateTime.UtcNow
            };
        }

        decimal totalShortageCost = 0m;
        decimal totalShortageRetail = 0m;
        bool hasOutOfToleranceShortage = false;

        foreach (var line in request.Lines)
        {
            var product = await _db.BarProducts.FirstOrDefaultAsync(p => p.Id == line.BarProductId, ct);
            if (product == null) continue;

            var bal = await _db.StationStockBalances.FirstOrDefaultAsync(
                b => b.BarStationId == station.Id && b.BarProductId == product.Id, ct);
            if (bal == null)
            {
                bal = new StationStockBalance
                {
                    BusinessUnitId = product.BusinessUnitId,
                    BarStationId = station.Id,
                    BarProductId = product.Id,
                    SealedUnits = product.FrontBarUnits,
                    OpenFraction = 0m,
                    MinReorderPoint = product.MinReorderPoint
                };
                await _db.StationStockBalances.AddAsync(bal, ct);
            }

            Enum.TryParse<OpenBottleMeasureMethod>(line.MeasureMethod, true, out var method);
            decimal countedOpenFraction = 0m;

            if (product.TrackingMode == BarProductTrackingMode.BottleAndTot)
            {
                if (method == OpenBottleMeasureMethod.GramScale &&
                    line.OpenBottleGrams.HasValue &&
                    product.EmptyBottleWeightGrams.HasValue &&
                    product.FullBottleWeightGrams.HasValue &&
                    product.FullBottleWeightGrams.Value > product.EmptyBottleWeightGrams.Value)
                {
                    decimal net = line.OpenBottleGrams.Value - product.EmptyBottleWeightGrams.Value;
                    decimal span = product.FullBottleWeightGrams.Value - product.EmptyBottleWeightGrams.Value;
                    countedOpenFraction = Math.Clamp(Math.Round(net / span, 2), 0m, 1m);
                }
                else if (method == OpenBottleMeasureMethod.VisualSlider && line.VisualOpenFraction.HasValue)
                {
                    countedOpenFraction = Math.Clamp(Math.Round(line.VisualOpenFraction.Value, 2), 0m, 1m);
                }
            }

            decimal expectedTotal = bal.SealedUnits + bal.OpenFraction;
            decimal countedTotal = Math.Max(0, line.CountedSealedUnits) + countedOpenFraction;
            decimal varianceUnits = Math.Round(countedTotal - expectedTotal, 3);

            // Apply Pour Tolerance ONLY for BottleAndTot open spirits!
            decimal toleranceBottles = product.TrackingMode == BarProductTrackingMode.BottleAndTot && product.TotsPerBottle > 0
                ? Math.Round(product.PourToleranceTots / product.TotsPerBottle, 3)
                : 0m;

            bool withinTolerance = Math.Abs(varianceUnits) <= toleranceBottles;
            decimal unitCost = product.CostPriceTzs > 0 ? product.CostPriceTzs : product.PriceTzs;
            decimal varianceCost = withinTolerance ? 0m : Math.Round(varianceUnits * unitCost, 0);
            decimal varianceRetail = withinTolerance ? 0m : Math.Round(varianceUnits * product.PriceTzs, 0);

            if (!withinTolerance && varianceUnits < 0)
            {
                hasOutOfToleranceShortage = true;
                totalShortageCost += Math.Abs(varianceCost);
                totalShortageRetail += Math.Abs(varianceRetail);
            }

            var countLine = new BarShiftCountLine
            {
                BarShiftId = shift.Id,
                BarProductId = product.Id,
                ProductName = product.Name,
                ExpectedSealedUnits = bal.SealedUnits,
                ExpectedOpenFraction = bal.OpenFraction,
                CountedSealedUnits = Math.Max(0, line.CountedSealedUnits),
                CountedEmptyBottles = Math.Max(0, line.CountedEmptyBottles),
                MeasureMethod = method,
                CountedOpenGrams = line.OpenBottleGrams,
                CountedOpenFraction = countedOpenFraction,
                VarianceUnits = varianceUnits,
                WithinTolerance = withinTolerance,
                VarianceCostTzs = varianceCost,
                VarianceRetailTzs = varianceRetail
            };
            shift.CountLines.Add(countLine);
            _db.BarShiftCountLines.Add(countLine);

            // Reconcile station stock to incoming custodian's verified physical count
            bal.SealedUnits = Math.Max(0, line.CountedSealedUnits);
            bal.OpenFraction = countedOpenFraction;
            bal.EmptyBottlesOnHand = Math.Max(0, line.CountedEmptyBottles);
            bal.UpdatedAt = DateTime.UtcNow;

            product.FrontBarUnits = bal.SealedUnits;
            product.FrontBarOpenMl = product.VolumeMl > 0 ? (int)Math.Round(countedOpenFraction * product.VolumeMl) : 0;
            product.UpdatedAt = DateTime.UtcNow;

            if (!withinTolerance && varianceUnits != 0)
            {
                await _db.BarStockMovements.AddAsync(new BarStockMovement
                {
                    BusinessUnitId = station.BusinessUnitId,
                    BarProductId = product.Id,
                    MovementType = BarStockMovementType.BlindAuditVariance,
                    DeltaFrontBarUnits = (int)Math.Round(varianceUnits),
                    BalanceMainStoreAfter = product.MainStoreUnits,
                    BalanceFrontBarAfter = bal.SealedUnits,
                    BalanceOpenMlAfter = product.FrontBarOpenMl,
                    UnitCostTzs = unitCost,
                    PerformedByUserId = request.ActorUserId,
                    ReferenceCode = shift.ShiftCode,
                    ReferenceEntityId = shift.Id,
                    Notes = $"Shift {shift.ShiftCode} variance: {varianceUnits:+0.##;-0.##;0} unit(s) ({varianceCost:N0} TZS cost)"
                }, ct);
            }
        }

        shift.Status = hasOutOfToleranceShortage ? BarShiftStatus.ClosedWithVariance : BarShiftStatus.ClosedClean;
        shift.TotalVarianceCostTzs = totalShortageCost;
        shift.TotalVarianceRetailTzs = totalShortageRetail;

        if (activeShift == null)
        {
            await _db.BarShifts.AddAsync(shift, ct);
        }
        if (_glService != null && totalShortageCost > 0)
        {
            await _glService.PostInventoryCogsAsync(station.BusinessUnitId, shift.ShiftCode, totalShortageCost, isPurchaseReceipt: false, request.ActorUserId, ct);
        }
        await _db.SaveChangesAsync(ct);

        await _audit.LogAsync(
            action: hasOutOfToleranceShortage ? "BAR_SHIFT_HANDOVER_VARIANCE" : "BAR_SHIFT_HANDOVER_CLEAN",
            category: hasOutOfToleranceShortage ? "SECURITY_VIOLATION" : "BAR_INVENTORY",
            resource: "BarShift",
            resourceId: shift.ShiftCode,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: station.BusinessUnitId,
            isSuccess: !hasOutOfToleranceShortage,
            failureReason: hasOutOfToleranceShortage ? $"Shortage cost: {totalShortageCost:N0} TZS (Retail: {totalShortageRetail:N0} TZS)" : null,
            cancellationToken: ct);

        return new BarShiftSummaryDto(
            shift.Id, shift.ShiftCode, station.Id, station.Name,
            shift.OutgoingUserName, shift.IncomingUserName, shift.Status.ToString(),
            shift.TotalVarianceCostTzs, shift.TotalVarianceRetailTzs, shift.OpenedAt, shift.ClosedAt,
            shift.CountLines.Select(l => new BarShiftCountLineDto(
                l.BarProductId, l.ProductName, l.ExpectedSealedUnits, l.ExpectedOpenFraction,
                l.CountedSealedUnits, l.CountedEmptyBottles, l.MeasureMethod.ToString(),
                l.CountedOpenGrams, l.CountedOpenFraction, l.VarianceUnits, l.WithinTolerance,
                l.VarianceCostTzs, l.VarianceRetailTzs
            )).ToList(),
            shift.OpeningCashFloatTzs,
            shift.OvernightVarianceUnits,
            shift.OvernightVarianceCostTzs);
    }
}

// ─── 9B. SHIFT OPENING ENTRY & OVERNIGHT LEAKAGE DETECTION ────────────────────

public record ShiftOpeningLineInput(
    Guid BarProductId,
    int CountedSealedUnits,
    decimal? VisualOpenFraction = null
);

public record OpenBarShiftCommand(
    Guid BarStationId,
    decimal OpeningCashFloatTzs,
    List<ShiftOpeningLineInput> Lines,
    string? Notes,
    string? Pin,
    Guid ActorUserId
) : IRequest<BarShiftSummaryDto>;

public class OpenBarShiftCommandHandler : IRequestHandler<OpenBarShiftCommand, BarShiftSummaryDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly ISecurityAuditService _audit;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public OpenBarShiftCommandHandler(IMagiqueDbContext db, ISecurityAuditService audit, IStepUpPinVerifier? pinVerifier = null)
    {
        _db = db;
        _audit = audit;
        _pinVerifier = pinVerifier;
    }

    public async Task<BarShiftSummaryDto> Handle(OpenBarShiftCommand request, CancellationToken ct)
    {
        var station = await _db.BarStations.FirstOrDefaultAsync(s => s.Id == request.BarStationId, ct)
            ?? throw new KeyNotFoundException("Bar station not found.");

        if (request.OpeningCashFloatTzs < 0)
            throw new InvalidOperationException("Opening cash cannot be negative.");
        if (await _db.BarShifts.AnyAsync(s => s.BarStationId == station.Id && s.Status == BarShiftStatus.Active, ct))
            throw new InvalidOperationException("This counter already has an open shift. Refresh and continue that shift.");
        if (request.Lines is { Count: > 0 })
        {
            var ids = request.Lines.Select(l => l.BarProductId).Distinct().ToList();
            if (ids.Count != request.Lines.Count || request.Lines.Any(l =>
                l.CountedSealedUnits < 0 || l.VisualOpenFraction is < 0 or > 1))
                throw new InvalidOperationException("Count each product once. Check quantities and bottle levels.");
            if (await _db.BarProducts.CountAsync(p => ids.Contains(p.Id) && p.BusinessUnitId == station.BusinessUnitId, ct) != ids.Count)
                throw new InvalidOperationException("A product does not belong to this venue. Refresh the count sheet.");
        }

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ActorUserId,
                pin: request.Pin,
                actionName: "BAR_SHIFT_OPEN",
                category: "BAR_INVENTORY",
                resource: "BarStation",
                resourceId: station.Code,
                notes: $"Shift opening count verified for {station.Name} (Float: {request.OpeningCashFloatTzs:N0} TZS)",
                cancellationToken: ct);
        }

        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        int seq = await _db.BarShifts.CountAsync(s => s.OpenedAt.Date == DateTime.UtcNow.Date, ct) + 1;

        var shift = new BarShift
        {
            BusinessUnitId = station.BusinessUnitId,
            ShiftCode = $"SHF-OPN-{DateTime.UtcNow:yyyyMMdd}-{seq:D3}",
            BarStationId = station.Id,
            OutgoingUserId = request.ActorUserId,
            OutgoingUserName = actor?.FullName ?? "Bartender",
            Status = BarShiftStatus.Active,
            OpeningCashFloatTzs = Math.Max(0m, request.OpeningCashFloatTzs),
            Notes = request.Notes?.Trim(),
            OpenedAt = DateTime.UtcNow
        };

        decimal totalOvernightShortageCost = 0m;
        decimal totalOvernightShortageRetail = 0m;
        decimal totalOvernightVarianceUnits = 0m;

        if (request.Lines != null && request.Lines.Count > 0)
        {
            foreach (var line in request.Lines)
            {
                var product = await _db.BarProducts.FirstOrDefaultAsync(p => p.Id == line.BarProductId, ct);
                if (product == null) continue;

                var bal = await _db.StationStockBalances.FirstOrDefaultAsync(
                    b => b.BarStationId == station.Id && b.BarProductId == product.Id, ct);

                if (bal == null)
                {
                    bal = new StationStockBalance
                    {
                        BusinessUnitId = product.BusinessUnitId,
                        BarStationId = station.Id,
                        BarProductId = product.Id,
                        SealedUnits = product.FrontBarUnits,
                        OpenFraction = 0m,
                        MinReorderPoint = product.MinReorderPoint
                    };
                    await _db.StationStockBalances.AddAsync(bal, ct);
                }

                decimal expectedTotal = bal.SealedUnits + bal.OpenFraction;
                decimal countedOpenFraction = Math.Clamp(Math.Round(line.VisualOpenFraction ?? 0m, 2), 0m, 1m);
                decimal countedTotal = Math.Max(0, line.CountedSealedUnits) + countedOpenFraction;
                decimal varianceUnits = Math.Round(countedTotal - expectedTotal, 3);

                decimal toleranceBottles = product.TrackingMode == BarProductTrackingMode.BottleAndTot && product.TotsPerBottle > 0
                    ? Math.Round(product.PourToleranceTots / product.TotsPerBottle, 3)
                    : 0m;

                bool withinTolerance = Math.Abs(varianceUnits) <= toleranceBottles;
                decimal unitCost = product.CostPriceTzs > 0 ? product.CostPriceTzs : product.PriceTzs;
                decimal varianceCost = withinTolerance ? 0m : Math.Round(varianceUnits * unitCost, 0);
                decimal varianceRetail = withinTolerance ? 0m : Math.Round(varianceUnits * product.PriceTzs, 0);

                if (!withinTolerance && varianceUnits < 0)
                {
                    totalOvernightShortageCost += Math.Abs(varianceCost);
                    totalOvernightShortageRetail += Math.Abs(varianceRetail);
                    totalOvernightVarianceUnits += varianceUnits;
                }

                shift.CountLines.Add(new BarShiftCountLine
                {
                    BarShiftId = shift.Id,
                    BarProductId = product.Id,
                    ProductName = product.Name,
                    ExpectedSealedUnits = bal.SealedUnits,
                    ExpectedOpenFraction = bal.OpenFraction,
                    CountedSealedUnits = Math.Max(0, line.CountedSealedUnits),
                    CountedEmptyBottles = bal.EmptyBottlesOnHand,
                    MeasureMethod = OpenBottleMeasureMethod.VisualSlider,
                    CountedOpenFraction = countedOpenFraction,
                    VarianceUnits = varianceUnits,
                    WithinTolerance = withinTolerance,
                    VarianceCostTzs = varianceCost,
                    VarianceRetailTzs = varianceRetail
                });

                // Reconcile station stock to incoming verified physical count
                bal.SealedUnits = Math.Max(0, line.CountedSealedUnits);
                bal.OpenFraction = countedOpenFraction;
                bal.UpdatedAt = DateTime.UtcNow;

                product.FrontBarUnits = bal.SealedUnits;
                product.FrontBarOpenMl = product.VolumeMl > 0 ? (int)Math.Round(countedOpenFraction * product.VolumeMl) : 0;
                product.UpdatedAt = DateTime.UtcNow;
            }
        }

        shift.OvernightVarianceUnits = totalOvernightVarianceUnits;
        shift.OvernightVarianceCostTzs = totalOvernightShortageCost;

        await _db.BarShifts.AddAsync(shift, ct);
        await _db.SaveChangesAsync(ct);

        await _audit.LogAsync(
            action: totalOvernightShortageCost > 0 ? "BAR_SHIFT_OPEN_OVERNIGHT_LEAKAGE" : "BAR_SHIFT_OPEN_CLEAN",
            category: totalOvernightShortageCost > 0 ? "SECURITY_VIOLATION" : "BAR_INVENTORY",
            resource: "BarShift",
            resourceId: shift.ShiftCode,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: station.BusinessUnitId,
            isSuccess: true,
            failureReason: null,
            metadataJson: System.Text.Json.JsonSerializer.Serialize(new
            {
                @float = request.OpeningCashFloatTzs,
                overnightShortageCost = totalOvernightShortageCost
            }),
            cancellationToken: ct);

        return new BarShiftSummaryDto(
            shift.Id, shift.ShiftCode, station.Id, station.Name,
            shift.OutgoingUserName, null, shift.Status.ToString(),
            shift.TotalVarianceCostTzs, shift.TotalVarianceRetailTzs, shift.OpenedAt, null,
            shift.CountLines.Select(l => new BarShiftCountLineDto(
                l.BarProductId, l.ProductName, l.ExpectedSealedUnits, l.ExpectedOpenFraction,
                l.CountedSealedUnits, l.CountedEmptyBottles, l.MeasureMethod.ToString(),
                l.CountedOpenGrams, l.CountedOpenFraction, l.VarianceUnits, l.WithinTolerance,
                l.VarianceCostTzs, l.VarianceRetailTzs
            )).ToList(),
            shift.OpeningCashFloatTzs,
            shift.OvernightVarianceUnits,
            shift.OvernightVarianceCostTzs);
    }
}

// ─── 9C. QUICK COUNTER SALE ("PAY & DISPENSE" FOR WALK-IN CUSTOMERS) ──────────

public record QuickCounterSaleCommand(
    Guid BarStationId,
    Guid? VenueTableId,
    string? TableOrTabLabel,
    List<CreateBarOrderItemInput> Items,
    string PaymentMethod,
    string? ReferenceCode,
    Guid ActorUserId,
    Guid? BarGuestProfileId = null
) : IRequest<BarOrderDto>;

public class QuickCounterSaleCommandHandler : IRequestHandler<QuickCounterSaleCommand, BarOrderDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly ISecurityAuditService _audit;

    public QuickCounterSaleCommandHandler(IMagiqueDbContext db, ISecurityAuditService audit)
    {
        _db = db;
        _audit = audit;
    }

    public async Task<BarOrderDto> Handle(QuickCounterSaleCommand request, CancellationToken ct)
    {
        var station = await _db.BarStations.FirstOrDefaultAsync(s => s.Id == request.BarStationId, ct)
            ?? throw new KeyNotFoundException("Bar station not found.");

        if (request.Items == null || request.Items.Count == 0)
            throw new InvalidOperationException("At least one item is required for quick counter sale.");

        var verifiedInput = await BarPaymentRules.ValidateAsync(_db, station.BusinessUnitId,
            request.PaymentMethod, request.ReferenceCode, ct);
        var actor = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);

        var order = new BarOrder
        {
            BusinessUnitId = station.BusinessUnitId,
            OrderNumber = $"ORD-QCK-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid():N}",
            VenueTableId = request.VenueTableId,
            TableOrTabLabel = string.IsNullOrWhiteSpace(request.TableOrTabLabel) ? $"{station.Name} Counter" : request.TableOrTabLabel.Trim(),
            WaiterUserId = request.ActorUserId,
            WaiterName = actor?.FullName ?? "Counter Bartender",
            BarGuestProfileId = request.BarGuestProfileId,
            PaymentMode = BarPaymentMode.PayFirst,
            PaymentStatus = BarPaymentStatus.Paid,
            PaymentMethod = verifiedInput.Method,
            Status = BarOrderStatus.Completed,
            CreatedAt = DateTime.UtcNow
        };

        decimal totalAmount = 0m;
        var orderItems = new List<BarOrderItem>();

        foreach (var input in request.Items)
        {
            if (input.Quantity <= 0)
                throw new InvalidOperationException("Item quantity must be greater than zero.");

            if (input.BarProductId.HasValue)
            {
                var product = await _db.BarProducts.FirstOrDefaultAsync(p => p.Id == input.BarProductId.Value && p.BusinessUnitId == station.BusinessUnitId && p.IsActive, ct)
                    ?? throw new KeyNotFoundException($"Bar product {input.BarProductId.Value} not found.");

                if ((input.SaleMode == "SingleTot" || input.SaleMode == "DoubleTot") && !product.AllowTotSale)
                    throw new InvalidOperationException($"Tot sales are not enabled for {product.Name}.");

                decimal unitPrice = product.PriceTzs;
                if (input.SaleMode == "SingleTot")
                {
                    unitPrice = product.TotSellingPriceTzs > 0 ? product.TotSellingPriceTzs : (product.PriceTzs / Math.Max(1, product.TotsPerBottle));
                }
                else if (input.SaleMode == "DoubleTot")
                {
                    unitPrice = (product.TotSellingPriceTzs > 0 ? product.TotSellingPriceTzs : (product.PriceTzs / Math.Max(1, product.TotsPerBottle))) * 2m;
                }

                decimal lineTotal = unitPrice * input.Quantity;
                totalAmount += lineTotal;

                orderItems.Add(new BarOrderItem
                {
                    BarOrderId = order.Id,
                    BarStationId = station.Id,
                    BarProductId = product.Id,
                    SaleMode = Enum.TryParse<BarOrderItemSaleMode>(input.SaleMode, true, out var sm) ? sm : BarOrderItemSaleMode.WholeUnit,
                    ItemName = product.Name,
                    Quantity = input.Quantity,
                    UnitPriceTzs = unitPrice,
                    LineTotalTzs = lineTotal
                });
            }
            else if (input.DrinkRecipeId.HasValue)
            {
                var recipe = await _db.DrinkRecipes.Include(r => r.Ingredients)
                    .FirstOrDefaultAsync(r => r.Id == input.DrinkRecipeId.Value && r.BusinessUnitId == station.BusinessUnitId, ct)
                    ?? throw new KeyNotFoundException($"Drink recipe {input.DrinkRecipeId.Value} not found.");

                decimal lineTotal = recipe.SellingPriceTzs * input.Quantity;
                totalAmount += lineTotal;

                orderItems.Add(new BarOrderItem
                {
                    BarOrderId = order.Id,
                    BarStationId = station.Id,
                    DrinkRecipeId = recipe.Id,
                    SaleMode = BarOrderItemSaleMode.CocktailRecipe,
                    ItemName = recipe.Name,
                    Quantity = input.Quantity,
                    UnitPriceTzs = recipe.SellingPriceTzs,
                    LineTotalTzs = lineTotal
                });
            }
        }

        if (orderItems.Count != request.Items.Count || orderItems.Any(item => item.UnitPriceTzs <= 0))
            throw new InvalidOperationException("Check each item and selling price before taking payment.");

        await BarStationStockHelper.ValidateOrderAvailabilityAsync(_db, station.BusinessUnitId, orderItems, ct);
        if (station.StationType is BarStationType.Kitchen or BarStationType.Chipsi)
        {
            foreach (var item in orderItems)
                await BarStationStockHelper.DeductOrderItemAsync(_db, station.Id, item, order.OrderNumber, order.Id, request.ActorUserId, ct);
        }
        else if (station.TracksStock)
        {
            foreach (var item in orderItems)
            {
                await BarStationStockHelper.DeductOrderItemAsync(_db, station.Id, item, order.OrderNumber, order.Id, request.ActorUserId, ct);
            }
        }

        order.TotalAmountTzs = totalAmount;
        order.PaidAmountTzs = totalAmount;
        order.Items = orderItems;

        var ticket = new BarStationTicket
        {
            BusinessUnitId = station.BusinessUnitId,
            TicketNumber = $"TKT-QCK-{station.Code[..Math.Min(6, station.Code.Length)]}-{Guid.NewGuid():N}",
            BarOrderId = order.Id,
            BarStationId = station.Id,
            Status = BarTicketStatus.Issued,
            IssuedByUserId = request.ActorUserId,
            IssuedByName = actor?.FullName ?? "Bartender-Cashier",
            IssuedAt = DateTime.UtcNow,
            PrintedCount = 1,
            CreatedAt = DateTime.UtcNow
        };

        var payment = new BarOrderPayment
        {
            BusinessUnitId = station.BusinessUnitId,
            BarOrderId = order.Id,
            Id = verifiedInput.Id,
            PaymentMethod = verifiedInput.Method,
            ReferenceCode = verifiedInput.Reference,
            AmountTzs = totalAmount,
            CashierUserId = request.ActorUserId,
            CashierName = actor?.FullName ?? "Bartender-Cashier",
            PaidAt = DateTime.UtcNow
        };

        await _db.BarOrders.AddAsync(order, ct);
        await _db.BarOrderPayments.AddAsync(payment, ct);
        await _db.BarStationTickets.AddAsync(ticket, ct);
        await BarGuestStatsHelper.RecordPaidOrderAsync(_db, order, ct);
        await _db.SaveChangesAsync(ct);

        await _audit.LogAsync(
            action: "BAR_QUICK_COUNTER_SALE",
            category: "FINANCIAL",
            resource: "BarOrder",
            resourceId: order.OrderNumber,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: station.BusinessUnitId,
            isSuccess: true,
            failureReason: null,
            metadataJson: System.Text.Json.JsonSerializer.Serialize(new
            {
                amount = totalAmount,
                method = payment.PaymentMethod
            }),
            cancellationToken: ct);

        return new BarOrderDto(
            order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel, order.WaiterName,
            order.PaymentMode.ToString(), order.PaymentStatus.ToString(), order.Status.ToString(),
            order.TotalAmountTzs, order.PaidAmountTzs, 0m, order.CreatedAt,
            order.Items.Select(i => new BarOrderItemDto(
                i.Id, i.BarStationId, station.Name, ticket.Id,
                i.SaleMode.ToString(), i.ItemName, i.Quantity, i.UnitPriceTzs, i.LineTotalTzs, i.IsVoided
            )).ToList(),
            new List<BarStationTicketDto>
            {
                new BarStationTicketDto(
                    ticket.Id, ticket.TicketNumber, order.Id, order.ReceiptNumber ?? order.OrderNumber,
                    order.TableOrTabLabel, order.WaiterName, order.PaymentMode.ToString(),
                    order.PaymentStatus.ToString(), station.Id, station.Name,
                    ticket.Status.ToString(), ticket.IssuedByName, ticket.CreatedAt, ticket.IssuedAt,
                    order.Items.Select(i => new BarOrderItemDto(
                        i.Id, i.BarStationId, station.Name, ticket.Id,
                        i.SaleMode.ToString(), i.ItemName, i.Quantity, i.UnitPriceTzs, i.LineTotalTzs, i.IsVoided
                    )).ToList()
                )
            });
    }
}

// ─── 10. Z-REPORT & INDEPENDENT STATION SETTLEMENT QUERY ─────────────────────

public record GetBarReportsQuery(Guid? BusinessUnitId = null, DateTime? FromUtc = null, DateTime? ToUtc = null) : IRequest<BarReportsDto>;

public class GetBarReportsQueryHandler : IRequestHandler<GetBarReportsQuery, BarReportsDto>
{
    private readonly IMagiqueDbContext _db;
    public GetBarReportsQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarReportsDto> Handle(GetBarReportsQuery request, CancellationToken ct)
    {
        var toUtc = request.ToUtc ?? DateTime.UtcNow;
        var fromUtc = request.FromUtc ?? DateTime.UtcNow.AddDays(-1);
        var buId = request.BusinessUnitId;

        var stations = await _db.BarStations.AsNoTracking()
            .Where(s => s.IsActive && (!buId.HasValue || s.BusinessUnitId == buId.Value))
            .OrderBy(s => s.StationType)
            .ToListAsync(ct);

        var products = await _db.BarProducts.AsNoTracking()
            .Where(p => !buId.HasValue || p.BusinessUnitId == buId.Value)
            .ToDictionaryAsync(p => p.Id, ct);

        var recipes = await _db.DrinkRecipes.AsNoTracking()
            .Include(r => r.Ingredients).ThenInclude(i => i.BarProduct)
            .Where(r => !buId.HasValue || r.BusinessUnitId == buId.Value)
            .ToDictionaryAsync(r => r.Id, ct);

        var orders = await _db.BarOrders.AsNoTracking()
            .Include(o => o.Items)
            .Include(o => o.Payments)
            .Where(o => (!buId.HasValue || o.BusinessUnitId == buId.Value) &&
                        o.Status != BarOrderStatus.Voided &&
                        o.CreatedAt >= fromUtc && o.CreatedAt <= toUtc)
            .ToListAsync(ct);

        // Reconcile cash by receipt time, including tabs opened before this period.
        var payments = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => (!buId.HasValue || p.BusinessUnitId == buId.Value) &&
                p.PaidAt >= fromUtc && p.PaidAt <= toUtc && p.BarOrder!.Status != BarOrderStatus.Voided)
            .ToListAsync(ct);
        var paymentBreakdown = payments
            .GroupBy(p => p.PaymentMethod)
            .Select(g => new BarPaymentBreakdownDto(g.Key, g.Count(), g.Sum(x => x.AmountTzs)))
            .OrderByDescending(x => x.TotalAmountTzs)
            .ToList();

        decimal totalSales = orders.Sum(o => o.TotalAmountTzs);
        decimal totalCollected = payments.Sum(p => p.AmountTzs);
        decimal openTabsBalance = orders.Where(o => o.PaymentStatus != BarPaymentStatus.Paid)
            .Sum(o => Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs));

        var allValidItems = orders.SelectMany(o => o.Items).Where(i => !i.IsVoided).ToList();

        var settlements = stations.Select(s =>
        {
            var stItems = allValidItems.Where(i => i.BarStationId == s.Id).ToList();
            decimal rev = stItems.Sum(i => i.LineTotalTzs);
            decimal cogs = stItems.Sum(i =>
            {
                if (i.BarProductId.HasValue && products.TryGetValue(i.BarProductId.Value, out var prod))
                {
                    if (i.SaleMode == BarOrderItemSaleMode.SingleTot && prod.TotsPerBottle > 0)
                        return Math.Round((prod.CostPriceTzs / prod.TotsPerBottle) * i.Quantity, 0);
                    if (i.SaleMode == BarOrderItemSaleMode.DoubleTot && prod.TotsPerBottle > 0)
                        return Math.Round((prod.CostPriceTzs / prod.TotsPerBottle) * i.Quantity * 2, 0);
                    return prod.CostPriceTzs * i.Quantity;
                }
                if (i.DrinkRecipeId.HasValue && recipes.TryGetValue(i.DrinkRecipeId.Value, out var rec))
                {
                    decimal unitRecipeCost = rec.Ingredients.Sum(ing =>
                    {
                        var p = ing.BarProduct;
                        if (p == null) return 0m;
                        if (ing.TotUnits > 0 && p.TotsPerBottle > 0)
                            return (p.CostPriceTzs / p.TotsPerBottle) * ing.TotUnits;
                        return p.CostPriceTzs * ing.ServingsCount;
                    });
                    if (unitRecipeCost > 0)
                        return Math.Round(unitRecipeCost * i.Quantity, 0);
                }
                return Math.Round(i.LineTotalTzs * 0.45m, 0);
            });
            return new BarStationSettlementDto(
                s.Id, s.Code, s.Name, s.StationType.ToString(),
                s.IsIndependentSettlement, s.OperatorOrVendorName,
                stItems.Select(i => i.BarOrderId).Distinct().Count(),
                stItems.Sum(i => i.Quantity), rev, cogs, rev - cogs);
        }).ToList();

        decimal breakageCost = await _db.BarBreakageRecords.AsNoTracking()
            .Where(b => (!buId.HasValue || b.BusinessUnitId == buId.Value) &&
                        b.Status == BarBreakageStatus.Approved &&
                        b.CreatedAt >= fromUtc && b.CreatedAt <= toUtc)
            .SumAsync(b => (decimal?)b.CostImpactTzs, ct) ?? 0m;

        var shifts = await _db.BarShifts.AsNoTracking()
            .Include(s => s.BarStation)
            .Include(s => s.CountLines)
            .Where(s => (!buId.HasValue || s.BusinessUnitId == buId.Value) &&
                        s.OpenedAt >= fromUtc.AddDays(-7) && s.OpenedAt <= toUtc)
            .OrderByDescending(s => s.OpenedAt)
            .Take(20)
            .ToListAsync(ct);

        decimal shrinkageCost = shifts.Where(s => s.ClosedAt.HasValue && s.ClosedAt.Value >= fromUtc && s.ClosedAt.Value <= toUtc).Sum(s => s.TotalVarianceCostTzs);

        var shiftDtos = shifts.Select(s => new BarShiftSummaryDto(
            s.Id, s.ShiftCode, s.BarStationId, s.BarStation?.Name ?? "",
            s.OutgoingUserName, s.IncomingUserName, s.Status.ToString(),
            s.TotalVarianceCostTzs, s.TotalVarianceRetailTzs, s.OpenedAt, s.ClosedAt,
            s.CountLines.Select(l => new BarShiftCountLineDto(
                l.BarProductId, l.ProductName, l.ExpectedSealedUnits, l.ExpectedOpenFraction,
                l.CountedSealedUnits, l.CountedEmptyBottles, l.MeasureMethod.ToString(),
                l.CountedOpenGrams, l.CountedOpenFraction, l.VarianceUnits, l.WithinTolerance,
                l.VarianceCostTzs, l.VarianceRetailTzs
            )).ToList()
        )).ToList();

        var hourlyMap = orders
            .GroupBy(o => o.CreatedAt.Hour)
            .ToDictionary(g => g.Key, g => (Count: g.Count(), Rev: g.Sum(x => x.TotalAmountTzs)));
        var hourlyBreakdown = Enumerable.Range(0, 24)
            .Select(h => hourlyMap.TryGetValue(h, out var v)
                ? new BarHourlyBreakdownDto(h, v.Count, v.Rev)
                : new BarHourlyBreakdownDto(h, 0, 0m))
            .ToList();

        var issuedTickets = await _db.BarStationTickets.AsNoTracking()
            .Where(t => (!buId.HasValue || t.BusinessUnitId == buId.Value) &&
                        t.Status == BarTicketStatus.Issued &&
                        t.IssuedAt.HasValue &&
                        t.CreatedAt >= fromUtc && t.CreatedAt <= toUtc)
            .ToListAsync(ct);

        var stationSlaStats = stations.Select(s =>
        {
            var stTickets = issuedTickets.Where(t => t.BarStationId == s.Id).ToList();
            double avgMins = stTickets.Count == 0
                ? 0
                : Math.Round(stTickets.Average(t => Math.Max(0, (t.IssuedAt!.Value - t.CreatedAt).TotalMinutes)), 1);
            return new BarStationSlaDto(s.Id, s.Name, stTickets.Count, avgMins);
        }).ToList();

        // Collections follow the cashier. Open balances follow the responsible waiter.
        var staff = payments.Select(p => new BarStaffSummaryDto(p.CashierUserId, p.CashierName,
                p.PaymentMethod == "Cash" ? p.AmountTzs : 0m,
                p.PaymentMethod == "Cash" ? 0m : p.AmountTzs, 0m))
            .Concat(orders.Where(o => o.PaymentStatus != BarPaymentStatus.Paid)
                .Select(o => new BarStaffSummaryDto(o.WaiterUserId, o.WaiterName ?? "Unassigned", 0m, 0m,
                    Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs))))
            .GroupBy(row => row.UserId)
            .Select(g => new BarStaffSummaryDto(g.Key, g.First().Name, g.Sum(x => x.CashTzs),
                g.Sum(x => x.OtherTzs), g.Sum(x => x.OutstandingTzs)))
            .OrderByDescending(x => x.OutstandingTzs).ThenBy(x => x.Name).ToList();

        var venueIds = orders.Select(o => o.BusinessUnitId).Distinct().ToList();
        var venues = await _db.BusinessUnits.AsNoTracking().Where(b => venueIds.Contains(b.Id))
            .ToDictionaryAsync(b => b.Id, b => b.Name, ct);
        var receipts = orders.OrderByDescending(o => o.CreatedAt)
            .Select(o => new BarReceiptRow(o.ReceiptNumber ?? o.OrderNumber,
                venues.GetValueOrDefault(o.BusinessUnitId, o.BusinessUnitId.ToString()), o.TableOrTabLabel ?? "",
                o.TotalAmountTzs - o.DiscountTzs, o.PaymentStatus.ToString(),
                o.PaidAmountTzs, o.DiscountTzs, o.Items.Where(i => !i.IsVoided)
                    .Select(i => new GuestBillItemDto(i.ItemName, i.Quantity, i.UnitPriceTzs, i.LineTotalTzs)).ToList())).ToList();

        return new BarReportsDto(
            fromUtc, toUtc, totalSales, totalCollected, openTabsBalance,
            breakageCost, shrinkageCost, paymentBreakdown, settlements, shiftDtos,
            hourlyBreakdown, stationSlaStats, staff, receipts);
    }
}

internal static class BarGuestStatsHelper
{
    public static async Task RecordPaidOrderAsync(IMagiqueDbContext db, BarOrder order, CancellationToken ct)
    {
        if (!order.BarGuestProfileId.HasValue) return;
        var guest = await db.BarGuestProfiles.FirstOrDefaultAsync(g => g.Id == order.BarGuestProfileId.Value, ct);
        if (guest == null) return;

        guest.TotalVisits += 1;
        var cfg = await db.BarVenueGuestConfigs.AsNoTracking()
            .FirstOrDefaultAsync(c => c.BusinessUnitId == guest.BusinessUnitId, ct);
        int targetStamps = cfg?.LoyaltyTargetStamps > 0 ? cfg.LoyaltyTargetStamps : 10;
        guest.StampCount = (guest.StampCount + 1) % targetStamps;
        guest.TotalSpentTzs += Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs);
        guest.LastVisitAtUtc = DateTime.UtcNow;
        guest.UpdatedAt = DateTime.UtcNow;

        var topProdId = order.Items.Where(i => !i.IsVoided && i.BarProductId.HasValue)
            .OrderByDescending(i => i.Quantity)
            .Select(i => i.BarProductId)
            .FirstOrDefault();
        if (topProdId.HasValue)
        {
            var cat = await db.BarProducts.AsNoTracking()
                .Where(p => p.Id == topProdId.Value)
                .Select(p => p.Category)
                .FirstOrDefaultAsync(ct);
            if (!string.IsNullOrWhiteSpace(cat))
            {
                guest.FavoriteCategory = cat;
            }
        }
    }
}
