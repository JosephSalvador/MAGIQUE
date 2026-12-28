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
    private const string ManagerWorkflowKey = "bar.manager-workflow.v1";

    private static bool IsOperationalManager(EmployeeUser actor) => actor.GetAllAssignedRoles().Any(r =>
        r is UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.GroupBarManager
            or UserRole.DirectorOfOperations or UserRole.SystemAdministrator);

    private static bool IsReadOnlyOwner(EmployeeUser actor) =>
        !IsOperationalManager(actor) && actor.GetAllAssignedRoles().Any(r =>
            r is UserRole.ManagingDirector or UserRole.ExecutiveOwner);

    private async Task<(SystemSetting Row, ManagerWorkflow State)> ManagerState(Guid unit, CancellationToken ct)
    {
        var row = await _db.SystemSettings.SingleOrDefaultAsync(
            s => s.BusinessUnitId == unit && s.Key == ManagerWorkflowKey, ct);
        return row == null
            ? (new SystemSetting { BusinessUnitId = unit, Category = "BarManagerWorkflow", Key = ManagerWorkflowKey, DataType = "Json" }, new())
            : (row, JsonSerializer.Deserialize<ManagerWorkflow>(row.Value)
                ?? throw new InvalidOperationException("Manager ledger cannot be read."));
    }

    private async Task ManagerSave(SystemSetting row, ManagerWorkflow state, EmployeeUser actor,
        string source, string action, Guid resource, string summary, CancellationToken ct, DateTime? occurredUtc = null)
    {
        state.Audit.Add(new(actor.Id, actor.FullName, source, action, resource, summary, occurredUtc ?? DateTime.UtcNow));
        row.Value = JsonSerializer.Serialize(state);
        row.UpdatedAt = DateTime.UtcNow;
        row.UpdatedByUserId = actor.Id;
        if (((DbContext)_db).Entry(row).State == EntityState.Detached) _db.SystemSettings.Add(row);
        await _db.SaveChangesAsync(ct);
    }

    public sealed record ManagerCommand(
        Guid RequestId,
        string Operation,
        string? Source = null,
        Guid? ResourceId = null,
        bool Approve = false,
        string? Decision = null,
        string? Pin = null,
        bool ChargeToStaffDebt = false,
        string? ActionType = null,
        Guid? OrderId = null,
        Guid? OrderItemId = null,
        decimal Amount = 0,
        string? NewTableLabel = null,
        Guid? StaffId = null,
        string? Method = null,
        string? Reference = null,
        string? Reason = null,
        int DurationMinutes = 60,
        string? StaffAction = null);

    [HttpPost("controls/{unit:guid}/manager/workspace")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> ManagerWorkspace(Guid unit, CancellationToken ct)
    {
        var actor = await Staff(unit);
        if (!IsOperationalManager(actor) && !IsReadOnlyOwner(actor)) return Forbid();
        return Ok(await BuildManagerWorkspace(unit, actor, ct));
    }

    private async Task<object> BuildManagerWorkspace(Guid unit, EmployeeUser actor, CancellationToken ct)
    {
        var (_, mgrState) = await ManagerState(unit, ct);
        var (_, cashierState) = await CashierState(unit, ct);
        var (_, storeState) = await StorekeeperState(unit, ct);
        var credits = await Credits(unit, ct);

        var bu = await _db.BusinessUnits.AsNoTracking().SingleOrDefaultAsync(b => b.Id == unit, ct);
        var stations = await _db.BarStations.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit && s.IsActive)
            .OrderBy(s => s.Code).ThenBy(s => s.Name).ToListAsync(ct);
        var products = await _db.BarProducts.AsNoTracking()
            .Where(p => p.BusinessUnitId == unit && p.IsActive && !p.IsDeleted)
            .OrderBy(p => p.Code).ThenBy(p => p.Name).ToListAsync(ct);
        var productMap = products.ToDictionary(p => p.Id);

        var stationBalances = await _db.StationStockBalances.AsNoTracking()
            .Where(b => b.BusinessUnitId == unit).ToListAsync(ct);
        var balMap = stationBalances.GroupBy(b => b.BarProductId)
            .ToDictionary(g => g.Key, g => g.ToDictionary(x => x.BarStationId.ToString(), x => x.SealedUnits));

        var since30Days = DateTime.UtcNow.AddDays(-30);
        var orders = await _db.BarOrders.AsNoTracking()
            .Where(o => o.BusinessUnitId == unit && (o.CreatedAt >= since30Days || o.Status == BarOrderStatus.Open))
            .OrderByDescending(o => o.CreatedAt)
            .Take(800)
            .ToListAsync(ct);
        var orderIds = orders.Select(o => o.Id).ToList();
        var orderItems = orderIds.Count == 0
            ? new List<BarOrderItem>()
            : await _db.BarOrderItems.AsNoTracking()
                .Where(i => orderIds.Contains(i.BarOrderId)).ToListAsync(ct);
        var itemsByOrder = orderItems.GroupBy(i => i.BarOrderId).ToDictionary(g => g.Key, g => g.ToList());

        var payments = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => p.BusinessUnitId == unit && !p.IsReversed && p.PaidAt >= since30Days)
            .OrderByDescending(p => p.PaidAt).Take(1500).ToListAsync(ct);

        var staffUsers = (await _db.Users.AsNoTracking().ToListAsync(ct))
            .Where(u => u.Scope == UserScope.Global || u.GetAllBusinessUnitIds().Contains(unit))
            .OrderBy(u => u.FullName).ToList();

        var movements = await _db.BarStockMovements.AsNoTracking()
            .Where(m => m.BusinessUnitId == unit)
            .OrderByDescending(m => m.CreatedAt).Take(800).ToListAsync(ct);

        // Unified Approval Inbox combining Waiter + Cashier + Storekeeper
        var unifiedApprovals = new List<object>();
        foreach (var wr in mgrState.WaiterRequests)
        {
            unifiedApprovals.Add(new
            {
                id = wr.Id,
                source = "Waiter",
                type = wr.Type,
                reference = wr.Reference,
                summary = $"{wr.OrderNumber} · {wr.Type}" + (wr.ItemName != null ? $" ({wr.ItemName})" : ""),
                amount = wr.AmountTzs,
                requestedBy = wr.RequestedBy,
                requestedByName = wr.RequestedByName,
                createdAt = wr.CreatedAt,
                status = wr.Status,
                reason = wr.Reason,
                decision = wr.Decision,
                decidedByName = wr.DecidedByName,
                decidedAt = wr.DecidedAt,
                orderId = wr.OrderId,
                newTableLabel = wr.NewTableLabel,
                newWaiterName = wr.NewWaiterName
            });
        }
        foreach (var cr in cashierState.Requests)
        {
            var sub = cr.SubmissionId.HasValue ? cashierState.Submissions.FirstOrDefault(s => s.Id == cr.SubmissionId) : null;
            var acc = cr.AccountId.HasValue ? cashierState.Accounts.FirstOrDefault(a => a.Id == cr.AccountId) : null;
            unifiedApprovals.Add(new
            {
                id = cr.Id,
                source = "Cashier",
                type = cr.Type,
                reference = $"{cr.Type}-{cr.Id.ToString("N")[..6].ToUpperInvariant()}",
                summary = cr.Type == "Difference"
                    ? $"{(cr.Amount >= 0 ? "Shortage" : "Excess")} · {sub?.WaiterName ?? "Waiter"}"
                    : (acc != null ? $"{cr.Type} → {acc.Name}" : $"{cr.Type} · {cr.Reason}"),
                amount = cr.Amount,
                requestedBy = cr.RequestedBy,
                requestedByName = cr.RequestedByName,
                createdAt = cr.CreatedAt,
                status = cr.Status,
                reason = cr.Reason,
                decision = cr.Decision,
                decidedByName = cr.DecidedByName,
                decidedAt = cr.DecidedAt,
                waiterId = sub?.WaiterId,
                waiterName = sub?.WaiterName,
                accountName = acc?.Name,
                canChargeStaffDebt = cr.Type == "Difference" && cr.Amount > 0 && cr.Status == "Pending"
            });
        }
        foreach (var sr in storeState.Approvals)
        {
            unifiedApprovals.Add(new
            {
                id = sr.Id,
                source = "Storekeeper",
                type = sr.Type,
                reference = sr.DocumentNumber,
                summary = sr.Summary,
                amount = sr.TotalValueTzs,
                requestedBy = sr.RequestedBy,
                requestedByName = sr.RequestedByName,
                createdAt = sr.CreatedAt,
                status = sr.Status,
                reason = sr.Reason,
                decision = sr.Decision,
                decidedByName = sr.DecidedByName,
                decidedAt = sr.DecidedAt,
                locationName = sr.LocationName
            });
        }

        // Track strongly-typed counts & ordering without dynamic runtime binder issues
        int pendingApprovalsCount =
            mgrState.WaiterRequests.Count(r => r.Status == "Pending") +
            cashierState.Requests.Count(r => r.Status == "Pending") +
            storeState.Approvals.Count(r => r.Status == "Pending");

        // Sort combined approvals by createdAt descending using a typed tuple list
        var sortableApprovals = new List<(DateTime CreatedAt, object Item)>();
        foreach (var wr in mgrState.WaiterRequests)
            sortableApprovals.Add((wr.CreatedAt, unifiedApprovals.First(x => GetPropGuid(x, "id") == wr.Id)));
        foreach (var cr in cashierState.Requests)
            sortableApprovals.Add((cr.CreatedAt, unifiedApprovals.First(x => GetPropGuid(x, "id") == cr.Id)));
        foreach (var sr in storeState.Approvals)
            sortableApprovals.Add((sr.CreatedAt, unifiedApprovals.First(x => GetPropGuid(x, "id") == sr.Id)));

        var orderedApprovals = sortableApprovals
            .OrderByDescending(x => x.CreatedAt)
            .Select(x => x.Item)
            .ToList();

        // BI Overview charts (active non-voided orders)
        var activeOrders = orders.Where(o => o.Status != BarOrderStatus.Voided).ToList();
        var activeItems = activeOrders.SelectMany(o => itemsByOrder.GetValueOrDefault(o.Id) ?? [])
            .Where(i => !i.IsVoided).ToList();

        var salesByDay = activeOrders
            .GroupBy(o => o.CreatedAt.AddHours(3).ToString("yyyy-MM-dd"))
            .OrderBy(g => g.Key)
            .Select(g => new { date = g.Key, total = g.Sum(o => o.TotalAmountTzs - o.DiscountTzs), orders = g.Count() })
            .ToList();

        var salesByCategory = activeItems
            .GroupBy(i => i.BarProductId.HasValue && productMap.TryGetValue(i.BarProductId.Value, out var p)
                ? (string.IsNullOrWhiteSpace(p.Category) ? "Vinywaji" : p.Category)
                : "Other")
            .Select(g => new { category = g.Key, total = g.Sum(x => x.LineTotalTzs), qty = g.Sum(x => x.Quantity) })
            .OrderByDescending(x => x.total).Take(8).ToList();

        var topProducts = activeItems
            .GroupBy(i => i.ItemName)
            .Select(g => new { name = g.Key, total = g.Sum(x => x.LineTotalTzs), qty = g.Sum(x => x.Quantity) })
            .OrderByDescending(x => x.total).Take(8).ToList();

        var paymentMix = payments
            .GroupBy(p => p.PaymentMethod)
            .Select(g => new { method = g.Key, total = g.Sum(x => x.AmountTzs), count = g.Count() })
            .OrderByDescending(x => x.total).ToList();

        var staffPerformance = activeOrders
            .GroupBy(o => new { o.WaiterUserId, o.WaiterName })
            .Select(g => new
            {
                staffId = g.Key.WaiterUserId,
                name = g.Key.WaiterName,
                sales = g.Sum(o => o.TotalAmountTzs - o.DiscountTzs),
                paid = g.Sum(o => o.PaidAmountTzs),
                bills = g.Count()
            })
            .OrderByDescending(x => x.sales).Take(12).ToList();

        // Automatic shifts status (derived from today's activity + extensions)
        var todayUtc = DateTime.UtcNow.AddHours(3).Date.AddHours(-3);
        var activeShifts = staffUsers.Select(u =>
        {
            var myOrders = activeOrders.Where(o => o.WaiterUserId == u.Id && o.CreatedAt >= todayUtc).ToList();
            var firstOrder = myOrders.OrderBy(o => o.CreatedAt).FirstOrDefault();
            var ext = mgrState.ShiftExtensions
                .Where(e => e.StaffId == u.Id && e.ExtendedUntilUtc > DateTime.UtcNow)
                .OrderByDescending(e => e.ExtendedUntilUtc).FirstOrDefault();
            var debtBal = mgrState.StaffDebts.Where(d => d.StaffId == u.Id).Sum(d => d.RemainingAmountTzs);
            return new
            {
                id = u.Id,
                employeeCode = u.EmployeeCode,
                fullName = u.FullName,
                role = u.Role.ToString(),
                accountStatus = u.AccountStatus.ToString(),
                isLocked = u.IsLocked,
                isBarDutyBlocked = u.IsBarDutyBlocked,
                pinResetDue = u.PinResetDue,
                shiftStatus = u.IsLocked ? "Locked" : (myOrders.Count > 0 ? "Active" : "Idle"),
                startedAt = firstOrder?.CreatedAt,
                openBills = myOrders.Count(o => o.PaymentStatus != BarPaymentStatus.Paid),
                todaySales = myOrders.Sum(o => o.TotalAmountTzs - o.DiscountTzs),
                extendedUntilUtc = ext?.ExtendedUntilUtc,
                staffDebtBalance = debtBal
            };
        }).ToList();

        // Combined Audit Trail (Manager + Cashier + Storekeeper)
        var combinedAudit = new List<(DateTime CreatedAt, object Entry)>();
        foreach (var a in mgrState.Audit)
            combinedAudit.Add((a.CreatedAt, new { source = a.Source, actorName = a.ActorName, action = a.Action, summary = a.Summary, createdAt = a.CreatedAt }));
        foreach (var a in cashierState.Audit)
            combinedAudit.Add((a.CreatedAt, new { source = "Cashier", actorName = a.ActorName, action = a.Action, summary = a.ResourceId.ToString(), createdAt = a.CreatedAt }));
        foreach (var a in storeState.Audit)
            combinedAudit.Add((a.CreatedAt, new { source = "Storekeeper", actorName = a.ActorName, action = a.Action, summary = a.Summary ?? a.ResourceId.ToString(), createdAt = a.CreatedAt }));

        var locations = new List<object> { new { id = StorekeeperRules.MainStoreId, name = "Stoo kuu", kind = "MainStore" } };
        locations.AddRange(stations.Select(s => new { id = s.Id.ToString(), name = s.Name, kind = s.StationType.ToString() }));

        var accounts = cashierState.Accounts.Select(a => new
        {
            a.Id,
            a.Name,
            total = credits.Values.Where(c => c.AccountId == a.Id || (c.AccountId == null && c.Name.Equals(a.Name, StringComparison.OrdinalIgnoreCase))).Sum(c => c.Remaining)
        }).ToList();

        return new
        {
            actor = new { actor.Id, actor.FullName, role = actor.Role.ToString(), isReadOnly = IsReadOnlyOwner(actor) },
            venueName = bu?.Name ?? "Magique Lounge",
            locations,
            overview = new
            {
                totalSales = activeOrders.Sum(o => o.TotalAmountTzs - o.DiscountTzs),
                todaySales = activeOrders.Where(o => o.CreatedAt >= todayUtc).Sum(o => o.TotalAmountTzs - o.DiscountTzs),
                fundsReceived = payments.Sum(p => p.AmountTzs),
                todayFunds = payments.Where(p => p.PaidAt >= todayUtc).Sum(p => p.AmountTzs),
                pendingApprovalsCount,
                lowStockCount = products.Count(p => p.MainStoreUnits <= p.MinReorderPoint),
                openBillsCount = activeOrders.Count(o => o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid),
                staffDebtTotal = mgrState.StaffDebts.Sum(d => d.RemainingAmountTzs),
                stockValuation = products.Sum(p => (p.MainStoreUnits + p.FrontBarUnits) * p.CostPriceTzs),
                salesByDay,
                salesByCategory,
                topProducts,
                paymentMix,
                staffPerformance
            },
            approvals = orderedApprovals,
            bills = orders.Select(o => new
            {
                o.Id,
                number = o.ReceiptNumber ?? o.OrderNumber,
                waiterId = o.WaiterUserId,
                waiterName = o.WaiterName,
                table = o.TableOrTabLabel,
                status = o.Status.ToString(),
                paymentStatus = o.PaymentStatus.ToString(),
                total = o.TotalAmountTzs,
                discount = o.DiscountTzs,
                netTotal = Math.Max(0, o.TotalAmountTzs - o.DiscountTzs),
                paid = o.PaidAmountTzs,
                remaining = CashierDue(o, credits),
                o.CreatedAt,
                items = (itemsByOrder.GetValueOrDefault(o.Id) ?? []).Select(i => new
                {
                    i.Id,
                    i.ItemName,
                    i.Quantity,
                    i.UnitPriceTzs,
                    i.LineTotalTzs,
                    i.IsVoided
                })
            }),
            cashierSummary = new
            {
                accounts,
                receipts = cashierState.Receipts.OrderByDescending(r => r.CreatedAt).Take(400),
                requests = cashierState.Requests.OrderByDescending(r => r.CreatedAt).Take(300),
                submissions = cashierState.Submissions.OrderByDescending(s => s.CreatedAt).Take(200)
            },
            storeSummary = new
            {
                products = products.Select(p =>
                {
                    var perStation = balMap.GetValueOrDefault(p.Id) ?? new Dictionary<string, int>();
                    var locMap = new Dictionary<string, int> { [StorekeeperRules.MainStoreId] = p.MainStoreUnits };
                    foreach (var st in stations) locMap[st.Id.ToString()] = perStation.GetValueOrDefault(st.Id.ToString(), 0);
                    var front = perStation.Values.Sum() > 0 ? perStation.Values.Sum() : p.FrontBarUnits;
                    return new
                    {
                        p.Id,
                        p.Code,
                        p.Name,
                        p.Category,
                        group = StorekeeperRules.ProductGroup(p.Category),
                        baseUnit = StorekeeperRules.BaseUnitDisplay(p.UnitType),
                        p.CostPriceTzs,
                        p.PriceTzs,
                        p.MinReorderPoint,
                        p.MainStoreUnits,
                        frontBarUnits = front,
                        totalUnits = p.MainStoreUnits + front,
                        locationBalances = locMap
                    };
                }),
                movements = movements.Select(m =>
                {
                    productMap.TryGetValue(m.BarProductId, out var p);
                    return new
                    {
                        m.Id,
                        m.BarProductId,
                        productCode = p?.Code ?? "",
                        productName = p?.Name ?? "Product",
                        movementType = m.MovementType.ToString(),
                        m.DeltaMainStoreUnits,
                        m.DeltaFrontBarUnits,
                        m.UnitCostTzs,
                        m.ReferenceCode,
                        m.Notes,
                        m.CreatedAt
                    };
                }),
                receivings = storeState.Receivings.OrderByDescending(r => r.SubmittedAt).Take(200),
                transfers = storeState.Transfers.OrderByDescending(t => t.CreatedAt).Take(200),
                stockCounts = storeState.StockCounts.OrderByDescending(c => c.SubmittedAt).Take(200),
                damages = storeState.Damages.OrderByDescending(d => d.SubmittedAt).Take(200),
                expiryBatches = storeState.ExpiryBatches.OrderBy(e => e.ExpiryDate).Take(200),
                priceChanges = storeState.PriceChanges.OrderByDescending(x => x.OccurredAt).Take(200)
            },
            staffRoster = activeShifts,
            staffDebts = mgrState.StaffDebts.OrderByDescending(d => d.CreatedAt).ToList(),
            shiftExtensions = mgrState.ShiftExtensions.OrderByDescending(e => e.CreatedAt).Take(100),
            audit = combinedAudit.OrderByDescending(a => a.CreatedAt).Take(1000).Select(a => a.Entry).ToList(),
            snapshotAt = DateTime.UtcNow
        };
    }

    private static Guid GetPropGuid(object item, string propName)
    {
        var prop = item.GetType().GetProperty(propName);
        return prop?.GetValue(item) is Guid g ? g : Guid.Empty;
    }

    [HttpPost("controls/{unit:guid}/manager/command")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> ManagerExecute(Guid unit, [FromBody] ManagerCommand input, CancellationToken ct)
    {
        var actor = await Staff(unit);
        if (input.RequestId == Guid.Empty) return BadRequest(new { error = "A request identifier is required." });

        // Waiters are ONLY permitted to submit operational requests (VoidItem, Discount, MoveTable, ChangeWaiter)
        if (input.Operation == "SubmitWaiterRequest")
        {
            if (!IsOperationalManager(actor) && !actor.GetAllAssignedRoles().Contains(UserRole.WaiterFloorStaff))
                return Forbid();
            return await HandleSubmitWaiterRequest(unit, input, actor, ct);
        }

        // All other manager operations strictly require operational manager role (Owners are read-only!)
        if (!IsOperationalManager(actor)) return Forbid();
        if (actor.IsLocked || actor.AccountStatus != AccountStatus.Active ||
            (actor.Scope != UserScope.Global && !actor.GetAllBusinessUnitIds().Contains(unit))) return Forbid();

        // Unified approval routing: Cashier & Storekeeper approvals delegate BEFORE opening a separate tx
        if (input.Operation == "DecideUnified")
        {
            if (string.IsNullOrWhiteSpace(input.Decision))
                return BadRequest(new { error = "Enter the manager decision reason." });
            if (input.Source == "Cashier")
            {
                var (_, preCashier) = await CashierState(unit, ct);
                var req = preCashier.Requests.SingleOrDefault(r => r.Id == input.ResourceId);
                var sub = req?.SubmissionId != null ? preCashier.Submissions.FirstOrDefault(s => s.Id == req.SubmissionId) : null;

                var cashierRes = await CashierExecuteCore(unit, new CashierCommand(
                    input.RequestId, "Decide", ResourceId: input.ResourceId,
                    Approve: input.Approve, Decision: input.Decision, Pin: input.Pin), actor, ct);
                if (cashierRes is not OkObjectResult) return cashierRes;

                if (input.Approve && input.ChargeToStaffDebt && req?.Type == "Difference" && req.Amount > 0 && sub != null)
                {
                    var (mRow, mState) = await ManagerState(unit, ct);
                    var num = $"SD-{DateTime.UtcNow.AddHours(3):yyyyMMdd}-{mState.StaffDebts.Count + 1:D3}";
                    var debt = new StaffDebtRecord
                    {
                        Id = Guid.NewGuid(),
                        Number = num,
                        StaffId = sub.WaiterId,
                        StaffName = sub.WaiterName,
                        StaffRole = "WaiterFloorStaff",
                        SourceType = "CashierShortage",
                        SourceApprovalId = req.Id,
                        OriginalAmountTzs = req.Amount,
                        Reason = $"{req.Reason} | Manager: {input.Decision.Trim()}",
                        Status = "Open",
                        CreatedBy = actor.Id,
                        CreatedByName = actor.FullName,
                        CreatedAt = DateTime.UtcNow,
                        Entries = [new StaffDebtEntry(Guid.NewGuid(), "Charge", "Shortage", req.Amount, num, input.Decision.Trim(), actor.Id, actor.FullName, DateTime.UtcNow)]
                    };
                    mState.StaffDebts.Add(debt);
                    await ManagerSave(mRow, mState, actor, "Manager", "ChargeStaffDebt", debt.Id,
                        $"Charged {debt.StaffName} TSh {debt.OriginalAmountTzs:N0} from shortage", ct);
                }
                return cashierRes;
            }
            if (input.Source == "Storekeeper")
            {
                return await StorekeeperExecuteCore(unit, new StorekeeperCommand(
                    input.RequestId, "Decide", ResourceId: input.ResourceId,
                    Approve: input.Approve, Decision: input.Decision, Pin: input.Pin), actor, ct);
            }
        }

        var db = (DbContext)_db;
        await using var tx = db.Database.CurrentTransaction != null
            ? null
            : db.Database.IsRelational()
                ? await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct)
                : await db.Database.BeginTransactionAsync(ct);

        var (row, state) = await ManagerState(unit, ct);
        var marker = "bar.manager-command." + input.RequestId.ToString("N");
        var previous = await _db.SystemSettings.AsNoTracking()
            .SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == marker, ct);
        if (previous != null)
        {
            if (previous.UpdatedByUserId != actor.Id) return Forbid();
            return Ok(JsonSerializer.Deserialize<JsonElement>(previous.Value));
        }

        object result;
        string summary;
        var now = DateTime.UtcNow;

        try
        {
            switch (input.Operation)
            {
                case "DecideUnified":
                {
                    var req = state.WaiterRequests.SingleOrDefault(r => r.Id == input.ResourceId);
                    if (req == null) return NotFound();
                    if (req.RequestedBy == actor.Id) return Forbid();
                    if (req.Status != "Pending") return Conflict(new { error = "This request has already been decided." });
                    await ConfirmAsync(unit, input.Pin, "MANAGER_WAITER_APPROVAL", req.Id,
                        UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations, UserRole.SystemAdministrator);
                    if (input.Approve)
                    {
                        await ApplyBillMutation(unit, req.Type, req.OrderId, req.OrderItemId, req.AmountTzs,
                            req.NewTableLabel, req.NewWaiterId, req.Reason, input.Pin, actor, ct);
                    }
                    req.Status = input.Approve ? "Approved" : "Rejected";
                    req.DecidedBy = actor.Id;
                    req.DecidedByName = actor.FullName;
                    req.DecidedAt = now;
                    req.Decision = input.Decision!.Trim();
                    summary = $"{req.Status} {req.Reference} ({req.Type})";
                    result = new { success = true, request = req };
                    break;
                }

                case "ExecuteBillAction":
                {
                    if (!input.OrderId.HasValue || string.IsNullOrWhiteSpace(input.ActionType))
                        return BadRequest(new { error = "Select the bill and action." });
                    var reason = (input.Reason ?? "").Trim();
                    if (reason.Length < 2) return BadRequest(new { error = "Enter a reason for this bill action." });
                    await ConfirmAsync(unit, input.Pin, "MANAGER_BILL_ACTION", input.OrderId.Value,
                        UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations, UserRole.SystemAdministrator);
                    await ApplyBillMutation(unit, input.ActionType!, input.OrderId.Value, input.OrderItemId,
                        input.Amount, input.NewTableLabel, input.StaffId, reason, input.Pin, actor, ct);
                    summary = $"{input.ActionType} on bill {input.OrderId.Value.ToString("N")[..6]} ({reason})";
                    result = new { success = true };
                    break;
                }

                case "RecordStaffDebtCharge":
                {
                    if (!input.StaffId.HasValue) return BadRequest(new { error = "Select the staff member." });
                    if (input.Amount <= 0) return BadRequest(new { error = "Enter a positive amount." });
                    var reason = (input.Reason ?? "").Trim();
                    if (reason.Length < 2) return BadRequest(new { error = "Enter a reason for charging staff debt." });
                    await ConfirmAsync(unit, input.Pin, "MANAGER_STAFF_DEBT_CHARGE", input.StaffId.Value,
                        UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations, UserRole.SystemAdministrator);
                    var target = await _db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == input.StaffId.Value, ct);
                    if (target == null) return NotFound();
                    var num = $"SD-{now.AddHours(3):yyyyMMdd}-{state.StaffDebts.Count + 1:D3}";
                    var debt = new StaffDebtRecord
                    {
                        Id = input.RequestId,
                        Number = num,
                        StaffId = target.Id,
                        StaffName = target.FullName,
                        StaffRole = target.Role.ToString(),
                        SourceType = string.IsNullOrWhiteSpace(input.Source) ? "Other" : input.Source!,
                        OriginalAmountTzs = decimal.Round(input.Amount, 2),
                        Reason = reason,
                        Status = "Open",
                        CreatedBy = actor.Id,
                        CreatedByName = actor.FullName,
                        CreatedAt = now,
                        Entries = [new StaffDebtEntry(input.RequestId, "Charge", "Debit", decimal.Round(input.Amount, 2), num, reason, actor.Id, actor.FullName, now)]
                    };
                    state.StaffDebts.Add(debt);
                    summary = $"Staff debt {num} for {target.FullName} (TSh {debt.OriginalAmountTzs:N0})";
                    result = new { success = true, staffDebt = debt };
                    break;
                }

                case "RecordStaffDebtPayment":
                {
                    var debt = state.StaffDebts.SingleOrDefault(d => d.Id == input.ResourceId);
                    if (debt == null) return NotFound();
                    if (input.Amount <= 0 || input.Amount > debt.RemainingAmountTzs)
                        return Conflict(new { error = $"Payment must be between 1 and {debt.RemainingAmountTzs:N0} TSh." });
                    var method = string.IsNullOrWhiteSpace(input.Method) ? "Cash" : input.Method!.Trim();
                    await ConfirmAsync(unit, input.Pin, "MANAGER_STAFF_DEBT_PAY", debt.Id,
                        UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations, UserRole.SystemAdministrator);
                    debt.PaidAmountTzs += decimal.Round(input.Amount, 2);
                    if (debt.RemainingAmountTzs <= 0) debt.Status = "Settled";
                    debt.Entries.Add(new StaffDebtEntry(input.RequestId, "Payment", method, decimal.Round(input.Amount, 2),
                        string.IsNullOrWhiteSpace(input.Reference) ? null : input.Reference.Trim(),
                        (input.Reason ?? "Staff debt payment").Trim(), actor.Id, actor.FullName, now));
                    summary = $"Staff debt payment {debt.Number} ({debt.StaffName}): TSh {input.Amount:N0}";
                    result = new { success = true, staffDebt = debt };
                    break;
                }

                case "WriteOffStaffDebt":
                {
                    var debt = state.StaffDebts.SingleOrDefault(d => d.Id == input.ResourceId);
                    if (debt == null) return NotFound();
                    var amt = input.Amount > 0 ? Math.Min(input.Amount, debt.RemainingAmountTzs) : debt.RemainingAmountTzs;
                    if (amt <= 0) return Conflict(new { error = "No remaining balance to write off." });
                    var reason = (input.Reason ?? "").Trim();
                    if (reason.Length < 2) return BadRequest(new { error = "Enter a write-off reason." });
                    await ConfirmAsync(unit, input.Pin, "MANAGER_STAFF_DEBT_WRITEOFF", debt.Id,
                        UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations, UserRole.SystemAdministrator);
                    debt.WrittenOffAmountTzs += decimal.Round(amt, 2);
                    if (debt.RemainingAmountTzs <= 0) debt.Status = "WrittenOff";
                    debt.Entries.Add(new StaffDebtEntry(input.RequestId, "WriteOff", "WriteOff", decimal.Round(amt, 2),
                        debt.Number, reason, actor.Id, actor.FullName, now));
                    summary = $"Staff debt write-off {debt.Number}: TSh {amt:N0}";
                    result = new { success = true, staffDebt = debt };
                    break;
                }

                case "ExtendShift":
                {
                    if (!input.StaffId.HasValue) return BadRequest(new { error = "Select the staff member." });
                    if (input.DurationMinutes is < 15 or > 480) return BadRequest(new { error = "Extension must be 15 to 480 minutes." });
                    var reason = (input.Reason ?? "").Trim();
                    if (reason.Length < 2) return BadRequest(new { error = "Enter a reason for the shift extension." });
                    await ConfirmAsync(unit, input.Pin, "MANAGER_SHIFT_EXTEND", input.StaffId.Value,
                        UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations, UserRole.SystemAdministrator);
                    var target = await _db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == input.StaffId.Value, ct);
                    if (target == null) return NotFound();
                    var ext = new ManagerShiftExtension(input.RequestId, target.Id, target.FullName,
                        input.DurationMinutes, now.AddMinutes(input.DurationMinutes), reason, actor.Id, actor.FullName, now);
                    state.ShiftExtensions.Add(ext);
                    summary = $"Extended shift for {target.FullName} (+{input.DurationMinutes} min)";
                    result = new { success = true, extension = ext };
                    break;
                }

                case "StaffAccountAction":
                {
                    if (!input.StaffId.HasValue || string.IsNullOrWhiteSpace(input.StaffAction))
                        return BadRequest(new { error = "Select staff and account action." });
                    var target = await _db.Users.SingleOrDefaultAsync(u => u.Id == input.StaffId.Value, ct);
                    if (target == null) return NotFound();
                    if (target.Role is UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator or UserRole.DirectorOfOperations
                        && actor.Role != UserRole.SystemAdministrator)
                        return Forbid();
                    if (target.Id == actor.Id && input.StaffAction == "Deactivate")
                        return Forbid();
                    await ConfirmAsync(unit, input.Pin, "MANAGER_STAFF_ACCOUNT", target.Id,
                        UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations, UserRole.SystemAdministrator);
                    switch (input.StaffAction)
                    {
                        case "Unlock":
                            target.UnlockUser();
                            break;
                        case "ResetPin":
                            target.PinResetDue = true;
                            target.FailedPinAttempts = 0;
                            target.SecurityStamp = Guid.NewGuid();
                            break;
                        case "Activate":
                            target.AccountStatus = AccountStatus.Active;
                            target.SecurityStamp = Guid.NewGuid();
                            break;
                        case "Deactivate":
                            target.Deactivate(actor.Id);
                            target.SecurityStamp = Guid.NewGuid();
                            break;
                        default:
                            return BadRequest(new { error = "Unknown staff account action." });
                    }
                    await _db.SaveChangesAsync(ct);
                    summary = $"{input.StaffAction} staff account {target.FullName}";
                    result = new { success = true, staffId = target.Id, action = input.StaffAction };
                    break;
                }

                default:
                    return BadRequest(new { error = "Unknown manager operation." });
            }
        }
        catch (InvalidOperationException ex)
        {
            return BadRequest(new { error = ex.Message });
        }

        state.AppliedCommands.Add(input.RequestId);
        await ManagerSave(row, state, actor, "Manager", input.Operation, input.RequestId, summary, ct, now);
        _db.SystemSettings.Add(new SystemSetting
        {
            BusinessUnitId = unit,
            Category = "BarManagerCommand",
            Key = marker,
            Value = JsonSerializer.Serialize(result),
            UpdatedByUserId = actor.Id,
            DataType = "Json"
        });
        await _db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return Ok(result);
    }

    private async Task<IActionResult> HandleSubmitWaiterRequest(Guid unit, ManagerCommand input, EmployeeUser actor, CancellationToken ct)
    {
        if (!input.OrderId.HasValue || string.IsNullOrWhiteSpace(input.ActionType))
            return BadRequest(new { error = "Select the bill and request type." });
        var reason = (input.Reason ?? "").Trim();
        if (reason.Length < 2) return BadRequest(new { error = "Enter a reason for this request." });
        var order = await _db.BarOrders.Include(o => o.Items)
            .SingleOrDefaultAsync(o => o.BusinessUnitId == unit && o.Id == input.OrderId.Value, ct);
        if (order == null) return NotFound();

        var (row, state) = await ManagerState(unit, ct);
        var item = input.OrderItemId.HasValue ? order.Items.FirstOrDefault(i => i.Id == input.OrderItemId.Value) : null;
        string? newWaiterName = null;
        if (input.StaffId.HasValue)
            newWaiterName = await _db.Users.Where(u => u.Id == input.StaffId.Value).Select(u => u.FullName).SingleOrDefaultAsync(ct);

        var req = new ManagerWaiterRequest
        {
            Id = input.RequestId,
            ClientRequestId = input.RequestId,
            Reference = order.ReceiptNumber ?? order.OrderNumber,
            Type = input.ActionType!,
            OrderId = order.Id,
            OrderNumber = order.ReceiptNumber ?? order.OrderNumber,
            OrderItemId = item?.Id,
            ItemName = item?.ItemName,
            AmountTzs = input.ActionType == "VoidItem" ? (item?.LineTotalTzs ?? input.Amount) : input.Amount,
            NewTableLabel = string.IsNullOrWhiteSpace(input.NewTableLabel) ? null : input.NewTableLabel.Trim(),
            NewWaiterId = input.StaffId,
            NewWaiterName = newWaiterName,
            Reason = reason,
            Status = "Pending",
            RequestedBy = actor.Id,
            RequestedByName = actor.FullName,
            CreatedAt = DateTime.UtcNow
        };
        state.WaiterRequests.Add(req);
        await ManagerSave(row, state, actor, "Waiter", $"Request:{req.Type}", req.Id, $"{req.OrderNumber} {req.Type}", ct);
        return Ok(new { success = true, request = req });
    }

    private async Task ApplyBillMutation(Guid unit, string actionType, Guid orderId, Guid? itemId, decimal amount,
        string? newTableLabel, Guid? newWaiterId, string reason, string? pin, EmployeeUser actor, CancellationToken ct)
    {
        var order = await _db.BarOrders.Include(o => o.Items)
            .SingleOrDefaultAsync(o => o.BusinessUnitId == unit && o.Id == orderId, ct)
            ?? throw new InvalidOperationException("Bill not found.");

        switch (actionType)
        {
            case "VoidItem":
            {
                var targetItem = itemId.HasValue
                    ? order.Items.FirstOrDefault(i => i.Id == itemId.Value && !i.IsVoided)
                    : order.Items.FirstOrDefault(i => !i.IsVoided);
                if (targetItem == null) throw new InvalidOperationException("No active item found to void.");
                await new VoidBarOrderItemCommandHandler(_db).Handle(
                    new VoidBarOrderItemCommand(order.Id, targetItem.Id, reason, pin, actor.Id), ct);
                break;
            }
            case "Discount":
            {
                var credits = await Credits(unit, ct);
                var due = CashierDue(order, credits);
                if (amount <= 0 || amount > due)
                    throw new InvalidOperationException($"Discount must be between 1 and {due:N0} TSh.");
                order.DiscountTzs += decimal.Round(amount, 2);
                order.PaymentStatus = order.PaidAmountTzs >= order.TotalAmountTzs - order.DiscountTzs
                    ? BarPaymentStatus.Paid : order.PaymentStatus;
                order.UpdatedAt = DateTime.UtcNow;
                await _db.SaveChangesAsync(ct);
                break;
            }
            case "MoveTable":
            {
                var label = (newTableLabel ?? "").Trim();
                if (label.Length is < 1 or > 60) throw new InvalidOperationException("Enter the destination table label.");
                order.TableOrTabLabel = label;
                order.UpdatedAt = DateTime.UtcNow;
                await _db.SaveChangesAsync(ct);
                break;
            }
            case "ChangeWaiter":
            {
                if (!newWaiterId.HasValue) throw new InvalidOperationException("Select the new waiter.");
                var waiter = await _db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == newWaiterId.Value && u.AccountStatus == AccountStatus.Active, ct)
                    ?? throw new InvalidOperationException("Selected waiter is not active.");
                order.WaiterUserId = waiter.Id;
                order.WaiterName = waiter.FullName;
                order.UpdatedAt = DateTime.UtcNow;
                await _db.SaveChangesAsync(ct);
                break;
            }
            default:
                throw new InvalidOperationException("Unsupported bill action.");
        }
    }
}
