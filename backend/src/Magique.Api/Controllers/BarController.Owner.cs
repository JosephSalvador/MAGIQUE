using System.Data;
using System.Security.Cryptography;
using System.Text.Json;
using Magique.Application.Features.Bar;
using Magique.Domain.Common;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    private const string OwnerGovernanceKey = "owner.governance.v1";

    private static bool IsGroupExecutive(EmployeeUser actor) => actor.GetAllAssignedRoles().Any(r =>
        r is UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator);

    private async Task<EmployeeUser> OwnerStaff(Guid unit, CancellationToken ct)
    {
        var actor = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == GetCurrentUserId(), ct);
        var isGlobal = actor.Scope == UserScope.Global;
        if (actor.IsLocked || actor.AccountStatus != AccountStatus.Active)
            throw new UnauthorizedAccessException("Inactive account.");
        if (!isGlobal && (unit == Guid.Empty || !actor.GetAllBusinessUnitIds().Contains(unit)))
            throw new UnauthorizedAccessException("Venue access denied.");
        return actor;
    }

    private static string GenerateOwnerInitialPassword()
    {
        const string letters = "ABCDEFGHJKLMNPQRSTUVWXYZ";
        char c1 = letters[RandomNumberGenerator.GetInt32(letters.Length)];
        char c2 = letters[RandomNumberGenerator.GetInt32(letters.Length)];
        int digits = RandomNumberGenerator.GetInt32(1000, 10000);
        return $"Mgq@{c1}{c2}{digits}";
    }

    private static string GenerateOwnerInitialPin()
    {
        for (int i = 0; i < 50; i++)
        {
            string candidate = RandomNumberGenerator.GetInt32(1000, 10000).ToString();
            var (valid, _) = PasswordValidator.ValidatePin(candidate);
            if (valid) return candidate;
        }
        return "2589";
    }

    private async Task<(SystemSetting Row, OwnerGovernanceState State)> OwnerState(CancellationToken ct)
    {
        var row = await _db.SystemSettings.SingleOrDefaultAsync(
            s => s.BusinessUnitId == null && s.Key == OwnerGovernanceKey, ct);
        return row == null
            ? (new SystemSetting { BusinessUnitId = null, Category = "OwnerGovernance", Key = OwnerGovernanceKey, DataType = "Json" }, new())
            : (row, JsonSerializer.Deserialize<OwnerGovernanceState>(row.Value)
                ?? throw new InvalidOperationException("Owner governance state cannot be read."));
    }

    private async Task OwnerSave(SystemSetting row, OwnerGovernanceState state, EmployeeUser actor,
        string action, string targetType, string targetName, string reason, string before, string after,
        CancellationToken ct, DateTime? now = null)
    {
        var ts = now ?? DateTime.UtcNow;
        state.Audit.Add(new OwnerAuditEntry(Guid.NewGuid(), actor.Id, actor.FullName, action,
            targetType, targetName, reason, before, after, ts));
        row.Value = JsonSerializer.Serialize(state);
        row.UpdatedAt = ts;
        row.UpdatedByUserId = actor.Id;
        if (((DbContext)_db).Entry(row).State == EntityState.Detached) _db.SystemSettings.Add(row);
        await _db.SaveChangesAsync(ct);
    }

    public sealed record OwnerWorkspaceQuery(Guid? BranchId = null, DateTime? FromUtc = null, DateTime? ToUtc = null);

    public sealed record OwnerCommand(
        Guid RequestId,
        string Operation,
        Guid? BranchId = null,
        string? Code = null,
        string? Name = null,
        string? OfficeLocation = null,
        string? BusinessType = null,
        bool? IsActive = null,
        Guid? UserId = null,
        string? FullName = null,
        string? Email = null,
        string? EmployeeCode = null,
        string? Role = null,
        string? AccountStatus = null,
        string? Reason = null,
        OwnerBusinessPolicies? Policies = null,
        OwnerDelegationSettings? Delegation = null,
        string? InitialPassword = null,
        string? InitialPin = null);

    [HttpPost("controls/{unit:guid}/owner/workspace")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> OwnerWorkspace(Guid unit, [FromBody] OwnerWorkspaceQuery? query, CancellationToken ct)
    {
        var actor = await OwnerStaff(unit, ct);
        if (!IsGroupExecutive(actor)) return Forbid();
        return Ok(await BuildOwnerWorkspace(query ?? new(), actor, ct));
    }

    private async Task<object> BuildOwnerWorkspace(OwnerWorkspaceQuery query, EmployeeUser actor, CancellationToken ct)
    {
        var (_, ownerState) = await OwnerState(ct);
        var allBranches = await _db.BusinessUnits.AsNoTracking()
            .OrderBy(b => b.Name).ToListAsync(ct);
        var selectedBranches = query.BranchId.HasValue
            ? allBranches.Where(b => b.Id == query.BranchId.Value).ToList()
            : allBranches;
        var branchIds = selectedBranches.Select(b => b.Id).ToHashSet();
        var branchNameMap = allBranches.ToDictionary(b => b.Id, b => b.Name);

        var fromUtc = query.FromUtc ?? DateTime.UtcNow.AddDays(-30);
        var toUtc = query.ToUtc ?? DateTime.UtcNow.AddDays(1);
        var nowUtc = DateTime.UtcNow;

        var allOrders = await _db.BarOrders.AsNoTracking()
            .Where(o => branchIds.Contains(o.BusinessUnitId) && o.Status != BarOrderStatus.Voided &&
                o.CreatedAt >= fromUtc && o.CreatedAt <= toUtc)
            .OrderByDescending(o => o.CreatedAt)
            .Take(2500).ToListAsync(ct);
        var orderIds = allOrders.Select(o => o.Id).ToList();
        var allItems = orderIds.Count == 0
            ? new List<BarOrderItem>()
            : await _db.BarOrderItems.AsNoTracking()
                .Where(i => orderIds.Contains(i.BarOrderId) && !i.IsVoided).ToListAsync(ct);
        var allPayments = await _db.BarOrderPayments.AsNoTracking()
            .Where(p => branchIds.Contains(p.BusinessUnitId) && !p.IsReversed &&
                p.PaidAt >= fromUtc && p.PaidAt <= toUtc)
            .ToListAsync(ct);
        var allProducts = await _db.BarProducts.AsNoTracking()
            .Where(p => branchIds.Contains(p.BusinessUnitId) && p.IsActive && !p.IsDeleted)
            .ToListAsync(ct);
        var productMap = allProducts.ToDictionary(p => p.Id);
        var allMovements = await _db.BarStockMovements.AsNoTracking()
            .Where(m => branchIds.Contains(m.BusinessUnitId))
            .OrderByDescending(m => m.CreatedAt).Take(600).ToListAsync(ct);
        var allUsers = await _db.Users.AsNoTracking().OrderBy(u => u.FullName).ToListAsync(ct);

        // Load Cashier, Storekeeper, Manager workflow states and Credits per branch
        var branchCashier = new Dictionary<Guid, CashierWorkflow>();
        var branchStore = new Dictionary<Guid, StorekeeperWorkflow>();
        var branchManager = new Dictionary<Guid, ManagerWorkflow>();
        var branchCredits = new Dictionary<Guid, Dictionary<Guid, BarDebtorCredit>>();
        foreach (var b in selectedBranches)
        {
            var (_, cs) = await CashierState(b.Id, ct);
            var (_, ss) = await StorekeeperState(b.Id, ct);
            var (_, ms) = await ManagerState(b.Id, ct);
            branchCashier[b.Id] = cs;
            branchStore[b.Id] = ss;
            branchManager[b.Id] = ms;
            branchCredits[b.Id] = await Credits(b.Id, ct);
        }

        // Branch summaries + freshness
        var branchSummaries = new List<object>();
        var alerts = new List<(DateTime CreatedAt, object Item)>();
        var policies = ownerState.Policies;

        foreach (var b in selectedBranches)
        {
            var bOrders = allOrders.Where(o => o.BusinessUnitId == b.Id).ToList();
            var bPayments = allPayments.Where(p => p.BusinessUnitId == b.Id).ToList();
            var bProducts = allProducts.Where(p => p.BusinessUnitId == b.Id).ToList();
            var cs = branchCashier[b.Id];
            var ss = branchStore[b.Id];
            var ms = branchManager[b.Id];
            var cr = branchCredits[b.Id];

            var lastActivity = new[]
            {
                bOrders.Select(o => (DateTime?)o.CreatedAt).FirstOrDefault(),
                bPayments.Select(p => (DateTime?)p.PaidAt).OrderByDescending(x => x).FirstOrDefault()
            }.Where(x => x.HasValue).Select(x => x!.Value).OrderByDescending(x => x).FirstOrDefault();
            var isStale = lastActivity == default || (nowUtc - lastActivity).TotalMinutes > policies.BranchStaleMinutes;

            var bSales = bOrders.Sum(o => Math.Max(0, o.TotalAmountTzs - o.DiscountTzs));
            var bFunds = bPayments.Sum(p => p.AmountTzs);
            var bCustDebt = cr.Values.Sum(c => c.Remaining);
            var bStaffDebt = ms.StaffDebts.Sum(d => d.RemainingAmountTzs);
            var bStockVal = bProducts.Sum(p => (p.MainStoreUnits + p.FrontBarUnits) * p.CostPriceTzs);
            var bLowStock = bProducts.Count(p => p.MainStoreUnits <= Math.Max(p.MinReorderPoint, policies.LowStockAlertUnits));
            var bPending = ms.WaiterRequests.Count(r => r.Status == "Pending")
                + cs.Requests.Count(r => r.Status == "Pending")
                + ss.Approvals.Count(a => a.Status == "Pending");

            branchSummaries.Add(new
            {
                b.Id,
                b.Code,
                b.Name,
                b.OfficeLocation,
                b.BusinessType,
                b.Category,
                b.IsActive,
                sales = bSales,
                fundsReceived = bFunds,
                openBills = bOrders.Count(o => o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid),
                stockValuation = bStockVal,
                lowStockCount = bLowStock,
                pendingApprovals = bPending,
                customerDebtTotal = bCustDebt,
                staffDebtTotal = bStaffDebt,
                lastActivityUtc = lastActivity == default ? (DateTime?)null : lastActivity,
                freshnessStatus = isStale ? "Stale" : "Live"
            });

            if (isStale)
            {
                alerts.Add((nowUtc, new
                {
                    id = $"fresh-{b.Id}",
                    severity = "Warning",
                    kind = "BranchFreshness",
                    title = $"Branch freshness: {b.Name}",
                    branchName = b.Name,
                    summary = lastActivity == default
                        ? "No recent orders or payments in selected window."
                        : $"Last activity over {policies.BranchStaleMinutes} min ago.",
                    amount = 0m,
                    createdAt = nowUtc
                }));
            }
            if (bLowStock > 0)
            {
                alerts.Add((nowUtc, new
                {
                    id = $"low-{b.Id}",
                    severity = "Warning",
                    kind = "LowStock",
                    title = $"Low stock ({bLowStock} items)",
                    branchName = b.Name,
                    summary = $"{bLowStock} products at or below reorder threshold.",
                    amount = 0m,
                    createdAt = nowUtc
                }));
            }
            foreach (var diff in cs.Requests.Where(r => r.Type == "Difference" && Math.Abs(r.Amount) >= policies.ShortageAlertTzs))
            {
                alerts.Add((diff.CreatedAt, new
                {
                    id = $"short-{diff.Id}",
                    severity = "Critical",
                    kind = "HighShortage",
                    title = diff.Amount > 0 ? "Cashier shortage alert" : "Cashier excess alert",
                    branchName = b.Name,
                    summary = $"{diff.Reason} ({diff.Status})",
                    amount = diff.Amount,
                    createdAt = diff.CreatedAt
                }));
            }
            foreach (var exp in cs.Requests.Where(r => r.Type == "Expense" && r.Amount >= policies.HighExpenseAlertTzs))
            {
                alerts.Add((exp.CreatedAt, new
                {
                    id = $"exp-{exp.Id}",
                    severity = "Info",
                    kind = "HighExpense",
                    title = "High expense request",
                    branchName = b.Name,
                    summary = $"{exp.Reason} ({exp.Status})",
                    amount = exp.Amount,
                    createdAt = exp.CreatedAt
                }));
            }
            foreach (var sd in ms.StaffDebts.Where(d => d.RemainingAmountTzs > 0))
            {
                alerts.Add((sd.CreatedAt, new
                {
                    id = $"sd-{sd.Id}",
                    severity = "Warning",
                    kind = "StaffDebt",
                    title = $"Open staff debt: {sd.StaffName}",
                    branchName = b.Name,
                    summary = $"{sd.Number} · {sd.SourceType} ({sd.Reason})",
                    amount = sd.RemainingAmountTzs,
                    createdAt = sd.CreatedAt
                }));
            }
        }

        // 5 Overview Charts
        var salesTrend = allOrders
            .GroupBy(o => o.CreatedAt.AddHours(3).ToString("yyyy-MM-dd"))
            .OrderBy(g => g.Key)
            .Select(g => new { date = g.Key, sales = g.Sum(o => Math.Max(0, o.TotalAmountTzs - o.DiscountTzs)), orders = g.Count() })
            .ToList();

        var branchComparison = selectedBranches.Select(b => new
        {
            branchId = b.Id,
            branchName = b.Name,
            sales = allOrders.Where(o => o.BusinessUnitId == b.Id).Sum(o => Math.Max(0, o.TotalAmountTzs - o.DiscountTzs)),
            fundsReceived = allPayments.Where(p => p.BusinessUnitId == b.Id).Sum(p => p.AmountTzs)
        }).ToList();

        var shiftComparison = allOrders
            .GroupBy(o =>
            {
                var h = o.CreatedAt.AddHours(3).Hour;
                return h is >= 6 and < 18 ? "Day (06:00-17:59)" : "Evening/Night (18:00-05:59)";
            })
            .Select(g => new { shift = g.Key, sales = g.Sum(o => Math.Max(0, o.TotalAmountTzs - o.DiscountTzs)), orders = g.Count() })
            .ToList();

        var categoryMix = allItems
            .GroupBy(i => i.BarProductId.HasValue && productMap.TryGetValue(i.BarProductId.Value, out var p)
                ? (string.IsNullOrWhiteSpace(p.Category) ? "Vinywaji" : p.Category) : "Other")
            .Select(g => new { category = g.Key, sales = g.Sum(i => i.LineTotalTzs), qty = g.Sum(i => i.Quantity) })
            .OrderByDescending(x => x.sales).Take(8).ToList();

        var hourlySales = Enumerable.Range(0, 24).Select(h =>
        {
            var bucket = allOrders.Where(o => o.CreatedAt.AddHours(3).Hour == h).ToList();
            return new { hour = h, label = $"{h:D2}:00", sales = bucket.Sum(o => Math.Max(0, o.TotalAmountTzs - o.DiscountTzs)), orders = bucket.Count };
        }).ToList();

        // Honest Gross Profit Estimate + Profit Data Readiness
        decimal totalRevenue = 0, revenueWithCost = 0, estCogs = 0;
        int itemsWithCost = 0, itemsMissingCost = 0;
        foreach (var item in allItems)
        {
            totalRevenue += item.LineTotalTzs;
            if (item.BarProductId.HasValue && productMap.TryGetValue(item.BarProductId.Value, out var prod) && prod.CostPriceTzs > 0)
            {
                revenueWithCost += item.LineTotalTzs;
                estCogs += item.Quantity * prod.CostPriceTzs;
                itemsWithCost++;
            }
            else
            {
                itemsMissingCost++;
            }
        }
        var totalItemCount = itemsWithCost + itemsMissingCost;
        var readinessPct = totalItemCount == 0 ? 100m : Math.Round((decimal)itemsWithCost / totalItemCount * 100m, 1);
        var estGrossProfit = revenueWithCost - estCogs;
        var grossMarginPct = revenueWithCost == 0 ? 0m : Math.Round(estGrossProfit / revenueWithCost * 100m, 1);

        var productPerf = allItems
            .GroupBy(i => new { i.BarProductId, i.ItemName })
            .Select(g =>
            {
                BarProduct? p = g.Key.BarProductId.HasValue && productMap.TryGetValue(g.Key.BarProductId.Value, out var found) ? found : null;
                var rev = g.Sum(x => x.LineTotalTzs);
                var qty = g.Sum(x => x.Quantity);
                var hasCost = p != null && p.CostPriceTzs > 0;
                var cost = hasCost ? qty * p!.CostPriceTzs : 0m;
                return new
                {
                    productId = p?.Id,
                    code = p?.Code ?? "",
                    name = g.Key.ItemName,
                    category = p?.Category ?? "Other",
                    branchName = p != null ? branchNameMap.GetValueOrDefault(p.BusinessUnitId, "") : "",
                    qtySold = qty,
                    revenue = rev,
                    costRecorded = p?.CostPriceTzs ?? 0m,
                    estimatedCost = cost,
                    estimatedGrossProfit = hasCost ? rev - cost : 0m,
                    hasCompleteCost = hasCost
                };
            })
            .OrderByDescending(x => x.revenue).Take(40).ToList();

        // Period comparisons
        var todayEat = nowUtc.AddHours(3).Date.AddHours(-3);
        decimal SalesBetween(DateTime s, DateTime e) => allOrders.Where(o => o.CreatedAt >= s && o.CreatedAt < e)
            .Sum(o => Math.Max(0, o.TotalAmountTzs - o.DiscountTzs));
        var periods = new[]
        {
            new { label = "Today", sales = SalesBetween(todayEat, todayEat.AddDays(1)), orders = allOrders.Count(o => o.CreatedAt >= todayEat) },
            new { label = "Yesterday", sales = SalesBetween(todayEat.AddDays(-1), todayEat), orders = allOrders.Count(o => o.CreatedAt >= todayEat.AddDays(-1) && o.CreatedAt < todayEat) },
            new { label = "Last 7 days", sales = SalesBetween(todayEat.AddDays(-6), todayEat.AddDays(1)), orders = allOrders.Count(o => o.CreatedAt >= todayEat.AddDays(-6)) },
            new { label = "Last 30 days", sales = SalesBetween(todayEat.AddDays(-29), todayEat.AddDays(1)), orders = allOrders.Count(o => o.CreatedAt >= todayEat.AddDays(-29)) }
        };

        // Money & Debts across branches
        var collections = new List<object>();
        var customerDebts = new List<object>();
        var staffDebts = new List<object>();
        var debtPayments = new List<object>();
        var expenses = new List<object>();
        var shortagesExcesses = new List<object>();

        // Stock & Purchases across branches
        var purchases = new List<object>();
        var supplierCosts = new List<object>();
        var damagesAndCounts = new List<object>();
        var managerDecisions = new List<(DateTime At, object Entry)>();
        var auditTrail = new List<(DateTime At, object Entry)>();

        foreach (var entry in ownerState.Audit)
        {
            auditTrail.Add((entry.CreatedAt, new
            {
                id = entry.Id,
                source = "Owner",
                branchName = entry.TargetType == "Branch" ? entry.TargetName : "Group",
                actorName = entry.ActorName,
                action = entry.Action,
                summary = $"{entry.TargetType}: {entry.TargetName} — {entry.Reason}",
                beforeSummary = entry.BeforeSummary,
                afterSummary = entry.AfterSummary,
                createdAt = entry.CreatedAt
            }));
        }

        foreach (var b in selectedBranches)
        {
            var bn = b.Name;
            var cs = branchCashier[b.Id];
            var ss = branchStore[b.Id];
            var ms = branchManager[b.Id];
            var cr = branchCredits[b.Id];

            foreach (var r in cs.Receipts.Where(r => r.Kind == "WaiterPayment"))
                collections.Add(new { id = r.Id, branchName = bn, waiterName = r.WaiterName, method = r.Method, amount = r.Amount, reference = r.Reference, createdAt = r.CreatedAt });
            foreach (var r in cs.Receipts.Where(r => r.Kind == "DebtPayment"))
                debtPayments.Add(new { id = r.Id, branchName = bn, accountName = r.AccountName, method = r.Method, amount = r.Amount, reference = r.Reference, createdAt = r.CreatedAt });
            foreach (var acc in cs.Accounts)
            {
                var accBills = cr.Values.Where(c => c.AccountId == acc.Id || (c.AccountId == null && c.Name.Equals(acc.Name, StringComparison.OrdinalIgnoreCase))).ToList();
                var rem = accBills.Sum(c => c.Remaining);
                customerDebts.Add(new
                {
                    id = acc.Id,
                    branchName = bn,
                    accountName = acc.Name,
                    originalTotal = accBills.Sum(c => c.Original),
                    remainingTotal = rem,
                    writtenOffTotal = accBills.Sum(c => c.WrittenOff),
                    billCount = accBills.Count,
                    bills = accBills.Select(c => new { c.OrderId, c.Original, c.Remaining, c.WrittenOff, c.CreatedAt })
                });
            }
            foreach (var sd in ms.StaffDebts)
            {
                staffDebts.Add(new
                {
                    sd.Id,
                    branchName = bn,
                    sd.Number,
                    sd.StaffName,
                    sd.StaffRole,
                    sd.SourceType,
                    sd.OriginalAmountTzs,
                    sd.PaidAmountTzs,
                    sd.WrittenOffAmountTzs,
                    sd.RemainingAmountTzs,
                    sd.Reason,
                    sd.Status,
                    sd.CreatedAt,
                    sd.Entries
                });
            }
            foreach (var er in cs.Requests.Where(r => r.Type == "Expense"))
                expenses.Add(new { er.Id, branchName = bn, er.Reason, er.RequestedByName, er.Amount, er.Status, er.DecidedByName, er.Decision, er.CreatedAt });
            foreach (var sub in cs.Submissions.Where(s => s.Difference != 0))
            {
                var diffReq = cs.Requests.FirstOrDefault(r => r.Type == "Difference" && r.SubmissionId == sub.Id);
                var charged = diffReq != null && ms.StaffDebts.Any(d => d.SourceApprovalId == diffReq.Id);
                shortagesExcesses.Add(new
                {
                    sub.Id,
                    branchName = bn,
                    sub.WaiterName,
                    sub.CashierName,
                    sub.Difference,
                    kind = sub.Difference > 0 ? "Shortage" : "Excess",
                    reason = diffReq?.Reason ?? "",
                    approvalStatus = diffReq?.Status ?? sub.Status,
                    decision = diffReq?.Decision,
                    decidedByName = diffReq?.DecidedByName,
                    chargedToStaffDebt = charged,
                    createdAt = sub.ClosedAt ?? sub.CreatedAt
                });
            }

            foreach (var rcv in ss.Receivings)
            {
                purchases.Add(new
                {
                    rcv.Id,
                    branchName = bn,
                    rcv.Number,
                    rcv.SupplierName,
                    rcv.LocationName,
                    rcv.Date,
                    rcv.TotalBaseUnits,
                    rcv.TotalCostTzs,
                    rcv.Status,
                    rcv.SubmittedByName,
                    rcv.DecidedByName,
                    rcv.Decision,
                    rcv.Lines,
                    createdAt = rcv.SubmittedAt
                });
            }
            foreach (var pc in ss.PriceChanges)
                supplierCosts.Add(new { pc.Id, branchName = bn, pc.ProductCode, pc.ProductName, pc.SupplierName, pc.PreviousCostTzs, pc.NewCostTzs, pc.ReceivingNumber, pc.OccurredAt });
            foreach (var dmg in ss.Damages)
                damagesAndCounts.Add(new { dmg.Id, kind = "Damage", branchName = bn, dmg.Number, summary = $"{dmg.ProductName} (-{dmg.Quantity} {dmg.BaseUnit})", value = dmg.TotalLossTzs, dmg.Reason, dmg.Status, dmg.DecidedByName, dmg.Decision, createdAt = dmg.SubmittedAt });
            foreach (var cnt in ss.StockCounts)
                damagesAndCounts.Add(new { cnt.Id, kind = "StockCount", branchName = bn, cnt.Number, summary = $"{cnt.LocationName} (Short: {cnt.TotalShortageUnits}, Excess: {cnt.TotalExcessUnits})", value = cnt.NetVarianceValueTzs, cnt.Reason, cnt.Status, cnt.DecidedByName, cnt.Decision, createdAt = cnt.SubmittedAt });

            // Manager decisions across all 3 sources
            foreach (var r in ms.WaiterRequests.Where(x => x.Status != "Pending"))
                managerDecisions.Add((r.DecidedAt ?? r.CreatedAt, new { r.Id, source = "Waiter", branchName = bn, reference = r.Reference, type = r.Type, amount = r.AmountTzs, status = r.Status, requestedByName = r.RequestedByName, decidedByName = r.DecidedByName, decision = r.Decision, reason = r.Reason, createdAt = r.DecidedAt ?? r.CreatedAt }));
            foreach (var r in cs.Requests.Where(x => x.Status != "Pending"))
                managerDecisions.Add((r.DecidedAt ?? r.CreatedAt, new { r.Id, source = "Cashier", branchName = bn, reference = $"{r.Type}-{r.Id.ToString("N")[..6].ToUpperInvariant()}", type = r.Type, amount = r.Amount, status = r.Status, requestedByName = r.RequestedByName, decidedByName = r.DecidedByName, decision = r.Decision, reason = r.Reason, createdAt = r.DecidedAt ?? r.CreatedAt }));
            foreach (var r in ss.Approvals.Where(x => x.Status != "Pending"))
                managerDecisions.Add((r.DecidedAt ?? r.CreatedAt, new { r.Id, source = "Storekeeper", branchName = bn, reference = r.DocumentNumber, type = r.Type, amount = r.TotalValueTzs, status = r.Status, requestedByName = r.RequestedByName, decidedByName = r.DecidedByName, decision = r.Decision, reason = r.Reason, createdAt = r.DecidedAt ?? r.CreatedAt }));

            foreach (var a in ms.Audit)
                auditTrail.Add((a.CreatedAt, new { id = Guid.NewGuid(), source = "Manager", branchName = bn, actorName = a.ActorName, action = a.Action, summary = a.Summary, beforeSummary = "", afterSummary = "", createdAt = a.CreatedAt }));
            foreach (var a in cs.Audit)
                auditTrail.Add((a.CreatedAt, new { id = Guid.NewGuid(), source = "Cashier", branchName = bn, actorName = a.ActorName, action = a.Action, summary = a.ResourceId.ToString(), beforeSummary = "", afterSummary = "", createdAt = a.CreatedAt }));
            foreach (var a in ss.Audit)
                auditTrail.Add((a.CreatedAt, new { id = Guid.NewGuid(), source = "Storekeeper", branchName = bn, actorName = a.ActorName, action = a.Action, summary = a.Summary ?? a.ResourceId.ToString(), beforeSummary = "", afterSummary = "", createdAt = a.CreatedAt }));
        }

        var stockValue = allProducts.Select(p => new
        {
            p.Id,
            branchName = branchNameMap.GetValueOrDefault(p.BusinessUnitId, ""),
            p.Code,
            p.Name,
            p.Category,
            baseUnit = StorekeeperRules.BaseUnitDisplay(p.UnitType),
            p.MainStoreUnits,
            p.FrontBarUnits,
            totalUnits = p.MainStoreUnits + p.FrontBarUnits,
            p.CostPriceTzs,
            p.MinReorderPoint,
            valuation = (p.MainStoreUnits + p.FrontBarUnits) * p.CostPriceTzs
        }).OrderByDescending(x => x.valuation).ToList();

        var lowStock = stockValue.Where(x => x.MainStoreUnits <= Math.Max(x.MinReorderPoint, policies.LowStockAlertUnits)).ToList();

        decimal totalSales = allOrders.Sum(o => Math.Max(0, o.TotalAmountTzs - o.DiscountTzs));
        decimal totalFunds = allPayments.Sum(p => p.AmountTzs);
        decimal totalCustDebt = branchCredits.Values.SelectMany(d => d.Values).Sum(c => c.Remaining);
        decimal totalStaffDebt = branchManager.Values.SelectMany(m => m.StaffDebts).Sum(d => d.RemainingAmountTzs);
        decimal totalStockVal = stockValue.Sum(x => x.valuation);
        int pendingMgrApprovals = branchManager.Values.Sum(m => m.WaiterRequests.Count(r => r.Status == "Pending"))
            + branchCashier.Values.Sum(c => c.Requests.Count(r => r.Status == "Pending"))
            + branchStore.Values.Sum(s => s.Approvals.Count(a => a.Status == "Pending"));

        return new
        {
            actor = new { actor.Id, actor.FullName, role = actor.Role.ToString() },
            branches = branchSummaries,
            allBranches = allBranches.Select(b => new { b.Id, b.Code, b.Name, b.OfficeLocation, b.BusinessType, b.Category, b.IsActive }),
            overview = new
            {
                totalSales,
                fundsReceived = totalFunds,
                customerDebtTotal = totalCustDebt,
                staffDebtTotal = totalStaffDebt,
                stockValuation = totalStockVal,
                lowStockCount = lowStock.Count,
                ownerAlertsCount = alerts.Count,
                pendingManagerApprovals = pendingMgrApprovals,
                salesTrend,
                branchComparison,
                shiftComparison,
                categoryMix,
                hourlySales
            },
            ownerAlerts = alerts.OrderByDescending(x => x.CreatedAt).Select(x => x.Item).ToList(),
            performance = new
            {
                periods,
                shifts = shiftComparison,
                products = productPerf,
                grossProfit = new
                {
                    totalRevenue,
                    revenueWithCost,
                    estimatedCostOfGoods = estCogs,
                    estimatedGrossProfit = estGrossProfit,
                    grossMarginPct,
                    itemsWithCostCount = itemsWithCost,
                    itemsMissingCostCount = itemsMissingCost,
                    readinessPct
                }
            },
            moneyAndDebts = new
            {
                collections,
                customerDebts,
                staffDebts,
                debtPayments,
                expenses,
                shortagesExcesses
            },
            stockAndPurchases = new
            {
                stockValue,
                purchases,
                supplierCosts,
                lowStock,
                damagesAndCounts,
                movements = allMovements.Take(200).Select(m => new
                {
                    m.Id,
                    branchName = branchNameMap.GetValueOrDefault(m.BusinessUnitId, ""),
                    productName = productMap.GetValueOrDefault(m.BarProductId)?.Name ?? "Product",
                    movementType = m.MovementType.ToString(),
                    m.DeltaMainStoreUnits,
                    m.DeltaFrontBarUnits,
                    m.ReferenceCode,
                    m.CreatedAt
                })
            },
            managerDecisions = managerDecisions.OrderByDescending(x => x.At).Select(x => x.Entry).ToList(),
            auditTrail = auditTrail.OrderByDescending(x => x.At).Take(1000).Select(x => x.Entry).ToList(),
            governance = new
            {
                users = allUsers.Select(u => new
                {
                    u.Id,
                    u.EmployeeCode,
                    u.FullName,
                    u.Email,
                    role = u.Role.ToString(),
                    u.BusinessUnitId,
                    branchName = u.BusinessUnitId.HasValue ? branchNameMap.GetValueOrDefault(u.BusinessUnitId.Value, "Group") : "Group",
                    accountStatus = u.AccountStatus.ToString(),
                    u.IsLocked,
                    u.IsBarDutyBlocked
                }),
                rolesMatrix = OwnerGovernanceRules.BuildRolesMatrix(),
                policies = ownerState.Policies,
                delegation = ownerState.Delegation
            },
            snapshotAt = nowUtc
        };
    }

    [HttpPost("controls/{unit:guid}/owner/command")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> OwnerExecute(Guid unit, [FromBody] OwnerCommand input, CancellationToken ct)
    {
        var actor = await OwnerStaff(unit, ct);
        if (!IsGroupExecutive(actor)) return Forbid();
        if (input.RequestId == Guid.Empty) return BadRequest(new { error = "A request identifier is required." });

        var db = (DbContext)_db;
        await using var tx = db.Database.CurrentTransaction != null
            ? null
            : db.Database.IsRelational()
                ? await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct)
                : await db.Database.BeginTransactionAsync(ct);

        var (row, state) = await OwnerState(ct);
        var marker = "owner.command." + input.RequestId.ToString("N");
        var previous = await _db.SystemSettings.AsNoTracking()
            .SingleOrDefaultAsync(s => s.BusinessUnitId == null && s.Key == marker, ct);
        if (previous != null)
        {
            if (previous.UpdatedByUserId != actor.Id) return Forbid();
            return Ok(JsonSerializer.Deserialize<JsonElement>(previous.Value));
        }

        object result;
        string targetType, targetName, reason = (input.Reason ?? "Owner governance update").Trim(), before = "", after = "";
        var now = DateTime.UtcNow;

        switch (input.Operation)
        {
            case "CreateBranch":
            {
                var name = (input.Name ?? "").Trim();
                var code = (input.Code ?? "").Trim().ToUpperInvariant();
                if (name.Length < 2 || code.Length < 2)
                    return BadRequest(new { error = "Enter branch name and code." });
                if (await _db.BusinessUnits.AnyAsync(b => b.Code == code, ct))
                    return Conflict(new { error = "A branch with this code already exists." });
                var bu = new BusinessUnit
                {
                    Id = input.RequestId,
                    Code = code,
                    Name = name,
                    OfficeLocation = (input.OfficeLocation ?? "Dar es Salaam").Trim(),
                    BusinessType = (input.BusinessType ?? "Hospitality & Beverage").Trim(),
                    Category = "HospitalityBar",
                    IsActive = true
                };
                _db.BusinessUnits.Add(bu);
                await _db.SaveChangesAsync(ct);
                targetType = "Branch"; targetName = bu.Name;
                after = $"{bu.Code} · {bu.OfficeLocation}";
                result = new { success = true, branch = new { bu.Id, bu.Code, bu.Name, bu.OfficeLocation, bu.IsActive } };
                break;
            }

            case "UpdateBranch":
            {
                if (!input.BranchId.HasValue) return BadRequest(new { error = "Select the branch to edit." });
                var bu = await _db.BusinessUnits.SingleOrDefaultAsync(b => b.Id == input.BranchId.Value, ct);
                if (bu == null) return NotFound();
                before = $"{bu.Name} · {bu.OfficeLocation} · Active={bu.IsActive}";
                bu.UpdateDetails(
                    string.IsNullOrWhiteSpace(input.Name) ? bu.Name : input.Name!.Trim(),
                    string.IsNullOrWhiteSpace(input.OfficeLocation) ? bu.OfficeLocation : input.OfficeLocation!.Trim(),
                    string.IsNullOrWhiteSpace(input.BusinessType) ? bu.BusinessType : input.BusinessType!.Trim());
                if (input.IsActive.HasValue) bu.IsActive = input.IsActive.Value;
                await _db.SaveChangesAsync(ct);
                targetType = "Branch"; targetName = bu.Name;
                after = $"{bu.Name} · {bu.OfficeLocation} · Active={bu.IsActive}";
                result = new { success = true, branch = new { bu.Id, bu.Code, bu.Name, bu.OfficeLocation, bu.IsActive } };
                break;
            }

            case "CreateUser":
            {
                var fullName = (input.FullName ?? "").Trim();
                var email = (input.Email ?? "").Trim().ToLowerInvariant();
                var empCode = (input.EmployeeCode ?? "").Trim().ToUpperInvariant();
                if (fullName.Length < 2 || email.Length < 3 || empCode.Length < 2)
                    return BadRequest(new { error = "Enter full name, email and employee code." });
                if (!Enum.TryParse<UserRole>(input.Role, true, out var role))
                    return BadRequest(new { error = "Select a valid role." });
                if (await _db.Users.AnyAsync(u => u.Email == email || u.EmployeeCode == empCode, ct))
                    return Conflict(new { error = "A user with this email or employee code already exists." });

                string rawPin;
                if (!string.IsNullOrWhiteSpace(input.InitialPin))
                {
                    var trimmedPin = input.InitialPin.Trim();
                    if (trimmedPin.Length != 4 || !trimmedPin.All(char.IsDigit))
                        return BadRequest(new { error = "Initial PIN must be 4 digits." });
                    rawPin = trimmedPin;
                }
                else
                {
                    rawPin = GenerateOwnerInitialPin();
                }

                string rawPassword;
                if (!string.IsNullOrWhiteSpace(input.InitialPassword))
                {
                    var trimmedPwd = input.InitialPassword.Trim();
                    if (trimmedPwd.Length < 6)
                        return BadRequest(new { error = "Initial password must be at least 6 characters." });
                    rawPassword = trimmedPwd;
                }
                else
                {
                    rawPassword = GenerateOwnerInitialPassword();
                }

                var (passwordHash, passwordSalt) = _passwordHasher.HashPassword(rawPassword);
                var (pinHash, pinSalt) = _pinHasher.HashPin(rawPin);

                var parts = fullName.Split(' ', StringSplitOptions.RemoveEmptyEntries);
                var initials = parts.Length > 1
                    ? $"{parts[0][0]}{parts[1][0]}".ToUpperInvariant()
                    : fullName.Substring(0, Math.Min(2, fullName.Length)).ToUpperInvariant();

                BusinessUnit? branch = input.BranchId.HasValue
                    ? await _db.BusinessUnits.AsNoTracking().SingleOrDefaultAsync(b => b.Id == input.BranchId.Value, ct)
                    : null;

                var user = new EmployeeUser
                {
                    Id = input.RequestId,
                    EmployeeCode = empCode,
                    FullName = fullName,
                    Initials = initials,
                    Email = email,
                    Role = role,
                    BusinessUnitId = input.BranchId,
                    BusinessUnitName = branch?.Name,
                    OfficeLocation = branch?.OfficeLocation ?? "Group",
                    Scope = role is UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator
                        ? UserScope.Global : UserScope.BusinessUnit,
                    AccountStatus = AccountStatus.Active,
                    PasswordHash = passwordHash,
                    PasswordSalt = passwordSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    MustChangePassword = true,
                    PinResetDue = true,
                    PendingInitialPassword = rawPassword,
                    PendingInitialPin = rawPin,
                    IsLocked = false,
                    CreatedAt = now
                };
                _db.Users.Add(user);
                await _db.SaveChangesAsync(ct);
                targetType = "User"; targetName = user.FullName;
                after = $"{user.EmployeeCode} · {user.Role} · Active";
                result = new
                {
                    success = true,
                    user = new { user.Id, user.EmployeeCode, user.FullName, role = user.Role.ToString() },
                    initialPassword = rawPassword,
                    initialPin = rawPin
                };
                break;
            }

            case "UpdateUserAccess":
            {
                if (!input.UserId.HasValue) return BadRequest(new { error = "Select the user." });
                var target = await _db.Users.SingleOrDefaultAsync(u => u.Id == input.UserId.Value, ct);
                if (target == null) return NotFound();
                before = $"{target.Role} · Unit={target.BusinessUnitId} · {target.AccountStatus}";
                if (!string.IsNullOrWhiteSpace(input.Role) && Enum.TryParse<UserRole>(input.Role, true, out var newRole))
                    target.Role = newRole;
                if (input.BranchId.HasValue) target.BusinessUnitId = input.BranchId;
                if (!string.IsNullOrWhiteSpace(input.AccountStatus) && Enum.TryParse<AccountStatus>(input.AccountStatus, true, out var newStatus))
                    target.AccountStatus = newStatus;
                target.SecurityStamp = Guid.NewGuid();
                await _db.SaveChangesAsync(ct);
                targetType = "User"; targetName = target.FullName;
                after = $"{target.Role} · Unit={target.BusinessUnitId} · {target.AccountStatus}";
                result = new { success = true, userId = target.Id };
                break;
            }

            case "DisableUser":
            {
                if (!input.UserId.HasValue) return BadRequest(new { error = "Select the user to disable." });
                if (input.UserId.Value == actor.Id) return Forbid();
                if (reason.Length < 2)
                    return BadRequest(new { error = "Enter a mandatory reason for disabling this user." });
                var target = await _db.Users.SingleOrDefaultAsync(u => u.Id == input.UserId.Value, ct);
                if (target == null) return NotFound();
                before = $"{target.AccountStatus}";
                target.Deactivate(actor.Id);
                target.SecurityStamp = Guid.NewGuid();
                await _db.SaveChangesAsync(ct);
                targetType = "User"; targetName = target.FullName;
                after = "Disabled";
                result = new { success = true, userId = target.Id };
                break;
            }

            case "SavePolicies":
            {
                if (input.Policies == null) return BadRequest(new { error = "Policy settings are required." });
                if (input.Policies.LowStockAlertUnits < 0 || input.Policies.ShortageAlertTzs < 0 ||
                    input.Policies.HighExpenseAlertTzs < 0 || input.Policies.BranchStaleMinutes < 5)
                    return BadRequest(new { error = "Alert thresholds must be non-negative (stale minutes >= 5)." });
                before = $"Low={state.Policies.LowStockAlertUnits}, Short={state.Policies.ShortageAlertTzs}, Exp={state.Policies.HighExpenseAlertTzs}";
                state.Policies = input.Policies;
                targetType = "Policies"; targetName = "Business Policies";
                after = $"Low={state.Policies.LowStockAlertUnits}, Short={state.Policies.ShortageAlertTzs}, Exp={state.Policies.HighExpenseAlertTzs}";
                result = new { success = true, policies = state.Policies };
                break;
            }

            case "SaveDelegation":
            {
                if (input.Delegation == null) return BadRequest(new { error = "Delegation settings are required." });
                before = $"Branches={state.Delegation.AdminCanManageBranches}, Users={state.Delegation.AdminCanManageUsers}";
                state.Delegation = input.Delegation;
                targetType = "Delegation"; targetName = "Admin Delegation";
                after = $"Branches={state.Delegation.AdminCanManageBranches}, Users={state.Delegation.AdminCanManageUsers}";
                result = new { success = true, delegation = state.Delegation };
                break;
            }

            default:
                return BadRequest(new { error = "Unsupported owner operation. Daily operational approvals belong to Managers." });
        }

        state.AppliedCommands.Add(input.RequestId);
        await OwnerSave(row, state, actor, input.Operation, targetType, targetName, reason, before, after, ct, now);
        _db.SystemSettings.Add(new SystemSetting
        {
            BusinessUnitId = null,
            Category = "OwnerCommand",
            Key = marker,
            Value = JsonSerializer.Serialize(result),
            UpdatedByUserId = actor.Id,
            DataType = "Json"
        });
        await _db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return Ok(result);
    }
}
