using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using MediatR;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Bar;

// ─── REVENUE PROTECTION CENTRE (SECTION 9) ───────────────────────────────────

public record BarRevenueProtectionConfigDto(
    Guid BusinessUnitId,
    int CashReminderMinutes,
    int SupervisorAlertMinutes,
    int ManagerAlertMinutes,
    decimal MaxCashHoldTzs,
    bool BlockShiftCloseWithUnresolvedCash,
    int OpenTabMaxMinutes,
    int EmergencyShiftAlertThresholdPerWeek
);

public record BarCashHoldAlertDto(
    Guid CollectorId,
    string CollectorName,
    decimal HeldAmountTzs,
    int OldestHeldMinutes,
    string AlertLevel, // "Reminder", "Supervisor", "Manager", "Blocked"
    bool BlockedFromFurtherCollection,
    int UnhandedBillsCount
);

public record BarRevenueInvestigationDto(
    Guid Id,
    Guid BusinessUnitId,
    string CaseCode,
    string RuleCode,
    string Severity,
    string Status,
    string Title,
    string Description,
    decimal AmountImpactTzs,
    Guid? SubjectUserId,
    string? SubjectUserName,
    string? RelatedEntityType,
    Guid? RelatedEntityId,
    DateTime CreatedAtUtc,
    DateTime? ResolvedAtUtc,
    string? ResolutionNotes
);

public record BarRevenueProtectionDashboardDto(
    Guid BusinessUnitId,
    BarRevenueProtectionConfigDto Config,
    List<BarCashHoldAlertDto> LiveCashHoldAlerts,
    List<BarRevenueInvestigationDto> Investigations,
    int OpenCriticalCount,
    int OpenWarningCount,
    int EmergencyAssignmentsLast7Days,
    int PostDispenseVoidsLast7Days,
    int DuplicateReferencesDetected
);

public record GetRevenueProtectionDashboardQuery(Guid BusinessUnitId) : IRequest<BarRevenueProtectionDashboardDto>;

public class GetRevenueProtectionDashboardQueryHandler
    : IRequestHandler<GetRevenueProtectionDashboardQuery, BarRevenueProtectionDashboardDto>
{
    private readonly IMagiqueDbContext _db;
    public GetRevenueProtectionDashboardQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarRevenueProtectionDashboardDto> Handle(GetRevenueProtectionDashboardQuery request, CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var cfg = await BarCounterRules.GetOrDefaultProtectionConfigAsync(_db, request.BusinessUnitId, ct);
        var cfgDto = new BarRevenueProtectionConfigDto(
            cfg.BusinessUnitId, cfg.CashReminderMinutes, cfg.SupervisorAlertMinutes,
            cfg.ManagerAlertMinutes, cfg.MaxCashHoldTzs, cfg.BlockShiftCloseWithUnresolvedCash,
            cfg.OpenTabMaxMinutes, cfg.EmergencyShiftAlertThresholdPerWeek);

        var activeCustody = await _db.BarCashCustodies.AsNoTracking()
            .Where(c => c.BusinessUnitId == request.BusinessUnitId &&
                        c.Received < c.Amount &&
                        c.Status != BarCashCustodyStatus.Reversed)
            .ToListAsync(ct);

        var collectorIds = activeCustody.Select(c => c.CollectorId).Distinct().ToList();
        var userMap = await _db.Users.AsNoTracking()
            .Where(u => collectorIds.Contains(u.Id))
            .ToDictionaryAsync(u => u.Id, u => u.FullName, ct);

        var liveAlerts = new List<BarCashHoldAlertDto>();
        foreach (var group in activeCustody.GroupBy(c => c.CollectorId))
        {
            var held = group.Sum(x => x.Amount - x.Received);
            var oldest = group.Min(x => x.CollectedAt);
            var minutes = Math.Max(0, (int)(now - oldest).TotalMinutes);
            var blocked = held >= cfg.MaxCashHoldTzs;
            var level = blocked ? "Blocked"
                : minutes >= cfg.ManagerAlertMinutes ? "Manager"
                : minutes >= cfg.SupervisorAlertMinutes ? "Supervisor"
                : minutes >= cfg.CashReminderMinutes ? "Reminder"
                : "Normal";

            if (level != "Normal")
            {
                liveAlerts.Add(new BarCashHoldAlertDto(
                    group.Key,
                    userMap.GetValueOrDefault(group.Key, "Staff"),
                    held,
                    minutes,
                    level,
                    blocked,
                    group.Count()));
            }
        }

        var investigations = await _db.BarRevenueInvestigations.AsNoTracking()
            .Where(i => i.BusinessUnitId == request.BusinessUnitId)
            .OrderByDescending(i => i.CreatedAtUtc)
            .Take(100)
            .Select(i => new BarRevenueInvestigationDto(
                i.Id, i.BusinessUnitId, i.CaseCode, i.RuleCode,
                i.Severity.ToString(), i.Status.ToString(),
                i.Title, i.Description, i.AmountImpactTzs,
                i.SubjectUserId, i.SubjectUserName,
                i.RelatedEntityType, i.RelatedEntityId,
                i.CreatedAtUtc, i.ResolvedAtUtc, i.ResolutionNotes))
            .ToListAsync(ct);

        var weekAgo = now.AddDays(-7);
        var emergencyCount = await _db.BarDuties.AsNoTracking()
            .CountAsync(d => d.BusinessUnitId == request.BusinessUnitId && d.IsEmergency && d.FromUtc >= weekAgo, ct);

        var voidCount = await _db.BarOrderItems.AsNoTracking()
            .Join(_db.BarOrders.AsNoTracking(), i => i.BarOrderId, o => o.Id, (i, o) => new { i, o })
            .CountAsync(x => x.o.BusinessUnitId == request.BusinessUnitId && x.i.IsVoided && x.o.UpdatedAt >= weekAgo, ct);

        var dupRefs = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => p.BusinessUnitId == request.BusinessUnitId && !p.IsReversed && p.ReferenceCode != null && p.ReferenceCode != "")
            .GroupBy(p => p.ReferenceCode!)
            .CountAsync(g => g.Count() > 1, ct);

        return new BarRevenueProtectionDashboardDto(
            request.BusinessUnitId,
            cfgDto,
            liveAlerts.OrderByDescending(a => a.BlockedFromFurtherCollection).ThenByDescending(a => a.HeldAmountTzs).ToList(),
            investigations,
            investigations.Count(i => i.Status == "Open" && i.Severity == "Critical"),
            investigations.Count(i => i.Status == "Open" && i.Severity == "Warning"),
            emergencyCount,
            voidCount,
            dupRefs);
    }
}

public record RunRevenueProtectionScanCommand(Guid BusinessUnitId) : IRequest<int>;

public class RunRevenueProtectionScanCommandHandler : IRequestHandler<RunRevenueProtectionScanCommand, int>
{
    private readonly IMagiqueDbContext _db;
    public RunRevenueProtectionScanCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<int> Handle(RunRevenueProtectionScanCommand request, CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var cfg = await BarCounterRules.GetOrDefaultProtectionConfigAsync(_db, request.BusinessUnitId, ct);
        int created = 0;

        var existingOpenKeys = await _db.BarRevenueInvestigations.AsNoTracking()
            .Where(i => i.BusinessUnitId == request.BusinessUnitId && i.Status == BarInvestigationStatus.Open)
            .Select(i => new { i.RuleCode, i.RelatedEntityId })
            .ToListAsync(ct);
        var keySet = existingOpenKeys.Select(k => (k.RuleCode, k.RelatedEntityId)).ToHashSet();

        void TryAdd(string ruleCode, BarAlertSeverity severity, string title, string desc,
            decimal impact, Guid? subjectId, string? subjectName, string relType, Guid? relId)
        {
            if (keySet.Contains((ruleCode, relId))) return;
            keySet.Add((ruleCode, relId));
            _db.BarRevenueInvestigations.Add(new BarRevenueInvestigation
            {
                BusinessUnitId = request.BusinessUnitId,
                CaseCode = $"RPC-{now:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
                RuleCode = ruleCode,
                Severity = severity,
                Status = BarInvestigationStatus.Open,
                Title = title,
                Description = desc,
                AmountImpactTzs = impact,
                SubjectUserId = subjectId,
                SubjectUserName = subjectName,
                RelatedEntityType = relType,
                RelatedEntityId = relId,
                CreatedAtUtc = now
            });
            created++;
        }

        // 1. Cash held beyond manager alert threshold or over max cash hold
        var unhanded = await _db.BarCashCustodies.AsNoTracking()
            .Where(c => c.BusinessUnitId == request.BusinessUnitId && c.Received < c.Amount && c.Status != BarCashCustodyStatus.Reversed)
            .ToListAsync(ct);
        var staffIds = unhanded.Select(c => c.CollectorId).Distinct().ToList();
        var staffNames = await _db.Users.AsNoTracking()
            .Where(u => staffIds.Contains(u.Id))
            .ToDictionaryAsync(u => u.Id, u => u.FullName, ct);

        foreach (var grp in unhanded.GroupBy(c => c.CollectorId))
        {
            var held = grp.Sum(x => x.Amount - x.Received);
            var mins = (int)(now - grp.Min(x => x.CollectedAt)).TotalMinutes;
            var name = staffNames.GetValueOrDefault(grp.Key, "Staff");

            if (held >= cfg.MaxCashHoldTzs)
            {
                TryAdd("CASH_LIMIT_EXCEEDED", BarAlertSeverity.Critical,
                    "Cash holding limit exceeded",
                    $"{name} is holding TZS {held:N0} (limit TZS {cfg.MaxCashHoldTzs:N0}). Further cash collection is blocked until handover.",
                    held, grp.Key, name, "EmployeeUser", grp.Key);
            }
            else if (mins >= cfg.ManagerAlertMinutes)
            {
                TryAdd("CASH_HOLD_TIMEOUT", BarAlertSeverity.Warning,
                    "Cash held beyond threshold",
                    $"{name} has held TZS {held:N0} for {mins} minutes without cashier confirmation.",
                    held, grp.Key, name, "EmployeeUser", grp.Key);
            }
        }

        // 2. Duplicate payment references
        var duplicateRefs = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => p.BusinessUnitId == request.BusinessUnitId && !p.IsReversed && p.ReferenceCode != null && p.ReferenceCode != "")
            .GroupBy(p => p.ReferenceCode!)
            .Where(g => g.Count() > 1)
            .Select(g => new { Ref = g.Key, Count = g.Count(), Total = g.Sum(x => x.AmountTzs), FirstId = g.Min(x => x.Id) })
            .ToListAsync(ct);
        foreach (var dup in duplicateRefs)
        {
            TryAdd("DUPLICATE_PAYMENT_REF", BarAlertSeverity.Critical,
                $"Duplicate payment reference: {dup.Ref}",
                $"Reference '{dup.Ref}' was recorded {dup.Count} times totaling TZS {dup.Total:N0}.",
                dup.Total, null, null, "BarOrderPayment", dup.FirstId);
        }

        // 3. Excessive emergency shift assignments in last 7 days
        var weekAgo = now.AddDays(-7);
        var emergencyCount = await _db.BarDuties.AsNoTracking()
            .CountAsync(d => d.BusinessUnitId == request.BusinessUnitId && d.IsEmergency && d.FromUtc >= weekAgo, ct);
        if (emergencyCount >= cfg.EmergencyShiftAlertThresholdPerWeek)
        {
            TryAdd("EXCESSIVE_EMERGENCY_SHIFTS", BarAlertSeverity.Warning,
                "High emergency shift volume",
                $"{emergencyCount} emergency shift assignments recorded in the past 7 days (threshold: {cfg.EmergencyShiftAlertThresholdPerWeek}).",
                0m, null, null, "BusinessUnit", request.BusinessUnitId);
        }

        // 4. Open-tab time limit exceeded
        var expiredTabs = await _db.BarOrders.AsNoTracking()
            .Where(o => o.BusinessUnitId == request.BusinessUnitId && o.Status == BarOrderStatus.Open &&
                        o.PaymentMode == BarPaymentMode.OpenTab &&
                        ((o.OpenTabExpiresAtUtc != null && o.OpenTabExpiresAtUtc < now) ||
                         o.CreatedAt < now.AddMinutes(-cfg.OpenTabMaxMinutes)))
            .ToListAsync(ct);
        foreach (var tab in expiredTabs)
        {
            var bal = Math.Max(0m, tab.TotalAmountTzs - tab.DiscountTzs - tab.PaidAmountTzs);
            if (bal <= 0) continue;
            TryAdd("OPEN_TAB_TIME_LIMIT", BarAlertSeverity.Warning,
                $"Open tab exceeded time limit: {tab.ReceiptNumber ?? tab.OrderNumber}",
                $"Tab {tab.TableOrTabLabel ?? tab.ReceiptNumber ?? tab.OrderNumber} has been open since {tab.CreatedAt:HH:mm} UTC with TZS {bal:N0} unpaid.",
                bal, tab.WaiterUserId, tab.WaiterName, "BarOrder", tab.Id);
        }

        if (created > 0) await _db.SaveChangesAsync(ct);
        return created;
    }
}

// ─── PRODUCT SALES TRENDS & ANALYTICS (SECTION 5) ────────────────────────────

public record BarProductTrendDto(
    Guid ProductId,
    string Code,
    string Name,
    string Category,
    Guid? StationId,
    string StationName,
    int UnitsLast7Days,
    int UnitsPrevious7Days,
    int UnitsLast30Days,
    double TrendPercent,
    string MovementClass, // "FastMoving", "Steady", "SlowMoving", "TrendingUp", "Declining"
    int CurrentStockUnits,
    int RecommendedRestockUnits,
    double? EstimatedStockOutHours
);

public record GetBarProductTrendsQuery(Guid BusinessUnitId) : IRequest<List<BarProductTrendDto>>;

public class GetBarProductTrendsQueryHandler : IRequestHandler<GetBarProductTrendsQuery, List<BarProductTrendDto>>
{
    private readonly IMagiqueDbContext _db;
    public GetBarProductTrendsQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<List<BarProductTrendDto>> Handle(GetBarProductTrendsQuery request, CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var d7 = now.AddDays(-7);
        var d14 = now.AddDays(-14);
        var d30 = now.AddDays(-30);

        var products = await _db.BarProducts.AsNoTracking()
            .Where(p => p.BusinessUnitId == request.BusinessUnitId && p.IsActive && !p.IsDeleted)
            .ToListAsync(ct);
        var stations = await _db.BarStations.AsNoTracking()
            .Where(s => s.BusinessUnitId == request.BusinessUnitId)
            .ToDictionaryAsync(s => s.Id, s => s.Name, ct);
        var balances = await _db.StationStockBalances.AsNoTracking()
            .Where(b => b.BusinessUnitId == request.BusinessUnitId)
            .GroupBy(b => b.BarProductId)
            .Select(g => new { ProductId = g.Key, Units = g.Sum(x => x.SealedUnits) })
            .ToDictionaryAsync(x => x.ProductId, x => x.Units, ct);

        var sales = await (from item in _db.BarOrderItems.AsNoTracking()
                           join ticket in _db.BarStationTickets.AsNoTracking() on item.BarStationTicketId equals ticket.Id
                           where ticket.BusinessUnitId == request.BusinessUnitId &&
                                 ticket.Status == BarTicketStatus.Issued &&
                                 ticket.IssuedAt >= d30 &&
                                 !item.IsVoided && item.BarProductId != null
                           group new { item.Quantity, ticket.IssuedAt } by item.BarProductId!.Value into g
                           select new
                           {
                               ProductId = g.Key,
                               Last7 = g.Sum(x => x.IssuedAt >= d7 ? x.Quantity : 0),
                               Prev7 = g.Sum(x => x.IssuedAt >= d14 && x.IssuedAt < d7 ? x.Quantity : 0),
                               Last30 = g.Sum(x => x.Quantity)
                           }).ToDictionaryAsync(x => x.ProductId, ct);

        var result = new List<BarProductTrendDto>();
        foreach (var p in products)
        {
            sales.TryGetValue(p.Id, out var s);
            int last7 = s?.Last7 ?? 0;
            int prev7 = s?.Prev7 ?? 0;
            int last30 = s?.Last30 ?? 0;

            double trendPct = prev7 > 0
                ? Math.Round(((double)(last7 - prev7) / prev7) * 100.0, 1)
                : (last7 > 0 ? 100.0 : 0.0);

            string cls = trendPct >= 20 && last7 >= 5 ? "TrendingUp"
                : trendPct <= -20 && prev7 >= 5 ? "Declining"
                : last7 >= 20 ? "FastMoving"
                : last30 <= 3 ? "SlowMoving"
                : "Steady";

            int stock = balances.GetValueOrDefault(p.Id, p.FrontBarUnits) + p.MainStoreUnits;
            double hourlyRate = last7 / 168.0;
            double? stockOutHours = hourlyRate > 0.001 ? Math.Round(stock / hourlyRate, 1) : null;
            int target7DayBuffer = Math.Max(p.MinReorderPoint * 2, (int)Math.Ceiling(last7 * 1.25));
            int recommendedRestock = Math.Max(0, target7DayBuffer - stock);

            result.Add(new BarProductTrendDto(
                p.Id, p.Code, p.Name, p.Category,
                p.DefaultStationId,
                p.DefaultStationId.HasValue ? stations.GetValueOrDefault(p.DefaultStationId.Value, "General") : "General",
                last7, prev7, last30, trendPct, cls, stock, recommendedRestock, stockOutHours));
        }

        return result.OrderByDescending(r => r.UnitsLast7Days).ThenBy(r => r.Name).ToList();
    }
}

// ─── MULTI-VENUE EXECUTIVE & GROUP HOSPITALITY DASHBOARD (SECTION 10) ────────

public record HospitalityVenueSummaryDto(
    Guid BusinessUnitId,
    string VenueCode,
    string VenueName,
    bool IsActive,
    decimal TodaySalesTzs,
    decimal CashConfirmedTzs,
    decimal MobileConfirmedTzs,
    decimal CashWithStaffTzs,
    decimal OutstandingBillsTzs,
    decimal StockShortageCostTzs,
    decimal CashDiscrepancyTzs,
    int CriticalAlerts,
    bool DailyReportSigned,
    string? SignedByName,
    DateTime? SignedAtUtc
);

public record HospitalityExecutiveOverviewDto(
    DateTime ReportDateUtc,
    int TotalVenues,
    int ActiveVenues,
    decimal TodaySalesTzs,
    decimal CashConfirmedTzs,
    decimal MobileConfirmedTzs,
    decimal CashWithStaffTzs,
    decimal OutstandingBillsTzs,
    decimal StockShortageAtCostTzs,
    decimal CashDiscrepancyTzs,
    int CriticalAlerts,
    int UnsignedReports,
    List<HospitalityVenueSummaryDto> Venues
);

public record GetHospitalityExecutiveOverviewQuery(
    Guid RequestingUserId,
    DateTime? ReportDateUtc = null
) : IRequest<HospitalityExecutiveOverviewDto>;

public class GetHospitalityExecutiveOverviewQueryHandler
    : IRequestHandler<GetHospitalityExecutiveOverviewQuery, HospitalityExecutiveOverviewDto>
{
    private readonly IMagiqueDbContext _db;
    public GetHospitalityExecutiveOverviewQueryHandler(IMagiqueDbContext db) => _db = db;

    public async Task<HospitalityExecutiveOverviewDto> Handle(GetHospitalityExecutiveOverviewQuery request, CancellationToken ct)
    {
        var user = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == request.RequestingUserId, ct);
        if (user.AccountStatus != AccountStatus.Active || user.IsLocked)
            throw new UnauthorizedAccessException("Inactive account.");

        var reportDay = (request.ReportDateUtc ?? DateTime.UtcNow).Date;
        var nextDay = reportDay.AddDays(1);

        var allowedIds = user.GetAllBusinessUnitIds();
        var isGlobal = user.Scope == UserScope.Global;

        var venueQuery = _db.BusinessUnits.AsNoTracking();
        if (!isGlobal)
        {
            venueQuery = venueQuery.Where(b => allowedIds.Contains(b.Id));
        }

        var allUnits = await venueQuery.OrderBy(b => b.Code).ToListAsync(ct);
        var stationBuIds = await _db.BarStations.AsNoTracking().Select(s => s.BusinessUnitId).Distinct().ToListAsync(ct);
        var venues = allUnits
            .Where(b => stationBuIds.Contains(b.Id) ||
                        b.BusinessType.Contains("Hospitality", StringComparison.OrdinalIgnoreCase) ||
                        b.BusinessType.Contains("Bar", StringComparison.OrdinalIgnoreCase) ||
                        b.BusinessType.Contains("Lounge", StringComparison.OrdinalIgnoreCase) ||
                        !isGlobal)
            .ToList();

        var venueIds = venues.Select(v => v.Id).ToList();

        var orders = await _db.BarOrders.AsNoTracking()
            .Where(o => venueIds.Contains(o.BusinessUnitId) && o.Status != BarOrderStatus.Voided &&
                        o.CreatedAt >= reportDay && o.CreatedAt < nextDay)
            .ToListAsync(ct);

        var openUnpaidOrders = await _db.BarOrders.AsNoTracking()
            .Where(o => venueIds.Contains(o.BusinessUnitId) && o.Status == BarOrderStatus.Open &&
                        o.PaymentStatus != BarPaymentStatus.Paid)
            .ToListAsync(ct);

        var payments = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => venueIds.Contains(p.BusinessUnitId) && !p.IsReversed &&
                        p.PaidAt >= reportDay && p.PaidAt < nextDay)
            .ToListAsync(ct);

        var custodies = await _db.BarCashCustodies.AsNoTracking()
            .Where(c => venueIds.Contains(c.BusinessUnitId) && c.Status != BarCashCustodyStatus.Reversed)
            .ToListAsync(ct);

        var shifts = await _db.BarShifts.AsNoTracking()
            .Where(s => venueIds.Contains(s.BusinessUnitId) && s.OpenedAt >= reportDay && s.OpenedAt < nextDay)
            .ToListAsync(ct);

        var investigations = await _db.BarRevenueInvestigations.AsNoTracking()
            .Where(i => venueIds.Contains(i.BusinessUnitId) && i.Status == BarInvestigationStatus.Open)
            .ToListAsync(ct);

        var signOffs = await _db.BarDailyReportSignOffs.AsNoTracking()
            .Where(s => venueIds.Contains(s.BusinessUnitId) && s.ReportDateUtc == reportDay)
            .ToDictionaryAsync(s => s.BusinessUnitId, ct);

        var summaries = new List<HospitalityVenueSummaryDto>();
        foreach (var v in venues)
        {
            var vOrders = orders.Where(o => o.BusinessUnitId == v.Id).ToList();
            var vPayments = payments.Where(p => p.BusinessUnitId == v.Id).ToList();
            var vCustody = custodies.Where(c => c.BusinessUnitId == v.Id).ToList();
            var vShifts = shifts.Where(s => s.BusinessUnitId == v.Id).ToList();
            var vInv = investigations.Where(i => i.BusinessUnitId == v.Id).ToList();
            signOffs.TryGetValue(v.Id, out var signOff);

            decimal todaySales = vOrders.Sum(o => Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs));
            decimal cashConfirmed = vPayments
                .Where(p => string.Equals(p.PaymentMethod, "Cash", StringComparison.OrdinalIgnoreCase))
                .Sum(p => p.AmountTzs);
            decimal mobileConfirmed = vPayments
                .Where(p => !string.Equals(p.PaymentMethod, "Cash", StringComparison.OrdinalIgnoreCase))
                .Sum(p => p.AmountTzs);

            // Strictly separate cash held with staff (unconfirmed) from confirmed collections to prevent double-counting.
            decimal cashWithStaff = vCustody
                .Where(c => c.ReceivedAt == null)
                .Sum(c => Math.Max(0m, c.Amount - c.Received));
            decimal cashDiscrepancy = vCustody
                .Where(c => c.ReceivedAt != null && c.DiscrepancyAmount > 0m)
                .Sum(c => c.DiscrepancyAmount);
            decimal outstandingBills = openUnpaidOrders
                .Where(o => o.BusinessUnitId == v.Id)
                .Sum(o => Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs - o.CashInTransitTzs));
            decimal stockShortage = vShifts.Sum(s => s.TotalVarianceCostTzs + s.OvernightVarianceCostTzs);
            int criticalAlerts = vInv.Count(i => i.Severity == BarAlertSeverity.Critical);

            summaries.Add(new HospitalityVenueSummaryDto(
                v.Id, v.Code, v.Name, v.IsActive,
                todaySales, cashConfirmed, mobileConfirmed, cashWithStaff,
                outstandingBills, stockShortage, cashDiscrepancy, criticalAlerts,
                signOff != null, signOff?.SignedByName, signOff?.SignedAtUtc));
        }

        return new HospitalityExecutiveOverviewDto(
            reportDay,
            summaries.Count,
            summaries.Count(x => x.IsActive),
            summaries.Sum(x => x.TodaySalesTzs),
            summaries.Sum(x => x.CashConfirmedTzs),
            summaries.Sum(x => x.MobileConfirmedTzs),
            summaries.Sum(x => x.CashWithStaffTzs),
            summaries.Sum(x => x.OutstandingBillsTzs),
            summaries.Sum(x => x.StockShortageCostTzs),
            summaries.Sum(x => x.CashDiscrepancyTzs),
            summaries.Sum(x => x.CriticalAlerts),
            summaries.Count(x => x.IsActive && !x.DailyReportSigned),
            summaries);
    }
}

// ─── OFFLINE TILL EXACT-ONCE SYNC (SECTION 11) ───────────────────────────────

public record OfflineBarTransactionInput(
    string ClientTransactionId,
    string DeviceId,
    Guid? StationId,
    string OperationType, // "CashOrder", "CashCollect", "TicketIssue"
    DateTime ClientTimestampUtc,
    Guid? VenueTableId = null,
    string? TableOrTabLabel = null,
    List<CreateBarOrderItemInput>? Items = null,
    Guid? OrderId = null,
    decimal? AmountTzs = null,
    Guid? TicketId = null
);

public record OfflineBarSyncItemResultDto(
    string ClientTransactionId,
    string Status, // "Applied", "AlreadySynced", "Rejected"
    Guid? ResultEntityId,
    string? ErrorMessage
);

public record SyncOfflineBarTransactionsCommand(
    Guid BusinessUnitId,
    Guid ActorUserId,
    List<OfflineBarTransactionInput> Transactions
) : IRequest<List<OfflineBarSyncItemResultDto>>;

public class SyncOfflineBarTransactionsCommandHandler
    : IRequestHandler<SyncOfflineBarTransactionsCommand, List<OfflineBarSyncItemResultDto>>
{
    private readonly IMagiqueDbContext _db;
    private readonly IMediator _mediator;

    public SyncOfflineBarTransactionsCommandHandler(IMagiqueDbContext db, IMediator mediator)
    {
        _db = db;
        _mediator = mediator;
    }

    public async Task<List<OfflineBarSyncItemResultDto>> Handle(SyncOfflineBarTransactionsCommand request, CancellationToken ct)
    {
        var results = new List<OfflineBarSyncItemResultDto>();
        foreach (var tx in request.Transactions)
        {
            if (string.IsNullOrWhiteSpace(tx.ClientTransactionId))
            {
                results.Add(new OfflineBarSyncItemResultDto("", "Rejected", null, "ClientTransactionId is required."));
                continue;
            }

            var existing = await _db.BarOfflineSyncRecords.AsNoTracking()
                .FirstOrDefaultAsync(r => r.ClientTransactionId == tx.ClientTransactionId, ct);
            if (existing != null)
            {
                results.Add(new OfflineBarSyncItemResultDto(
                    tx.ClientTransactionId, "AlreadySynced", existing.ResultEntityId, existing.ErrorMessage));
                continue;
            }

            try
            {
                Guid? resultId = null;
                if (string.Equals(tx.OperationType, "CashOrder", StringComparison.OrdinalIgnoreCase))
                {
                    if (tx.Items == null || tx.Items.Count == 0)
                        throw new InvalidOperationException("Offline CashOrder requires items.");
                    var created = await _mediator.Send(new CreateBarOrderCommand(
                        request.BusinessUnitId, tx.VenueTableId, tx.TableOrTabLabel ?? "Offline Counter",
                        "PayFirst", tx.Items, request.ActorUserId), ct);
                    var orderEntity = await _db.BarOrders.SingleAsync(o => o.Id == created.Id, ct);
                    orderEntity.ClientRequestId = tx.ClientTransactionId;
                    resultId = created.Id;
                }
                else if (string.Equals(tx.OperationType, "CashCollect", StringComparison.OrdinalIgnoreCase))
                {
                    if (!tx.OrderId.HasValue || (tx.AmountTzs ?? 0m) <= 0m)
                        throw new InvalidOperationException("Offline CashCollect requires OrderId and positive AmountTzs.");
                    var bill = await _db.BarOrders.SingleAsync(o => o.Id == tx.OrderId.Value && o.BusinessUnitId == request.BusinessUnitId, ct);
                    var remaining = bill.TotalAmountTzs - bill.DiscountTzs - bill.PaidAmountTzs - bill.CashInTransitTzs;
                    if (tx.AmountTzs!.Value > remaining)
                        throw new InvalidOperationException("Offline collection exceeds bill balance.");
                    bill.CashInTransitTzs += tx.AmountTzs.Value;
                    var custody = new BarCashCustody
                    {
                        BusinessUnitId = request.BusinessUnitId,
                        OrderId = bill.Id,
                        CollectorId = request.ActorUserId,
                        Amount = tx.AmountTzs.Value,
                        Status = BarCashCustodyStatus.Collected,
                        CollectedAt = tx.ClientTimestampUtc,
                        ClientRequestId = tx.ClientTransactionId
                    };
                    _db.BarCashCustodies.Add(custody);
                    resultId = custody.Id;
                }
                else if (string.Equals(tx.OperationType, "TicketIssue", StringComparison.OrdinalIgnoreCase))
                {
                    if (!tx.TicketId.HasValue)
                        throw new InvalidOperationException("Offline TicketIssue requires TicketId.");
                    var issued = await _mediator.Send(new IssueStationTicketCommand(tx.TicketId.Value, request.ActorUserId), ct);
                    resultId = issued.Id;
                }
                else
                {
                    throw new InvalidOperationException($"Unsupported offline operation '{tx.OperationType}'. Policy changes, refunds, and emergency shifts require connectivity.");
                }

                _db.BarOfflineSyncRecords.Add(new BarOfflineSyncRecord
                {
                    BusinessUnitId = request.BusinessUnitId,
                    StationId = tx.StationId,
                    DeviceId = tx.DeviceId,
                    ClientTransactionId = tx.ClientTransactionId,
                    OperationType = tx.OperationType,
                    ResultEntityId = resultId,
                    Status = "Applied",
                    ClientTimestampUtc = tx.ClientTimestampUtc,
                    ProcessedAtUtc = DateTime.UtcNow
                });
                await _db.SaveChangesAsync(ct);

                results.Add(new OfflineBarSyncItemResultDto(tx.ClientTransactionId, "Applied", resultId, null));
            }
            catch (Exception ex)
            {
                results.Add(new OfflineBarSyncItemResultDto(tx.ClientTransactionId, "Rejected", null, ex.Message));
            }
        }

        return results;
    }
}
