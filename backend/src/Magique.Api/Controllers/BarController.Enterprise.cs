using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    [HttpPost("orders/{orderId:guid}/approve-credit")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> ApproveCredit(Guid orderId, [FromBody] ApproveBarCreditRequest request, CancellationToken ct)
    {
        var order = await _db.BarOrders.Include(o => o.Tickets).SingleOrDefaultAsync(o => o.Id == orderId, ct);
        if (order == null) return NotFound();
        var actor = await Staff(order.BusinessUnitId);
        if (order.WaiterUserId == actor.Id) return Forbid();
        await RequireDuty(order.BusinessUnitId);
        if (string.IsNullOrWhiteSpace(request.Reason) || request.Reason.Length > 500 ||
            request.LimitTzs <= 0 || !order.BarGuestProfileId.HasValue ||
            !await _db.BarGuestProfiles.AnyAsync(g => g.Id == order.BarGuestProfileId &&
                g.BusinessUnitId == order.BusinessUnitId, ct))
            return BadRequest(new { error = "Select an identified guest, limit and reason." });
        var tickets = order.Tickets.Where(t => t.RequiresCreditApproval &&
            t.Status == BarTicketStatus.AwaitingPayment).ToList();
        if (tickets.Count == 0 || tickets.Sum(t => t.RequiredPaymentTzs) > request.LimitTzs)
            return Conflict(new { error = "Check the outstanding credit tickets and limit." });
        await ConfirmAsync(order.BusinessUnitId, request.Pin, "BAR_CREDIT_APPROVE", orderId,
            UserRole.BarCashier, UserRole.BarOperationsManager, UserRole.BarSupervisor,
            UserRole.ManagingDirector, UserRole.ExecutiveOwner);
        foreach (var ticket in tickets)
        {
            ticket.CreditApprovedBy = actor.Id;
            ticket.CreditApprovalReason = $"{request.LimitTzs:N2} TZS: {request.Reason.Trim()}";
            ticket.RequiredPaymentTzs = 0;
            ticket.Status = BarTicketStatus.Queued;
        }
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true });
    }
    // ─── REVENUE PROTECTION CENTRE ───────────────────────────────────────────

    [HttpGet("revenue-protection/{unit:guid}")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> GetRevenueProtection(Guid unit)
    {
        await Staff(unit);
        var dto = await _mediator.Send(new GetRevenueProtectionDashboardQuery(unit));
        return Ok(dto);
    }

    [HttpPost("revenue-protection/{unit:guid}/scan")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> RunRevenueProtectionScan(Guid unit)
    {
        await Staff(unit);
        var created = await _mediator.Send(new RunRevenueProtectionScanCommand(unit));
        return Ok(new { createdInvestigations = created });
    }

    [HttpPut("revenue-protection/{unit:guid}/config")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> UpdateRevenueProtectionConfig(Guid unit, [FromBody] UpdateRevenueProtectionConfigRequest request, CancellationToken ct)
    {
        await ConfirmAsync(unit, request.Pin, "BAR_REVENUE_CONFIG", unit,
            UserRole.BarOperationsManager, UserRole.GroupBarManager,
            UserRole.DirectorOfOperations, UserRole.ManagingDirector, UserRole.ExecutiveOwner);

        var cfg = await _db.BarRevenueProtectionConfigs.FirstOrDefaultAsync(c => c.BusinessUnitId == unit, ct);
        if (cfg == null)
        {
            cfg = new BarRevenueProtectionConfig { BusinessUnitId = unit };
            _db.BarRevenueProtectionConfigs.Add(cfg);
        }

        cfg.CashReminderMinutes = Math.Clamp(request.CashReminderMinutes, 1, 240);
        cfg.SupervisorAlertMinutes = Math.Clamp(request.SupervisorAlertMinutes, cfg.CashReminderMinutes, 360);
        cfg.ManagerAlertMinutes = Math.Clamp(request.ManagerAlertMinutes, cfg.SupervisorAlertMinutes, 480);
        cfg.MaxCashHoldTzs = Math.Max(10_000m, request.MaxCashHoldTzs);
        cfg.BlockShiftCloseWithUnresolvedCash = request.BlockShiftCloseWithUnresolvedCash;
        cfg.OpenTabMaxMinutes = Math.Clamp(request.OpenTabMaxMinutes, 30, 1440);
        cfg.EmergencyShiftAlertThresholdPerWeek = Math.Clamp(request.EmergencyShiftAlertThresholdPerWeek, 1, 50);
        cfg.UpdatedAtUtc = DateTime.UtcNow;

        await _db.SaveChangesAsync(ct);
        return Ok(cfg);
    }

    [HttpPost("revenue-protection/investigations/{id:guid}/resolve")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> ResolveInvestigation(Guid id, [FromBody] ResolveInvestigationRequest request, CancellationToken ct)
    {
        var inv = await _db.BarRevenueInvestigations.SingleOrDefaultAsync(x => x.Id == id, ct);
        if (inv == null) return NotFound();
        var actor = await Staff(inv.BusinessUnitId);
        if (inv.SubjectUserId == actor.Id) return Forbid(); // No self-resolution

        await ConfirmAsync(inv.BusinessUnitId, request.Pin, "BAR_INVESTIGATION_RESOLVE", id,
            UserRole.BarSupervisor, UserRole.BarOperationsManager, UserRole.GroupBarManager,
            UserRole.DirectorOfOperations, UserRole.ManagingDirector, UserRole.ExecutiveOwner);

        inv.Status = request.Dismiss ? BarInvestigationStatus.Dismissed : BarInvestigationStatus.Resolved;
        inv.ResolvedAtUtc = DateTime.UtcNow;
        inv.ResolvedByUserId = actor.Id;
        inv.ResolutionNotes = request.Notes?.Trim();
        await _db.SaveChangesAsync(ct);
        return Ok(inv);
    }

    // ─── PAYMENT REVERSAL, COMPLIMENTARY & DISCRETIONARY DISCOUNT ────────────

    [HttpPost("payments/{paymentId:guid}/reverse")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> ReverseOrderPayment(Guid paymentId, [FromBody] ReverseBarPaymentRequest request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Reason)) return BadRequest(new { error = "Reason is required." });
        var payment = await _db.BarOrderPayments.Include(p => p.BarOrder).SingleOrDefaultAsync(p => p.Id == paymentId, ct);
        if (payment == null || payment.BarOrder == null) return NotFound();
        if (payment.IsReversed) return Conflict(new { error = "Payment is already reversed." });

        var actor = await Staff(payment.BusinessUnitId);
        if (payment.CashierUserId == actor.Id || payment.BarOrder.WaiterUserId == actor.Id)
            return Forbid(); // No self-approval of sensitive exceptions

        await ConfirmAsync(payment.BusinessUnitId, request.Pin, "BAR_PAYMENT_REVERSE", paymentId,
            UserRole.BarOperationsManager, UserRole.GroupBarManager,
            UserRole.DirectorOfOperations, UserRole.ManagingDirector, UserRole.ExecutiveOwner);

        payment.IsReversed = true;
        payment.ReversedAtUtc = DateTime.UtcNow;
        payment.ReversedByUserId = actor.Id;
        payment.ReversalReason = request.Reason.Trim();

        payment.BarOrder.PaidAmountTzs = Math.Max(0m, payment.BarOrder.PaidAmountTzs - payment.AmountTzs);
        payment.BarOrder.PaymentStatus = payment.BarOrder.PaidAmountTzs <= 0m
            ? BarPaymentStatus.Unpaid
            : BarPaymentStatus.PartiallyPaid;
        payment.BarOrder.Status = BarOrderStatus.Open;
        payment.BarOrder.UpdatedAt = DateTime.UtcNow;

        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true, paymentId, orderId = payment.BarOrderId, newPaidAmountTzs = payment.BarOrder.PaidAmountTzs });
    }

    [HttpPost("orders/{orderId:guid}/complimentary")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> ApproveComplimentary(Guid orderId, [FromBody] ManagerOrderExceptionRequest request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Reason)) return BadRequest(new { error = "Reason is required." });
        var order = await _db.BarOrders.Include(o => o.Tickets).SingleOrDefaultAsync(o => o.Id == orderId, ct);
        if (order == null) return NotFound();
        var actor = await Staff(order.BusinessUnitId);
        if (order.WaiterUserId == actor.Id) return Forbid(); // No self-approval

        await ConfirmAsync(order.BusinessUnitId, request.Pin, "BAR_COMPLIMENTARY_APPROVE", orderId,
            UserRole.BarOperationsManager, UserRole.GroupBarManager,
            UserRole.DirectorOfOperations, UserRole.ManagingDirector, UserRole.ExecutiveOwner);

        order.IsComplimentary = true;
        order.ComplimentaryApprovedByUserId = actor.Id;
        order.ComplimentaryReason = request.Reason.Trim();
        order.DiscountTzs = order.TotalAmountTzs;
        order.PaymentStatus = BarPaymentStatus.Paid;
        order.PaymentMethod = "Complimentary";
        foreach (var t in order.Tickets.Where(t => t.Status == BarTicketStatus.AwaitingPayment))
        {
            t.Status = BarTicketStatus.Queued;
        }
        order.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true, orderId });
    }

    [HttpPost("orders/{orderId:guid}/discount")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> ApplyDiscretionaryDiscount(Guid orderId, [FromBody] ManagerDiscountRequest request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Reason) || request.DiscountTzs <= 0)
            return BadRequest(new { error = "Positive discount and reason are required." });
        var order = await _db.BarOrders.SingleOrDefaultAsync(o => o.Id == orderId, ct);
        if (order == null) return NotFound();
        var actor = await Staff(order.BusinessUnitId);
        if (order.WaiterUserId == actor.Id) return Forbid(); // No self-approval

        await ConfirmAsync(order.BusinessUnitId, request.Pin, "BAR_DISCOUNT_APPROVE", orderId,
            UserRole.BarOperationsManager, UserRole.GroupBarManager,
            UserRole.DirectorOfOperations, UserRole.ManagingDirector, UserRole.ExecutiveOwner);

        var maxDiscount = Math.Max(0m, order.TotalAmountTzs - order.PaidAmountTzs);
        if (request.DiscountTzs > maxDiscount)
            return Conflict(new { error = $"Discount cannot exceed unpaid balance (TZS {maxDiscount:N0})." });

        order.DiscountTzs += request.DiscountTzs;
        order.ManagerOverrideUserId = actor.Id;
        order.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true, orderId, totalDiscountTzs = order.DiscountTzs });
    }

    // ─── PRODUCT TRENDS & ANALYTICS ──────────────────────────────────────────

    [HttpGet("analytics/trends/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> GetProductTrends(Guid unit)
    {
        await Staff(unit);
        var trends = await _mediator.Send(new GetBarProductTrendsQuery(unit));
        return Ok(trends);
    }

    // ─── STOCK ADJUSTMENTS & INTER-VENUE TRANSFERS ───────────────────────────

    [HttpPost("stock-adjustments")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> ApproveStockAdjustment([FromBody] BarStockAdjustmentRequest request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Reason) || request.DeltaUnits == 0)
            return BadRequest(new { error = "Provide non-zero DeltaUnits and a mandatory reason." });

        var product = await _db.BarProducts.SingleOrDefaultAsync(p => p.Id == request.BarProductId, ct);
        if (product == null) return NotFound();

        var actor = await Staff(product.BusinessUnitId);
        await ConfirmAsync(product.BusinessUnitId, request.Pin, "BAR_STOCK_ADJUST", product.Id,
            UserRole.BarOperationsManager, UserRole.GroupBarManager,
            UserRole.DirectorOfOperations, UserRole.ManagingDirector, UserRole.ExecutiveOwner);

        if (request.BarStationId.HasValue)
        {
            var bal = await _db.StationStockBalances
                .FirstOrDefaultAsync(b => b.BarStationId == request.BarStationId.Value && b.BarProductId == product.Id, ct);
            if (bal == null)
            {
                bal = new StationStockBalance
                {
                    BusinessUnitId = product.BusinessUnitId,
                    BarStationId = request.BarStationId.Value,
                    BarProductId = product.Id,
                    SealedUnits = 0
                };
                _db.StationStockBalances.Add(bal);
            }
            if (bal.SealedUnits + request.DeltaUnits < 0)
                return Conflict(new { error = "Adjustment would result in negative counter stock." });
            bal.SealedUnits += request.DeltaUnits;
            bal.UpdatedAt = DateTime.UtcNow;
        }
        else
        {
            if (product.MainStoreUnits + request.DeltaUnits < 0)
                return Conflict(new { error = "Adjustment would result in negative store stock." });
            product.MainStoreUnits += request.DeltaUnits;
        }

        var adj = new BarStockAdjustment
        {
            BusinessUnitId = product.BusinessUnitId,
            BarStationId = request.BarStationId,
            BarProductId = product.Id,
            AdjustmentCode = $"ADJ-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
            DeltaUnits = request.DeltaUnits,
            CostImpactTzs = request.DeltaUnits * product.CostPriceTzs,
            Reason = request.Reason.Trim(),
            ApprovedByUserId = actor.Id,
            ApprovedByName = actor.FullName,
            CreatedAtUtc = DateTime.UtcNow
        };
        _db.BarStockAdjustments.Add(adj);

        _db.BarStockMovements.Add(new BarStockMovement
        {
            BusinessUnitId = product.BusinessUnitId,
            BarProductId = product.Id,
            MovementType = BarStockMovementType.StockAdjustment,
            DeltaMainStoreUnits = request.BarStationId.HasValue ? 0 : request.DeltaUnits,
            DeltaFrontBarUnits = request.BarStationId.HasValue ? request.DeltaUnits : 0,
            BalanceMainStoreAfter = product.MainStoreUnits,
            BalanceFrontBarAfter = product.FrontBarUnits,
            BalanceOpenMlAfter = product.FrontBarOpenMl,
            UnitCostTzs = product.CostPriceTzs,
            PerformedByUserId = actor.Id,
            ReferenceCode = adj.AdjustmentCode,
            ReferenceEntityId = adj.Id,
            Notes = adj.Reason
        });

        await _db.SaveChangesAsync(ct);
        return StatusCode(StatusCodes.Status201Created, adj);
    }

    [HttpGet("inter-venue-transfers")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> GetInterVenueTransfers([FromQuery] Guid? businessUnitId, CancellationToken ct)
    {
        var scoped = await ScopeAsync(businessUnitId, allowGroup: true);
        var query = _db.BarInterVenueTransfers.AsNoTracking();
        if (scoped.HasValue)
            query = query.Where(t => t.FromBusinessUnitId == scoped.Value || t.ToBusinessUnitId == scoped.Value);
        var list = await query.OrderByDescending(t => t.CreatedAtUtc).Take(100).ToListAsync(ct);
        return Ok(list);
    }

    [HttpPost("inter-venue-transfers")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> CreateInterVenueTransfer([FromBody] CreateInterVenueTransferRequest request, CancellationToken ct)
    {
        if (request.FromBusinessUnitId == request.ToBusinessUnitId || request.QuantityUnits <= 0)
            return BadRequest(new { error = "Select distinct source/destination venues and positive quantity." });

        var actor = await Staff(request.FromBusinessUnitId);
        var product = await _db.BarProducts.AsNoTracking()
            .SingleOrDefaultAsync(p => p.Id == request.SourceProductId && p.BusinessUnitId == request.FromBusinessUnitId, ct);
        if (product == null) return NotFound();

        var transfer = new BarInterVenueTransfer
        {
            TransferCode = $"IVT-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
            FromBusinessUnitId = request.FromBusinessUnitId,
            ToBusinessUnitId = request.ToBusinessUnitId,
            SourceProductId = product.Id,
            ProductCode = product.Code,
            ProductName = product.Name,
            QuantityUnits = request.QuantityUnits,
            Status = BarRestockStatus.Pending,
            RequestedByUserId = actor.Id,
            RequestedByName = actor.FullName,
            Notes = request.Notes?.Trim()
        };
        _db.BarInterVenueTransfers.Add(transfer);
        await _db.SaveChangesAsync(ct);
        return StatusCode(StatusCodes.Status201Created, transfer);
    }

    [HttpPost("inter-venue-transfers/{id:guid}/dispatch")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> DispatchInterVenueTransfer(Guid id, [FromBody] BarPinRequest request, CancellationToken ct)
    {
        var transfer = await _db.BarInterVenueTransfers.SingleOrDefaultAsync(t => t.Id == id, ct);
        if (transfer == null) return NotFound();
        if (transfer.Status != BarRestockStatus.Pending) return Conflict(new { error = "Transfer already dispatched." });

        var actor = await Staff(transfer.FromBusinessUnitId);
        await ConfirmAsync(transfer.FromBusinessUnitId, request.Pin, "BAR_IVT_DISPATCH", id,
            UserRole.MainStoreManager, UserRole.BarOperationsManager, UserRole.GroupBarManager, UserRole.ManagingDirector, UserRole.ExecutiveOwner);

        var sourceProd = await _db.BarProducts.SingleAsync(p => p.Id == transfer.SourceProductId, ct);
        if (sourceProd.MainStoreUnits < transfer.QuantityUnits)
            return Conflict(new { error = $"Insufficient store stock. Available: {sourceProd.MainStoreUnits}." });

        sourceProd.MainStoreUnits -= transfer.QuantityUnits;
        transfer.Status = BarRestockStatus.Dispatched;
        transfer.DispatchedByUserId = actor.Id;
        transfer.DispatchedByName = actor.FullName;
        transfer.DispatchedAtUtc = DateTime.UtcNow;

        _db.BarStockMovements.Add(new BarStockMovement
        {
            BusinessUnitId = transfer.FromBusinessUnitId,
            BarProductId = sourceProd.Id,
            MovementType = BarStockMovementType.InterVenueTransferOut,
            DeltaMainStoreUnits = -transfer.QuantityUnits,
            BalanceMainStoreAfter = sourceProd.MainStoreUnits,
            BalanceFrontBarAfter = sourceProd.FrontBarUnits,
            BalanceOpenMlAfter = sourceProd.FrontBarOpenMl,
            UnitCostTzs = sourceProd.CostPriceTzs,
            PerformedByUserId = actor.Id,
            ReferenceCode = transfer.TransferCode,
            ReferenceEntityId = transfer.Id,
            Notes = $"Dispatched to venue {transfer.ToBusinessUnitId}"
        });

        await _db.SaveChangesAsync(ct);
        return Ok(transfer);
    }

    [HttpPost("inter-venue-transfers/{id:guid}/receive")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> ReceiveInterVenueTransfer(Guid id, [FromBody] BarPinRequest request, CancellationToken ct)
    {
        var transfer = await _db.BarInterVenueTransfers.SingleOrDefaultAsync(t => t.Id == id, ct);
        if (transfer == null) return NotFound();
        if (transfer.Status != BarRestockStatus.Dispatched) return Conflict(new { error = "Transfer is not in transit." });

        var actor = await Staff(transfer.ToBusinessUnitId);
        if (transfer.DispatchedByUserId == actor.Id) return Forbid(); // Independent receiver confirmation

        await ConfirmAsync(transfer.ToBusinessUnitId, request.Pin, "BAR_IVT_RECEIVE", id,
            UserRole.MainStoreManager, UserRole.BarOperationsManager, UserRole.GroupBarManager, UserRole.ManagingDirector, UserRole.ExecutiveOwner);

        var destProd = await _db.BarProducts.FirstOrDefaultAsync(
            p => p.BusinessUnitId == transfer.ToBusinessUnitId && p.Code == transfer.ProductCode, ct);
        if (destProd == null)
        {
            var src = await _db.BarProducts.AsNoTracking().SingleAsync(p => p.Id == transfer.SourceProductId, ct);
            destProd = new BarProduct
            {
                BusinessUnitId = transfer.ToBusinessUnitId,
                Code = src.Code,
                Name = src.Name,
                Category = src.Category,
                UnitType = src.UnitType,
                VolumeMl = src.VolumeMl,
                PriceTzs = src.PriceTzs,
                CostPriceTzs = src.CostPriceTzs,
                TotSellingPriceTzs = src.TotSellingPriceTzs,
                TrackingMode = src.TrackingMode,
                UnitsPerCrate = src.UnitsPerCrate,
                TotsPerBottle = src.TotsPerBottle,
                AllowWholeBottleSale = src.AllowWholeBottleSale,
                AllowTotSale = src.AllowTotSale,
                RequiresEmptyBottleReturn = src.RequiresEmptyBottleReturn,
                MainStoreUnits = 0
            };
            _db.BarProducts.Add(destProd);
        }

        destProd.MainStoreUnits += transfer.QuantityUnits;
        transfer.DestinationProductId = destProd.Id;
        transfer.Status = BarRestockStatus.Received;
        transfer.ReceivedByUserId = actor.Id;
        transfer.ReceivedByName = actor.FullName;
        transfer.ReceivedAtUtc = DateTime.UtcNow;

        _db.BarStockMovements.Add(new BarStockMovement
        {
            BusinessUnitId = transfer.ToBusinessUnitId,
            BarProductId = destProd.Id,
            MovementType = BarStockMovementType.InterVenueTransferIn,
            DeltaMainStoreUnits = transfer.QuantityUnits,
            BalanceMainStoreAfter = destProd.MainStoreUnits,
            BalanceFrontBarAfter = destProd.FrontBarUnits,
            BalanceOpenMlAfter = destProd.FrontBarOpenMl,
            UnitCostTzs = destProd.CostPriceTzs,
            PerformedByUserId = actor.Id,
            ReferenceCode = transfer.TransferCode,
            ReferenceEntityId = transfer.Id,
            Notes = $"Received from venue {transfer.FromBusinessUnitId}"
        });

        await _db.SaveChangesAsync(ct);
        return Ok(transfer);
    }

    // ─── EXECUTIVE / GROUP / VENUE HOSPITALITY OVERVIEW & DAILY SIGN-OFF ─────

    [HttpGet("executive-overview")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> GetExecutiveOverview([FromQuery] DateTime? reportDateUtc = null)
    {
        var overview = await _mediator.Send(new GetHospitalityExecutiveOverviewQuery(GetCurrentUserId(), reportDateUtc));
        return Ok(overview);
    }

    [HttpPost("daily-signoff/{unit:guid}")]
    [HasPermission(Permissions.BarAudit)]
    public async Task<IActionResult> SignOffDailyReport(Guid unit, [FromBody] SignOffDailyBarReportRequest request, CancellationToken ct)
    {
        var actor = await Staff(unit);
        await ConfirmAsync(unit, request.Pin, "BAR_DAILY_REPORT_APPROVE", unit,
            UserRole.BarOperationsManager, UserRole.GroupBarManager,
            UserRole.DirectorOfOperations, UserRole.ManagingDirector, UserRole.ExecutiveOwner);

        var day = (request.ReportDateUtc ?? DateTime.UtcNow).Date;
        var existing = await _db.BarDailyReportSignOffs.FirstOrDefaultAsync(s => s.BusinessUnitId == unit && s.ReportDateUtc == day, ct);
        if (existing != null) return Conflict(new { error = "Daily report for this date is already signed off." });

        var overview = await _mediator.Send(new GetHospitalityExecutiveOverviewQuery(actor.Id, day), ct);
        var v = overview.Venues.FirstOrDefault(x => x.BusinessUnitId == unit);

        var signOff = new BarDailyReportSignOff
        {
            BusinessUnitId = unit,
            ReportDateUtc = day,
            SignedByUserId = actor.Id,
            SignedByName = actor.FullName,
            SignedAtUtc = DateTime.UtcNow,
            TotalSalesTzs = v?.TodaySalesTzs ?? 0m,
            CashConfirmedTzs = v?.CashConfirmedTzs ?? 0m,
            MobileConfirmedTzs = v?.MobileConfirmedTzs ?? 0m,
            CashWithStaffTzs = v?.CashWithStaffTzs ?? 0m,
            OutstandingBillsTzs = v?.OutstandingBillsTzs ?? 0m,
            StockShortageCostTzs = v?.StockShortageCostTzs ?? 0m,
            CashDiscrepancyTzs = v?.CashDiscrepancyTzs ?? 0m,
            Notes = request.Notes?.Trim()
        };
        _db.BarDailyReportSignOffs.Add(signOff);
        await _db.SaveChangesAsync(ct);
        return StatusCode(StatusCodes.Status201Created, signOff);
    }

    // ─── OFFLINE TILL EXACT-ONCE SYNC ────────────────────────────────────────

    [HttpPost("offline-sync/{unit:guid}")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> SyncOfflineTransactions(Guid unit, [FromBody] SyncOfflineBarRequest request)
    {
        await Staff(unit);
        // Legacy payloads lack independently verifiable staff approvals and a
        // server-issued offline authorization. Never replay them as live sales.
        return Conflict(new { error = "Offline sales require a verified till journal. Review legacy entries with a manager." });
    }
}

public record UpdateRevenueProtectionConfigRequest(
    string Pin,
    int CashReminderMinutes = 10,
    int SupervisorAlertMinutes = 20,
    int ManagerAlertMinutes = 30,
    decimal MaxCashHoldTzs = 200_000m,
    bool BlockShiftCloseWithUnresolvedCash = true,
    int OpenTabMaxMinutes = 240,
    int EmergencyShiftAlertThresholdPerWeek = 5
);

public record ResolveInvestigationRequest(string Pin, string? Notes = null, bool Dismiss = false);
public record ReverseBarPaymentRequest(string Pin, string Reason);
public record ManagerOrderExceptionRequest(string Pin, string Reason);
public record ManagerDiscountRequest(string Pin, decimal DiscountTzs, string Reason);
public record BarStockAdjustmentRequest(Guid BarProductId, int DeltaUnits, string Reason, string Pin, Guid? BarStationId = null);
public record CreateInterVenueTransferRequest(Guid FromBusinessUnitId, Guid ToBusinessUnitId, Guid SourceProductId, int QuantityUnits, string? Notes = null);
public record SignOffDailyBarReportRequest(string Pin, DateTime? ReportDateUtc = null, string? Notes = null);
public record SyncOfflineBarRequest(List<OfflineBarTransactionInput> Transactions);
public record ApproveBarCreditRequest(string Pin, decimal LimitTzs, string Reason);
