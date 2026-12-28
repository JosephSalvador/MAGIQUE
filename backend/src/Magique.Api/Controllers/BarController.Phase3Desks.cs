using System.Data;
using System.Text.Json;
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
    public record ReceiveSignedBillRequest(decimal AmountTzs, string PaymentMethod, string? ReferenceCode, string Pin, Guid? RequestId = null);
    public record OrderDiscountRequest(decimal? AmountTzs, decimal? Percent, Guid? ItemId, string Reason, string Pin);

    public record PrepaidAccountModel(Guid Id, string FullName, string? PhoneNumber, decimal BalanceTzs, DateTime CreatedAtUtc, DateTime UpdatedAtUtc);
    public record PrepaidLedgerModel(Guid Id, Guid AccountId, string CustomerName, string Type, string PaymentMethod, decimal AmountTzs, decimal BalanceAfterTzs, string? Memo, Guid? OrderId, string PerformedByName, DateTime CreatedAtUtc);
    public record CreatePrepaidCustomerRequest(string FullName, string? PhoneNumber, decimal InitialDepositTzs = 0m, string? PaymentMethod = "Cash", string? Memo = null, string? Pin = null);
    public record PrepaidTransactionRequest(Guid AccountId, string Type, decimal AmountTzs, string PaymentMethod, string? Memo, Guid? OrderId, string Pin);

    public record SalesSwapRequest(Guid BusinessUnitId, Guid? StationId, List<Guid> OrderItemIds, Guid FromProductId, Guid ToProductId, string Reason, string Pin);

    public record CloseCashierShiftRequest(decimal PhysicalCashTzs, decimal CashExpensesTzs, string? Notes, string Pin);

    private static readonly UserRole[] CashierAndManagerRoles =
    [
        UserRole.BarCashier,
        UserRole.BarSupervisor,
        UserRole.BarOperationsManager,
        UserRole.GroupBarManager,
        UserRole.ManagingDirector,
        UserRole.DirectorOfOperations,
        UserRole.ExecutiveOwner,
        UserRole.SystemAdministrator
    ];

    private static readonly UserRole[] StockAndManagerRoles =
    [
        UserRole.MainStoreManager,
        UserRole.BarOperationsManager,
        UserRole.BarSupervisor,
        UserRole.GroupBarManager,
        UserRole.ManagingDirector,
        UserRole.DirectorOfOperations,
        UserRole.ExecutiveOwner,
        UserRole.SystemAdministrator
    ];

    private async Task AppendBarAuditAsync(Guid unit, string action, string resource, string resourceId, object metadata, CancellationToken ct)
    {
        var actor = await _db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == GetCurrentUserId(), ct);
        var buName = await _db.BusinessUnits.AsNoTracking().Where(b => b.Id == unit).Select(b => b.Name).FirstOrDefaultAsync(ct) ?? "";
        var last = await _db.SecurityAuditLogs.AsNoTracking().OrderByDescending(l => l.SequenceNumber).FirstOrDefaultAsync(ct);
        var seq = (last?.SequenceNumber ?? 0) + 1;
        var prev = last?.CurrentHash ?? SecurityAuditLog.GenesisHash;
        var ts = DateTime.UtcNow;
        var json = JsonSerializer.Serialize(metadata);
        _db.SecurityAuditLogs.Add(new SecurityAuditLog
        {
            SequenceNumber = seq,
            Timestamp = ts,
            PreviousHash = prev,
            CurrentHash = SecurityAuditLog.ComputeHash(seq, prev, ts, action, "BAR", actor?.EmployeeCode, resource, resourceId, true, json),
            ActorUserId = actor?.Id,
            ActorEmployeeCode = actor?.EmployeeCode ?? "",
            ActorName = actor?.FullName ?? "",
            Action = action,
            Category = "BAR",
            Resource = resource,
            ResourceId = resourceId,
            BusinessUnitId = unit,
            BusinessUnitName = buName,
            IpAddress = HttpContext?.Connection?.RemoteIpAddress?.ToString() ?? "local",
            UserAgent = HttpContext?.Request?.Headers.UserAgent.ToString() ?? "MagiqueAPI",
            IsSuccess = true,
            MetadataJson = json
        });
    }

    // =========================================================================
    // 1. RECEIVE SIGNED DEBT (marks signed bill Released once fully paid)
    // =========================================================================
    [HttpPost("controls/{unit:guid}/signed-bills/{orderId:guid}/receive")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> ReceiveSignedBill(Guid unit, Guid orderId, ReceiveSignedBillRequest input, CancellationToken ct)
    {
        await Staff(unit);
        if (input.AmountTzs <= 0 || decimal.Round(input.AmountTzs, 2) != input.AmountTzs)
            return BadRequest(new { error = "Enter a valid positive amount." });
        var method = string.IsNullOrWhiteSpace(input.PaymentMethod) ? "Cash" : input.PaymentMethod.Trim();

        await ConfirmAsync(unit, input.Pin, "BAR_RECEIVE_SIGNED_BILL", orderId, CashierAndManagerRoles);

        var order = await _db.BarOrders.SingleOrDefaultAsync(o => o.Id == orderId && o.BusinessUnitId == unit, ct);
        if (order == null) return NotFound(new { error = "Signed bill order not found." });

        var reqKey = $"signed-pay-{(input.RequestId ?? Guid.NewGuid()):N}";
        await _mediator.Send(new RecordBarOrderPaymentCommand(
            order.Id, input.AmountTzs, method, input.ReferenceCode?.Trim(), GetCurrentUserId(), reqKey), ct);

        await ((DbContext)_db).Entry(order).ReloadAsync(ct);
        var key = "signed-bill-" + orderId;
        var row = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == key, ct);
        bool released = false;
        if (row != null && order.PaymentStatus == BarPaymentStatus.Paid)
        {
            var existing = JsonSerializer.Deserialize<SignedBillEntry>(row.Value);
            if (existing != null && !existing.Released)
            {
                row.Value = JsonSerializer.Serialize(existing with { Released = true, ReleasedBy = GetCurrentUserId(), ReleasedAt = DateTime.UtcNow });
                row.UpdatedAt = DateTime.UtcNow;
                row.UpdatedByUserId = GetCurrentUserId();
                released = true;
            }
        }

        await AppendBarAuditAsync(unit, "SIGNED_BILL_PAYMENT", "BarOrder", orderId.ToString(),
            new { orderNumber = order.ReceiptNumber ?? order.OrderNumber, input.AmountTzs, method, input.ReferenceCode, released }, ct);
        await _db.SaveChangesAsync(ct);

        return Ok(new { success = true, orderId, paymentStatus = order.PaymentStatus.ToString(), released, balanceDueTzs = Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs) });
    }

    // =========================================================================
    // 2. ORDER / ITEM DISCOUNT
    // =========================================================================
    [HttpPost("orders/{orderId:guid}/discount")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> ApplyOrderDiscount(Guid orderId, OrderDiscountRequest input, CancellationToken ct)
    {
        var order = await _db.BarOrders.Include(o => o.Items).SingleOrDefaultAsync(o => o.Id == orderId, ct);
        if (order == null) return NotFound(new { error = "Order not found." });
        var unit = order.BusinessUnitId;
        await Staff(unit);
        if (order.Status != BarOrderStatus.Open || order.PaymentStatus == BarPaymentStatus.Paid)
            return Conflict(new { error = "Cannot discount a closed or fully paid order." });
        if (string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Length > 300)
            return BadRequest(new { error = "Discount reason is required." });

        if (!CashierManager(await Staff(unit))) return Forbid();
        await ConfirmAsync(unit, input.Pin, "BAR_ORDER_DISCOUNT", orderId, UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations);

        decimal baseAmount = order.TotalAmountTzs;
        if (input.ItemId.HasValue)
        {
            var item = order.Items.FirstOrDefault(i => i.Id == input.ItemId.Value && !i.IsVoided);
            if (item == null) return NotFound(new { error = "Order item not found." });
            baseAmount = item.LineTotalTzs;
        }

        decimal computed;
        if (input.Percent.HasValue)
        {
            if (input.Percent.Value <= 0 || input.Percent.Value > 100)
                return BadRequest(new { error = "Percent must be between 1 and 100." });
            computed = Math.Round(baseAmount * (input.Percent.Value / 100m), 2);
        }
        else if (input.AmountTzs.HasValue)
        {
            if (input.AmountTzs.Value <= 0)
                return BadRequest(new { error = "Discount amount must be positive." });
            computed = Math.Round(input.AmountTzs.Value, 2);
        }
        else
        {
            return BadRequest(new { error = "Provide either Percent or AmountTzs." });
        }

        var maxAllowed = Math.Max(0m, order.TotalAmountTzs - order.PaidAmountTzs);
        var nextDiscount = input.ItemId.HasValue
            ? Math.Min(maxAllowed, order.DiscountTzs + computed)
            : Math.Min(maxAllowed, computed);

        order.DiscountTzs = nextDiscount;
        order.UpdatedAt = DateTime.UtcNow;
        if (order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs <= 0m)
        {
            order.PaymentStatus = BarPaymentStatus.Paid;
            order.Status = BarOrderStatus.Completed;
        }

        await AppendBarAuditAsync(unit, "ORDER_DISCOUNT", "BarOrder", order.Id.ToString(),
            new { orderNumber = order.ReceiptNumber ?? order.OrderNumber, input.ItemId, input.Percent, appliedDiscountTzs = computed, totalDiscountTzs = nextDiscount, input.Reason }, ct);
        await _db.SaveChangesAsync(ct);

        return Ok(new
        {
            success = true,
            orderId = order.Id,
            discountTzs = order.DiscountTzs,
            balanceDueTzs = Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs)
        });
    }

    // =========================================================================
    // 3. CUSTOMER PREPAIDS / WALLET
    // =========================================================================
    [HttpGet("prepaids/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> GetPrepaids(Guid unit, CancellationToken ct)
    {
        await Staff(unit);
        var accountRows = await _db.SystemSettings.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit && s.Category == "BarPrepaidAccount")
            .ToListAsync(ct);
        var accounts = accountRows
            .Select(r => JsonSerializer.Deserialize<PrepaidAccountModel>(r.Value))
            .Where(a => a != null)
            .OrderByDescending(a => a!.UpdatedAtUtc)
            .ToList();

        var ledgerRows = await _db.SystemSettings.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit && s.Category == "BarPrepaidLedger")
            .OrderByDescending(s => s.UpdatedAt)
            .Take(200)
            .ToListAsync(ct);
        var ledger = ledgerRows
            .Select(r => JsonSerializer.Deserialize<PrepaidLedgerModel>(r.Value))
            .Where(l => l != null)
            .OrderByDescending(l => l!.CreatedAtUtc)
            .ToList();

        return Ok(new { accounts, ledger });
    }

    [HttpPost("prepaids/{unit:guid}/customer")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> CreatePrepaidCustomer(Guid unit, CreatePrepaidCustomerRequest input, CancellationToken ct)
    {
        var actor = await Staff(unit);
        if (string.IsNullOrWhiteSpace(input.FullName) || input.FullName.Trim().Length < 2)
            return BadRequest(new { error = "Customer name is required." });
        if (input.InitialDepositTzs < 0)
            return BadRequest(new { error = "Initial deposit cannot be negative." });
        if (input.InitialDepositTzs > 0)
            await ConfirmAsync(unit, input.Pin, "BAR_PREPAID_DEPOSIT", unit, CashierAndManagerRoles);

        var now = DateTime.UtcNow;
        var account = new PrepaidAccountModel(
            Guid.NewGuid(),
            input.FullName.Trim(),
            string.IsNullOrWhiteSpace(input.PhoneNumber) ? null : input.PhoneNumber.Trim(),
            Math.Round(input.InitialDepositTzs, 2),
            now,
            now);

        _db.SystemSettings.Add(new SystemSetting
        {
            BusinessUnitId = unit,
            Category = "BarPrepaidAccount",
            Key = "prepaid-acct-" + account.Id.ToString("N"),
            Value = JsonSerializer.Serialize(account),
            UpdatedAt = now,
            UpdatedByUserId = actor.Id
        });

        if (input.InitialDepositTzs > 0)
        {
            var entry = new PrepaidLedgerModel(
                Guid.NewGuid(), account.Id, account.FullName, "Deposit",
                string.IsNullOrWhiteSpace(input.PaymentMethod) ? "Cash" : input.PaymentMethod.Trim(),
                account.BalanceTzs, account.BalanceTzs, input.Memo?.Trim() ?? "Opening prepaid deposit",
                null, actor.FullName, now);
            _db.SystemSettings.Add(new SystemSetting
            {
                BusinessUnitId = unit,
                Category = "BarPrepaidLedger",
                Key = "prepaid-led-" + now.Ticks + "-" + entry.Id.ToString("N")[..8],
                Value = JsonSerializer.Serialize(entry),
                UpdatedAt = now,
                UpdatedByUserId = actor.Id
            });
        }

        await AppendBarAuditAsync(unit, "PREPAID_CUSTOMER_CREATED", "BarPrepaid", account.Id.ToString(),
            new { account.FullName, account.PhoneNumber, account.BalanceTzs }, ct);
        await _db.SaveChangesAsync(ct);

        return Ok(new { success = true, account });
    }

    [HttpPost("prepaids/{unit:guid}/transaction")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> PostPrepaidTransaction(Guid unit, PrepaidTransactionRequest input, CancellationToken ct)
    {
        var actor = await Staff(unit);
        if (input.AmountTzs <= 0 || decimal.Round(input.AmountTzs, 2) != input.AmountTzs)
            return BadRequest(new { error = "Amount must be a positive number." });
        var txType = input.Type?.Trim() ?? "";
        if (txType is not ("Deposit" or "Refund" or "ApplyToOrder"))
            return BadRequest(new { error = "Type must be Deposit, Refund, or ApplyToOrder." });

        await ConfirmAsync(unit, input.Pin, "BAR_PREPAID_" + txType.ToUpperInvariant(), input.AccountId, CashierAndManagerRoles);

        var db = (DbContext)_db;
        await using var tx = await db.Database.BeginTransactionAsync(ct);
        var acctKey = "prepaid-acct-" + input.AccountId.ToString("N");
        var acctRow = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Category == "BarPrepaidAccount" && s.Key == acctKey, ct);
        if (acctRow == null || JsonSerializer.Deserialize<PrepaidAccountModel>(acctRow.Value) is not { } account)
            return NotFound(new { error = "Prepaid account not found." });

        var delta = txType == "Deposit" ? input.AmountTzs : -input.AmountTzs;
        var nextBalance = account.BalanceTzs + delta;
        if (nextBalance < 0)
            return Conflict(new { error = $"Insufficient prepaid balance ({account.BalanceTzs:N0} TZS available)." });

        if (txType == "ApplyToOrder")
        {
            if (!input.OrderId.HasValue)
                return BadRequest(new { error = "OrderId is required when applying prepaid funds to a bill." });
            await _mediator.Send(new RecordBarOrderPaymentCommand(
                input.OrderId.Value, input.AmountTzs, "Prepaid", acctKey[..Math.Min(acctKey.Length, 20)],
                actor.Id, "prepaid-ord-" + Guid.NewGuid().ToString("N"), PrepaidAccountId: input.AccountId), ct);
        }

        var now = DateTime.UtcNow;
        var updated = account with { BalanceTzs = nextBalance, UpdatedAtUtc = now };
        acctRow.Value = JsonSerializer.Serialize(updated);
        acctRow.UpdatedAt = now;
        acctRow.UpdatedByUserId = actor.Id;

        var method = string.IsNullOrWhiteSpace(input.PaymentMethod) ? (txType == "ApplyToOrder" ? "Prepaid" : "Cash") : input.PaymentMethod.Trim();
        var ledgerEntry = new PrepaidLedgerModel(
            Guid.NewGuid(), account.Id, account.FullName, txType, method,
            input.AmountTzs, nextBalance, input.Memo?.Trim(), input.OrderId, actor.FullName, now);
        _db.SystemSettings.Add(new SystemSetting
        {
            BusinessUnitId = unit,
            Category = "BarPrepaidLedger",
            Key = "prepaid-led-" + now.Ticks + "-" + ledgerEntry.Id.ToString("N")[..8],
            Value = JsonSerializer.Serialize(ledgerEntry),
            UpdatedAt = now,
            UpdatedByUserId = actor.Id
        });

        await AppendBarAuditAsync(unit, "PREPAID_" + txType.ToUpperInvariant(), "BarPrepaid", account.Id.ToString(),
            new { account.FullName, txType, input.AmountTzs, method, nextBalance, input.OrderId, input.Memo }, ct);
        await _db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);

        return Ok(new { success = true, account = updated, ledgerEntry });
    }

    // =========================================================================
    // 4. SALES SWAP (Atomic exchange of wrongly punched order items)
    // =========================================================================
    [HttpGet("stock-sheet/sales-swap-candidates")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> SalesSwapCandidates(
        [FromQuery] Guid businessUnitId,
        [FromQuery] Guid? stationId,
        [FromQuery] DateTime? fromUtc,
        [FromQuery] DateTime? toUtc,
        [FromQuery] Guid? fromProductId,
        CancellationToken ct)
    {
        var unit = await ScopeAsync(businessUnitId);
        var end = toUtc.HasValue ? DateTime.SpecifyKind(toUtc.Value, DateTimeKind.Utc) : DateTime.UtcNow.AddMinutes(5);
        var start = fromUtc.HasValue ? DateTime.SpecifyKind(fromUtc.Value, DateTimeKind.Utc) : end.AddHours(-24);

        var query = from item in _db.BarOrderItems.AsNoTracking()
                    join order in _db.BarOrders.AsNoTracking() on item.BarOrderId equals order.Id
                    where order.BusinessUnitId == unit
                          && order.Status != BarOrderStatus.Voided
                          && !item.IsVoided
                          && item.BarProductId != null
                          && order.CreatedAt >= start
                          && order.CreatedAt <= end
                    select new { item, order };

        if (stationId.HasValue)
            query = query.Where(x => x.item.BarStationId == stationId.Value);
        if (fromProductId.HasValue)
            query = query.Where(x => x.item.BarProductId == fromProductId.Value);

        var rows = await query
            .OrderByDescending(x => x.order.CreatedAt)
            .Take(200)
            .Select(x => new
            {
                orderItemId = x.item.Id,
                orderId = x.order.Id,
                orderNumber = x.order.ReceiptNumber ?? x.order.OrderNumber,
                tableLabel = x.order.TableOrTabLabel ?? "",
                waiterName = x.order.WaiterName ?? "",
                stationId = x.item.BarStationId,
                productId = x.item.BarProductId,
                itemName = x.item.ItemName,
                quantity = x.item.Quantity,
                unitPriceTzs = x.item.UnitPriceTzs,
                lineTotalTzs = x.item.LineTotalTzs,
                createdAtUtc = x.order.CreatedAt
            })
            .ToListAsync(ct);

        object[] smartMatches = [];
        if (fromProductId.HasValue)
        {
            var src = await _db.BarProducts.AsNoTracking()
                .SingleOrDefaultAsync(p => p.Id == fromProductId.Value && p.BusinessUnitId == unit, ct);
            if (src != null)
            {
                smartMatches = (await _db.BarProducts.AsNoTracking()
                    .Where(p => p.BusinessUnitId == unit && !p.IsDeleted && p.Id != src.Id && p.IsActive &&
                                (p.Category == src.Category || (p.PriceTzs >= src.PriceTzs * 0.7m && p.PriceTzs <= src.PriceTzs * 1.3m)))
                    .OrderBy(p => Math.Abs(p.PriceTzs - src.PriceTzs))
                    .Take(10)
                    .Select(p => new { p.Id, p.Code, p.Name, p.Category, p.PriceTzs, p.FrontBarUnits })
                    .ToListAsync(ct))
                    .Cast<object>().ToArray();
            }
        }

        return Ok(new { items = rows, smartMatches });
    }

    [HttpPost("stock-sheet/sales-swap")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> ExecuteSalesSwap(SalesSwapRequest request, CancellationToken ct)
    {
        var unit = await ScopeAsync(request.BusinessUnitId) ?? request.BusinessUnitId;
        if (request.OrderItemIds == null || request.OrderItemIds.Count == 0)
            return BadRequest(new { error = "Select at least one sale line to swap." });
        if (request.FromProductId == request.ToProductId)
            return BadRequest(new { error = "Choose two different products to exchange." });
        if (string.IsNullOrWhiteSpace(request.Reason))
            return BadRequest(new { error = "Audit reason is required." });

        await ConfirmAsync(unit, request.Pin, "BAR_SALES_SWAP", request.ToProductId, StockAndManagerRoles);
        var actor = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == GetCurrentUserId(), ct);

        await using var tx = await ((DbContext)_db).Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var fromProd = await _db.BarProducts.SingleOrDefaultAsync(p => p.Id == request.FromProductId && p.BusinessUnitId == unit && !p.IsDeleted, ct);
        var toProd = await _db.BarProducts.SingleOrDefaultAsync(p => p.Id == request.ToProductId && p.BusinessUnitId == unit && !p.IsDeleted, ct);
        if (fromProd == null || toProd == null)
            return NotFound(new { error = "One or both selected products were not found." });

        var items = await _db.BarOrderItems.Include(i => i.BarOrder)
            .Where(i => request.OrderItemIds.Contains(i.Id) && !i.IsVoided && i.BarProductId == fromProd.Id &&
                        i.BarOrder != null && i.BarOrder.BusinessUnitId == unit && i.BarOrder.Status != BarOrderStatus.Voided)
            .ToListAsync(ct);

        if (items.Count != request.OrderItemIds.Distinct().Count())
            return Conflict(new { error = "Some selected sales changed or do not match the source product. Refresh and try again." });

        var now = DateTime.UtcNow;
        var swapRef = $"SWP-{now:yyyyMMddHHmmss}";
        int totalQty = 0;

        foreach (var item in items)
        {
            item.BarProductId = toProd.Id;
            item.ItemName = toProd.Name;
            item.AmendmentReason = $"Swap from {fromProd.Name}: {request.Reason.Trim()}";
            item.AmendmentApprovedByUserId = actor.Id;
            item.AmendedAtUtc = now;
            item.AmendmentDisposition = "SalesSwap";
            totalQty += item.Quantity;

            if (item.BarStationId.HasValue)
            {
                var stId = request.StationId ?? item.BarStationId.Value;
                var fromBal = await _db.StationStockBalances.FirstOrDefaultAsync(b => b.BusinessUnitId == unit && b.BarStationId == stId && b.BarProductId == fromProd.Id, ct);
                if (fromBal != null) { fromBal.SealedUnits += item.Quantity; fromBal.UpdatedAt = now; }

                var toBal = await _db.StationStockBalances.FirstOrDefaultAsync(b => b.BusinessUnitId == unit && b.BarStationId == stId && b.BarProductId == toProd.Id, ct);
                if (toBal == null)
                {
                    toBal = new StationStockBalance { BusinessUnitId = unit, BarStationId = stId, BarProductId = toProd.Id, SealedUnits = -item.Quantity, MinReorderPoint = toProd.MinReorderPoint, UpdatedAt = now };
                    _db.StationStockBalances.Add(toBal);
                }
                else
                {
                    toBal.SealedUnits -= item.Quantity;
                    toBal.UpdatedAt = now;
                }
            }
        }

        if (fromProd.TrackingMode != BarProductTrackingMode.PortionOrService)
        {
            fromProd.FrontBarUnits += totalQty;
            fromProd.UpdatedAt = now;
        }
        if (toProd.TrackingMode != BarProductTrackingMode.PortionOrService)
        {
            toProd.FrontBarUnits -= totalQty;
            toProd.UpdatedAt = now;
        }

        _db.BarStockMovements.Add(new BarStockMovement
        {
            BusinessUnitId = unit, BarProductId = fromProd.Id, LocationId = fromProd.LocationId,
            MovementType = BarStockMovementType.BlindAuditVariance, DeltaFrontBarUnits = totalQty,
            BalanceMainStoreAfter = fromProd.MainStoreUnits, BalanceFrontBarAfter = fromProd.FrontBarUnits, BalanceOpenMlAfter = fromProd.FrontBarOpenMl,
            UnitCostTzs = fromProd.CostPriceTzs, PerformedByUserId = actor.Id, ReferenceCode = swapRef,
            Notes = $"Sales Swap IN (+{totalQty} restored, moved to {toProd.Name}): {request.Reason.Trim()}", CreatedAt = now
        });
        _db.BarStockMovements.Add(new BarStockMovement
        {
            BusinessUnitId = unit, BarProductId = toProd.Id, LocationId = toProd.LocationId,
            MovementType = BarStockMovementType.BlindAuditVariance, DeltaFrontBarUnits = -totalQty,
            BalanceMainStoreAfter = toProd.MainStoreUnits, BalanceFrontBarAfter = toProd.FrontBarUnits, BalanceOpenMlAfter = toProd.FrontBarOpenMl,
            UnitCostTzs = toProd.CostPriceTzs, PerformedByUserId = actor.Id, ReferenceCode = swapRef,
            Notes = $"Sales Swap OUT (-{totalQty} deducted, moved from {fromProd.Name}): {request.Reason.Trim()}", CreatedAt = now
        });

        await AppendBarAuditAsync(unit, "SALES_SWAP", "BarStock", swapRef,
            new { fromProduct = fromProd.Name, toProduct = toProd.Name, totalQty, lineCount = items.Count, request.Reason }, ct);
        await _db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);

        return Ok(new { success = true, reference = swapRef, swappedLines = items.Count, totalQuantity = totalQty });
    }

    // =========================================================================
    // 5. CASHIER SHIFT RECONCILIATION & OFFICIAL CLOSE SHIFT
    // =========================================================================
    [HttpGet("controls/{unit:guid}/shift-reconciliation")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> ShiftReconciliation(Guid unit, [FromQuery] DateTime? fromUtc, [FromQuery] DateTime? toUtc, CancellationToken ct)
    {
        await Staff(unit);
        var defaultStart = DateTime.UtcNow.AddHours(3).Date.AddHours(-3);
        var start = fromUtc.HasValue ? DateTime.SpecifyKind(fromUtc.Value, DateTimeKind.Utc) : defaultStart;
        var end = toUtc.HasValue ? DateTime.SpecifyKind(toUtc.Value, DateTimeKind.Utc) : DateTime.UtcNow.AddMinutes(1);

        var payments = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => p.BusinessUnitId == unit && !p.IsReversed && p.PaidAt >= start && p.PaidAt <= end)
            .ToListAsync(ct);
        decimal cash = payments.Where(p => p.PaymentMethod.Equals("Cash", StringComparison.OrdinalIgnoreCase)).Sum(p => p.AmountTzs);
        decimal mpesa = payments.Where(p => !p.PaymentMethod.Equals("Cash", StringComparison.OrdinalIgnoreCase) && !p.PaymentMethod.Equals("Card", StringComparison.OrdinalIgnoreCase) && !p.PaymentMethod.Equals("Prepaid", StringComparison.OrdinalIgnoreCase)).Sum(p => p.AmountTzs);
        decimal card = payments.Where(p => p.PaymentMethod.Equals("Card", StringComparison.OrdinalIgnoreCase)).Sum(p => p.AmountTzs);
        decimal prepaid = payments.Where(p => p.PaymentMethod.Equals("Prepaid", StringComparison.OrdinalIgnoreCase)).Sum(p => p.AmountTzs);

        var orders = await _db.BarOrders.AsNoTracking().Include(o => o.Items)
            .Where(o => o.BusinessUnitId == unit && o.CreatedAt >= start && o.CreatedAt <= end)
            .ToListAsync(ct);
        var signedMap = await SignedBills(unit, ct);
        var openSignedIds = signedMap.Keys.ToHashSet();
        var openSignedOrders = await _db.BarOrders.AsNoTracking()
            .Where(o => o.BusinessUnitId == unit && openSignedIds.Contains(o.Id) && o.PaymentStatus != BarPaymentStatus.Paid && o.Status != BarOrderStatus.Voided)
            .ToListAsync(ct);
        decimal signedOutstanding = openSignedOrders.Sum(o => Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs));

        var byAttendant = orders.Where(o => o.Status != BarOrderStatus.Voided)
            .GroupBy(o => new { o.WaiterUserId, Name = string.IsNullOrWhiteSpace(o.WaiterName) ? "Unassigned" : o.WaiterName })
            .Select(g => new
            {
                waiterId = g.Key.WaiterUserId,
                name = g.Key.Name,
                orders = g.Count(),
                totalTzs = g.Sum(o => Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs)),
                paidTzs = g.Sum(o => o.PaidAmountTzs),
                pendingTzs = g.Sum(o => Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs - o.PaidAmountTzs)),
                closedCount = g.Count(o => o.PaymentStatus == BarPaymentStatus.Paid),
                pendingCount = g.Count(o => o.PaymentStatus != BarPaymentStatus.Paid)
            })
            .OrderByDescending(x => x.totalTzs)
            .ToList();

        var lastClose = await _db.SystemSettings.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit && s.Category == "BarCashierShiftClose")
            .OrderByDescending(s => s.UpdatedAt)
            .Select(s => s.Value)
            .FirstOrDefaultAsync(ct);

        return Ok(new
        {
            fromUtc = start,
            toUtc = end,
            cashCollectedTzs = cash,
            mpesaCollectedTzs = mpesa,
            cardCollectedTzs = card,
            prepaidAppliedTzs = prepaid,
            signedBillsTzs = signedOutstanding,
            totalCollectedTzs = cash + mpesa + card + prepaid,
            pendingBillsCount = await _db.BarOrders.AsNoTracking().CountAsync(o => o.BusinessUnitId == unit && o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid, ct),
            closedBillsCount = orders.Count(o => o.Status != BarOrderStatus.Voided && o.PaymentStatus == BarPaymentStatus.Paid),
            voidedCount = orders.Count(o => o.Status == BarOrderStatus.Voided),
            byAttendant,
            lastCloseJson = lastClose
        });
    }

    [HttpPost("controls/{unit:guid}/close-cashier-shift")]
    [HasPermission(Permissions.BarOrderCreate)]
    public async Task<IActionResult> CloseCashierShift(Guid unit, CloseCashierShiftRequest input, CancellationToken ct)
    {
        var actor = await Staff(unit);
        if (input.PhysicalCashTzs < 0 || input.CashExpensesTzs < 0)
            return BadRequest(new { error = "Cash amounts cannot be negative." });
        await ConfirmAsync(unit, input.Pin, "BAR_CLOSE_CASHIER_SHIFT", unit, CashierAndManagerRoles);

        var start = DateTime.UtcNow.AddHours(3).Date.AddHours(-3);
        var now = DateTime.UtcNow;
        var payments = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => p.BusinessUnitId == unit && !p.IsReversed && p.PaidAt >= start && p.PaidAt <= now)
            .ToListAsync(ct);
        decimal cash = payments.Where(p => p.PaymentMethod.Equals("Cash", StringComparison.OrdinalIgnoreCase)).Sum(p => p.AmountTzs);
        decimal mpesa = payments.Where(p => !p.PaymentMethod.Equals("Cash", StringComparison.OrdinalIgnoreCase) && !p.PaymentMethod.Equals("Card", StringComparison.OrdinalIgnoreCase)).Sum(p => p.AmountTzs);
        decimal expectedCash = cash - input.CashExpensesTzs;
        decimal variance = input.PhysicalCashTzs - expectedCash;

        var report = new
        {
            id = Guid.NewGuid(),
            closedAtUtc = now,
            closedByUserId = actor.Id,
            closedByName = actor.FullName,
            cashCollectedTzs = cash,
            mpesaCollectedTzs = mpesa,
            cashExpensesTzs = input.CashExpensesTzs,
            expectedCashTzs = expectedCash,
            physicalCashTzs = input.PhysicalCashTzs,
            varianceTzs = variance,
            notes = input.Notes?.Trim()
        };

        _db.SystemSettings.Add(new SystemSetting
        {
            BusinessUnitId = unit,
            Category = "BarCashierShiftClose",
            Key = $"cashier-close-{now:yyyyMMddHHmmss}",
            Value = JsonSerializer.Serialize(report),
            UpdatedAt = now,
            UpdatedByUserId = actor.Id
        });

        await AppendBarAuditAsync(unit, "CASHIER_SHIFT_CLOSED", "BarShift", report.id.ToString(), report, ct);
        await _db.SaveChangesAsync(ct);

        return Ok(new { success = true, zReport = report });
    }

    // =========================================================================
    // 6. MANAGEMENT REPORTS CENTER (All 5 Tabs)
    // =========================================================================
    [HttpGet("reports-center/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> ReportsCenter(
        Guid unit,
        [FromQuery] DateTime? fromUtc,
        [FromQuery] DateTime? toUtc,
        [FromQuery] Guid? stationId,
        CancellationToken ct)
    {
        await Staff(unit);
        var defaultStart = DateTime.UtcNow.AddHours(3).Date.AddHours(-3);
        var start = fromUtc.HasValue ? DateTime.SpecifyKind(fromUtc.Value, DateTimeKind.Utc) : defaultStart;
        var end = toUtc.HasValue ? DateTime.SpecifyKind(toUtc.Value, DateTimeKind.Utc) : DateTime.UtcNow.AddMinutes(5);
        if (end <= start) end = start.AddDays(1);

        var products = await _db.BarProducts.AsNoTracking()
            .Where(p => p.BusinessUnitId == unit && !p.IsDeleted)
            .ToDictionaryAsync(p => p.Id, ct);
        var stations = await _db.BarStations.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit)
            .ToDictionaryAsync(s => s.Id, s => s.Name, ct);

        // Tab 1: Sales & Item Profit
        var orderItemsQuery = from item in _db.BarOrderItems.AsNoTracking()
                              join order in _db.BarOrders.AsNoTracking() on item.BarOrderId equals order.Id
                              where order.BusinessUnitId == unit
                                    && order.CreatedAt >= start && order.CreatedAt <= end
                                    && order.Status != BarOrderStatus.Voided
                                    && !item.IsVoided
                              select new { item, order };
        if (stationId.HasValue)
            orderItemsQuery = orderItemsQuery.Where(x => x.item.BarStationId == stationId.Value);

        var soldLines = await orderItemsQuery.ToListAsync(ct);
        var itemProfit = soldLines
            .GroupBy(x => new { x.item.BarProductId, x.item.ItemName, x.item.BarStationId })
            .Select(g =>
            {
                var prod = g.Key.BarProductId.HasValue && products.TryGetValue(g.Key.BarProductId.Value, out var p) ? p : null;
                var qty = g.Sum(x => x.item.Quantity);
                var sales = g.Sum(x => x.item.LineTotalTzs);
                var unitCost = prod?.CostPriceTzs ?? 0m;
                var cogs = unitCost * qty;
                var profit = sales - cogs;
                var margin = sales > 0 ? Math.Round((profit / sales) * 100m, 1) : 0m;
                return new
                {
                    productId = g.Key.BarProductId,
                    code = prod?.Code ?? "",
                    name = g.Key.ItemName,
                    outlet = g.Key.BarStationId.HasValue && stations.TryGetValue(g.Key.BarStationId.Value, out var sn) ? sn : "Counter",
                    qty,
                    unitPriceTzs = qty > 0 ? Math.Round(sales / qty, 2) : 0m,
                    totalSalesTzs = sales,
                    unitCostTzs = unitCost,
                    cogsTzs = cogs,
                    grossProfitTzs = profit,
                    marginPercent = margin
                };
            })
            .OrderByDescending(x => x.totalSalesTzs)
            .ToList();

        var totalTurnover = itemProfit.Sum(x => x.totalSalesTzs);
        var totalCogs = itemProfit.Sum(x => x.cogsTzs);
        var grossProfit = totalTurnover - totalCogs;
        var marginPct = totalTurnover > 0 ? Math.Round((grossProfit / totalTurnover) * 100m, 1) : 0m;

        var periodOrders = await _db.BarOrders.AsNoTracking()
            .Where(o => o.BusinessUnitId == unit && o.CreatedAt >= start && o.CreatedAt <= end)
            .ToListAsync(ct);

        var byAttendant = periodOrders.Where(o => o.Status != BarOrderStatus.Voided)
            .GroupBy(o => string.IsNullOrWhiteSpace(o.WaiterName) ? "Unassigned" : o.WaiterName)
            .Select(g => new { name = g.Key, orders = g.Count(), salesTzs = g.Sum(o => Math.Max(0m, o.TotalAmountTzs - o.DiscountTzs)) })
            .OrderByDescending(x => x.salesTzs)
            .ToList();

        var paymentMix = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => p.BusinessUnitId == unit && !p.IsReversed && p.PaidAt >= start && p.PaidAt <= end)
            .GroupBy(p => p.PaymentMethod)
            .Select(g => new { method = g.Key, amountTzs = g.Sum(p => p.AmountTzs), count = g.Count() })
            .OrderByDescending(x => x.amountTzs)
            .ToListAsync(ct);

        // Tab 2: Purchases (GRN) & Suppliers
        var grnList = await _db.BarGrnReceipts.AsNoTracking()
            .Where(g => g.BusinessUnitId == unit && g.CreatedAt >= start && g.CreatedAt <= end)
            .OrderByDescending(g => g.CreatedAt)
            .Take(200)
            .Select(g => new
            {
                g.Id,
                g.GrnNumber,
                g.SupplierName,
                invoiceRef = g.SupplierInvoiceRef ?? "",
                productName = g.BarProduct != null ? g.BarProduct.Name : "",
                g.TotalUnits,
                g.UnitCostTzs,
                g.TotalCostTzs,
                status = g.Status.ToString(),
                submittedBy = g.SubmittedByName,
                approvedBy = g.ApprovedByName ?? "",
                createdAtUtc = g.CreatedAt
            })
            .ToListAsync(ct);

        // Tab 3: Transfers & Stock Value
        var transferList = await _db.BarRestockTransfers.AsNoTracking()
            .Where(t => t.BusinessUnitId == unit && t.CreatedAt >= start && t.CreatedAt <= end)
            .OrderByDescending(t => t.CreatedAt)
            .Take(200)
            .Select(t => new
            {
                t.Id,
                t.TransferCode,
                stationName = t.BarStation != null ? t.BarStation.Name : "",
                productName = t.BarProduct != null ? t.BarProduct.Name : "",
                t.RequestedUnits,
                t.IssuedUnits,
                unitCostTzs = t.BarProduct != null ? t.BarProduct.CostPriceTzs : 0m,
                totalValueTzs = (t.BarProduct != null ? t.BarProduct.CostPriceTzs : 0m) * (t.IssuedUnits > 0 ? t.IssuedUnits : t.RequestedUnits),
                status = t.Status.ToString(),
                requestedBy = t.RequestedByName,
                dispatchedBy = t.DispatchedByName ?? "",
                createdAtUtc = t.CreatedAt
            })
            .ToListAsync(ct);

        decimal mainStoreValue = products.Values.Sum(p => p.MainStoreUnits * p.CostPriceTzs);
        var stationBals = await _db.StationStockBalances.AsNoTracking()
            .Where(b => b.BusinessUnitId == unit)
            .ToListAsync(ct);
        var stationValues = stationBals
            .GroupBy(b => b.BarStationId)
            .Select(g => new
            {
                stationId = g.Key,
                stationName = stations.TryGetValue(g.Key, out var sn) ? sn : "Counter",
                units = g.Sum(x => x.SealedUnits),
                valueTzs = g.Sum(x => x.SealedUnits * (products.TryGetValue(x.BarProductId, out var p) ? p.CostPriceTzs : 0m))
            })
            .OrderByDescending(x => x.valueTzs)
            .ToList();
        decimal counterValue = stationValues.Sum(x => x.valueTzs);

        // Tab 4: Spoilages & Cancellations
        var spoilages = await _db.BarBreakageRecords.AsNoTracking()
            .Where(b => b.BusinessUnitId == unit && b.CreatedAt >= start && b.CreatedAt <= end)
            .OrderByDescending(b => b.CreatedAt)
            .Take(200)
            .Select(b => new
            {
                b.Id,
                b.BreakageCode,
                stationName = b.BarStation != null ? b.BarStation.Name : "",
                productName = b.BarProduct != null ? b.BarProduct.Name : "",
                b.Quantity,
                b.CostImpactTzs,
                b.Reason,
                status = b.Status.ToString(),
                reportedBy = b.ReportedByName,
                approvedBy = b.ApprovedByName ?? "",
                createdAtUtc = b.CreatedAt
            })
            .ToListAsync(ct);

        var voidedItems = await (from item in _db.BarOrderItems.AsNoTracking()
                                 join order in _db.BarOrders.AsNoTracking() on item.BarOrderId equals order.Id
                                 where order.BusinessUnitId == unit && (item.IsVoided || order.Status == BarOrderStatus.Voided) &&
                                       order.CreatedAt >= start && order.CreatedAt <= end
                                 orderby order.UpdatedAt descending
                                 select new
                                 {
                                     orderId = order.Id,
                                     orderNumber = order.ReceiptNumber ?? order.OrderNumber,
                                     itemName = item.ItemName,
                                     quantity = item.Quantity,
                                     amountTzs = item.LineTotalTzs,
                                     waiterName = order.WaiterName ?? "",
                                     reason = item.VoidReason ?? order.VoidReason ?? "",
                                     approvedById = item.VoidApprovedByUserId ?? order.ManagerOverrideUserId,
                                     timestampUtc = order.UpdatedAt
                                 })
            .Take(200)
            .ToListAsync(ct);

        // Tab 5: Signed Debts & Activity Log
        var signedRows = await _db.SystemSettings.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit && s.Category == "BarSignedBill")
            .ToListAsync(ct);
        var allUsers = await _db.Users.AsNoTracking()
            .Select(u => new { u.Id, u.FullName, u.EmployeeCode, role = u.Role.ToString() })
            .ToDictionaryAsync(u => u.Id, ct);
        var signedOrderIds = signedRows.Select(r => Guid.TryParse(r.Key.Replace("signed-bill-", ""), out var oid) ? oid : Guid.Empty)
            .Where(id => id != Guid.Empty).ToList();
        var signedOrders = await _db.BarOrders.AsNoTracking()
            .Where(o => o.BusinessUnitId == unit && signedOrderIds.Contains(o.Id))
            .ToDictionaryAsync(o => o.Id, ct);

        var signedDebts = signedRows
            .Select(r =>
            {
                if (!Guid.TryParse(r.Key.Replace("signed-bill-", ""), out var oid)) return null;
                var entry = JsonSerializer.Deserialize<SignedBillEntry>(r.Value);
                if (entry == null || !signedOrders.TryGetValue(oid, out var ord)) return null;
                allUsers.TryGetValue(entry.StaffId, out var signer);
                allUsers.TryGetValue(entry.SignedBy, out var approvedBy);
                var balance = Math.Max(0m, ord.TotalAmountTzs - ord.DiscountTzs - ord.PaidAmountTzs);
                return new
                {
                    orderId = oid,
                    orderNumber = ord.ReceiptNumber ?? ord.OrderNumber,
                    signerId = entry.StaffId,
                    signerName = signer?.FullName ?? "Unknown",
                    signerCode = signer?.EmployeeCode ?? "",
                    signerRole = signer?.role ?? "",
                    approvedByName = approvedBy?.FullName ?? "",
                    reason = entry.Reason,
                    totalTzs = ord.TotalAmountTzs - ord.DiscountTzs,
                    paidTzs = ord.PaidAmountTzs,
                    balanceTzs = balance,
                    released = entry.Released || balance <= 0m,
                    signedAtUtc = entry.SignedAt
                };
            })
            .Where(x => x != null)
            .OrderByDescending(x => x!.signedAtUtc)
            .ToList();

        var activityLog = await _db.SecurityAuditLogs.AsNoTracking()
            .Where(l => l.BusinessUnitId == unit && l.Timestamp >= start && l.Timestamp <= end)
            .OrderByDescending(l => l.Timestamp)
            .Take(200)
            .Select(l => new
            {
                l.Id,
                l.Timestamp,
                l.ActorName,
                l.ActorEmployeeCode,
                l.Action,
                l.Resource,
                l.ResourceId,
                l.IsSuccess,
                metadata = l.MetadataJson ?? ""
            })
            .ToListAsync(ct);

        return Ok(new
        {
            fromUtc = start,
            toUtc = end,
            salesAndProfit = new
            {
                kpis = new
                {
                    turnoverTzs = totalTurnover,
                    cogsTzs = totalCogs,
                    grossProfitTzs = grossProfit,
                    marginPercent = marginPct,
                    ordersCount = periodOrders.Count(o => o.Status != BarOrderStatus.Voided)
                },
                items = itemProfit,
                fastMoving = itemProfit.OrderByDescending(x => x.qty).Take(10).ToList(),
                byAttendant,
                paymentMix
            },
            purchasesGrn = new
            {
                kpis = new
                {
                    totalGrns = grnList.Count,
                    totalUnits = grnList.Sum(x => x.TotalUnits),
                    totalCostTzs = grnList.Sum(x => x.TotalCostTzs)
                },
                rows = grnList
            },
            transfersAndStock = new
            {
                kpis = new
                {
                    mainStoreValueTzs = mainStoreValue,
                    counterValueTzs = counterValue,
                    totalStockValueTzs = mainStoreValue + counterValue,
                    transferCount = transferList.Count
                },
                transfers = transferList,
                stationValues
            },
            spoilagesAndCancellations = new
            {
                kpis = new
                {
                    spoilageCount = spoilages.Count,
                    spoilageLossTzs = spoilages.Sum(x => x.CostImpactTzs),
                    voidCount = voidedItems.Count,
                    voidAmountTzs = voidedItems.Sum(x => x.amountTzs)
                },
                spoilages,
                cancellations = voidedItems
            },
            signedDebtsAndAudit = new
            {
                kpis = new
                {
                    openDebtsCount = signedDebts.Count(x => !x!.released),
                    openDebtsTzs = signedDebts.Where(x => !x!.released).Sum(x => x!.balanceTzs),
                    settledDebtsTzs = signedDebts.Where(x => x!.released).Sum(x => x!.totalTzs)
                },
                signedDebts,
                activityLog
            }
        });
    }
}
