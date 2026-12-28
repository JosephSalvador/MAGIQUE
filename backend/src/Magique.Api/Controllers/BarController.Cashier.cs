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
    private const string CashierWorkflowKey = "bar.cashier-workflow.v1";
    private static bool CashierManager(EmployeeUser actor) => actor.GetAllAssignedRoles().Any(r =>
        r is UserRole.BarOperationsManager or UserRole.BarSupervisor or UserRole.GroupBarManager or UserRole.DirectorOfOperations);
    private static bool CashierOperator(EmployeeUser actor) => CashierManager(actor) || actor.GetAllAssignedRoles().Contains(UserRole.BarCashier);
    private async Task<(SystemSetting Row, CashierWorkflow State)> CashierState(Guid unit, CancellationToken ct)
    {
        var row = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == CashierWorkflowKey, ct);
        return row == null
            ? (new SystemSetting { BusinessUnitId = unit, Category = "BarCashierWorkflow", Key = CashierWorkflowKey, DataType = "Json" }, new())
            : (row, JsonSerializer.Deserialize<CashierWorkflow>(row.Value) ?? throw new InvalidOperationException("Cashier ledger cannot be read."));
    }
    private async Task CashierSave(SystemSetting row, CashierWorkflow state, EmployeeUser actor, string action, Guid resource, CancellationToken ct, DateTime? occurredUtc = null)
    {
        state.Audit.Add(new(actor.Id, actor.FullName, action, resource, occurredUtc ?? DateTime.UtcNow));
        row.Value = JsonSerializer.Serialize(state);
        row.UpdatedAt = DateTime.UtcNow;
        row.UpdatedByUserId = actor.Id;
        if (((DbContext)_db).Entry(row).State == EntityState.Detached) _db.SystemSettings.Add(row);
        await _db.SaveChangesAsync(ct);
    }
    private async Task CashierLock(Guid unit, CancellationToken ct)
    {
        var db = (DbContext)_db;
        if (db.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
        {
            long key = BitConverter.ToInt64(unit.ToByteArray(), 0);
            // Same venue lock as legacy bulk settlement and debt payment.
            await db.Database.ExecuteSqlInterpolatedAsync($"SELECT pg_advisory_xact_lock({key})", ct);
            await db.Database.ExecuteSqlInterpolatedAsync($"SELECT 1 FROM hospitality.bar_orders WHERE \"BusinessUnitId\" = {unit} AND \"PaidAmountTzs\" + \"DiscountTzs\" < \"TotalAmountTzs\" FOR UPDATE", ct);
        }
    }
    private static decimal CashierDue(BarOrder order, Dictionary<Guid, BarDebtorCredit> credits) =>
        Math.Max(0, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs - order.CashInTransitTzs -
            credits.Values.Where(c => c.OrderId == order.Id).Sum(c => c.Remaining + c.WrittenOff));

    public sealed record CashierCommand(Guid RequestId, string Operation, Guid? WaiterId = null, decimal Amount = 0,
        string? Method = null, string? Reference = null, Guid? AccountId = null, string? AccountName = null,
        List<Guid>? OrderIds = null, string? Reason = null, string? Type = null, Guid? ResourceId = null,
        bool Approve = false, string? Decision = null, string? Pin = null,
        decimal? ExpectedWaiterBalance = null, decimal? ExpectedAccountBalance = null);

    private static int BarSignedBillRoleRank(UserRole role) => role switch
    {
        UserRole.ExecutiveOwner => 0,
        UserRole.ManagingDirector => 1,
        UserRole.DirectorOfOperations => 2,
        UserRole.GroupBarManager => 3,
        UserRole.BarOperationsManager => 4,
        UserRole.BarSupervisor => 5,
        UserRole.DepartmentHead => 6,
        UserRole.MainStoreManager => 7,
        UserRole.AssetStoreKeeper => 8,
        UserRole.AccountantBilling => 9,
        UserRole.InventoryAuditor => 10,
        UserRole.SystemAdministrator => 11,
        UserRole.BarCashier => 12,
        UserRole.FrontBarBartender => 13,
        UserRole.KitchenChef => 14,
        UserRole.WaiterFloorStaff => 15,
        _ => 20
    };

    private static string BarSignedBillRoleLabel(UserRole role) => role switch
    {
        UserRole.ExecutiveOwner => "Owner",
        UserRole.ManagingDirector => "Managing Director",
        UserRole.DirectorOfOperations => "Director",
        UserRole.GroupBarManager => "Group Manager",
        UserRole.BarOperationsManager => "Manager",
        UserRole.BarSupervisor => "Supervisor",
        UserRole.DepartmentHead => "Department Head",
        UserRole.MainStoreManager => "Storekeeper",
        UserRole.AssetStoreKeeper => "Asset Storekeeper",
        UserRole.AccountantBilling => "Accountant",
        UserRole.InventoryAuditor => "Auditor",
        UserRole.SystemAdministrator => "Admin",
        UserRole.BarCashier => "Cashier",
        UserRole.FrontBarBartender => "Bartender",
        UserRole.KitchenChef => "Kitchen",
        UserRole.WaiterFloorStaff => "Waiter",
        _ => "Staff"
    };

    private async Task<List<EmployeeUser>> LoadBarSignedBillStaffAsync(Guid unit, CancellationToken ct) =>
        (await _db.Users.AsNoTracking()
            .Where(u => u.AccountStatus == AccountStatus.Active && !u.IsLocked &&
                (u.Scope == UserScope.Global || u.BusinessUnitId == unit || u.AdditionalBusinessUnitIdsCsv != null))
            .ToListAsync(ct))
        .Where(u => u.Scope == UserScope.Global || u.GetAllBusinessUnitIds().Contains(unit))
        .OrderBy(u => BarSignedBillRoleRank(u.Role))
        .ThenBy(u => u.FullName)
        .ToList();

    [HttpPost("controls/{unit:guid}/cashier/workspace")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> CashierWorkspace(Guid unit, CancellationToken ct)
    {
        var actor = await Staff(unit);
        if (!CashierOperator(actor)) return Forbid();
        return Ok(await BuildCashierWorkspace(unit, actor, ct));
    }

    private async Task<object> BuildCashierWorkspace(Guid unit, EmployeeUser actor, CancellationToken ct)
    {
        var (_, state) = await CashierState(unit, ct);
        var credits = await Credits(unit, ct);
        var venueStaff = await LoadBarSignedBillStaffAsync(unit, ct);
        var staff = venueStaff.Where(u => u.GetAllAssignedRoles().Contains(UserRole.WaiterFloorStaff)).ToList();
        var today = DateTime.UtcNow.AddHours(3).Date.AddHours(-3);
        // Every unsettled bill is included even when created before today.
        var orders = await _db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit && o.Status != BarOrderStatus.Voided &&
            (o.CreatedAt >= today || o.TotalAmountTzs > o.DiscountTzs + o.PaidAmountTzs)).OrderBy(o => o.CreatedAt).ToListAsync(ct);
        var creditOrderIds = credits.Values.Select(c => c.OrderId).Distinct().ToList();
        var creditNumbers = await _db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit && creditOrderIds.Contains(o.Id))
            .ToDictionaryAsync(o => o.Id, o => o.ReceiptNumber ?? o.OrderNumber, ct);
        var names = new List<(Guid Id, string Name, bool IsStaff, string? Role, string? RoleLabel)>();
        // Project every active bar-related staff member (bosses through waiters) as a default signed-bill account.
        foreach (var member in venueStaff)
        {
            var existingAcc = state.Accounts.FirstOrDefault(a =>
                a.Id == member.Id || a.Name.Equals(member.FullName, StringComparison.OrdinalIgnoreCase));
            var legacyCredit = credits.FirstOrDefault(c =>
                c.Value.AccountId == member.Id || c.Value.Name.Equals(member.FullName, StringComparison.OrdinalIgnoreCase));
            var resolvedId = existingAcc?.Id ?? legacyCredit.Value?.AccountId ?? (legacyCredit.Value != null ? legacyCredit.Key : member.Id);
            if (!names.Any(n => n.Id == resolvedId || n.Name.Equals(member.FullName, StringComparison.OrdinalIgnoreCase)))
                names.Add((resolvedId, member.FullName, true, member.Role.ToString(), BarSignedBillRoleLabel(member.Role)));
        }
        foreach (var acc in state.Accounts)
            if (!names.Any(a => a.Id == acc.Id || a.Name.Equals(acc.Name, StringComparison.OrdinalIgnoreCase)))
                names.Add((acc.Id, acc.Name, false, null, null));
        foreach (var credit in credits.Values)
            if (!names.Any(a => credit.AccountId == a.Id || a.Name.Equals(credit.Name, StringComparison.OrdinalIgnoreCase)))
                names.Add((credit.AccountId ?? credits.First(c => c.Value == credit).Key, credit.Name, false, null, null));
        var requests = CashierManager(actor) ? state.Requests : state.Requests.Where(r => r.RequestedBy == actor.Id).ToList();
        var receipts = CashierManager(actor) ? state.Receipts : state.Receipts.Where(r => r.CashierId == actor.Id).ToList();
        var payments = await (from p in _db.BarOrderPayments.AsNoTracking()
            join o in _db.BarOrders.AsNoTracking() on p.BarOrderId equals o.Id
            where p.BusinessUnitId == unit && !p.IsReversed && (CashierManager(actor) || p.CashierUserId == actor.Id)
            orderby p.PaidAt descending
            select new { p.Id, number = o.ReceiptNumber ?? o.OrderNumber, method = p.PaymentMethod, amount = p.AmountTzs }).Take(1000).ToListAsync(ct);
        var orderIds = orders.Select(o => o.Id).ToList();
        var items = await _db.BarOrderItems.AsNoTracking().Where(i => orderIds.Contains(i.BarOrderId) && !i.IsVoided)
            .Select(i => new { i.BarOrderId, i.ItemName, i.Quantity, i.LineTotalTzs }).ToListAsync(ct);
        var syncedOrders = await _db.BarOfflineSyncRecords.AsNoTracking().Where(r => r.BusinessUnitId == unit &&
            (r.OperationType == "TabOrder" || r.OperationType == "CashOrder") && r.ResultEntityId != null)
            .ToDictionaryAsync(r => r.ClientTransactionId, r => r.ResultEntityId, ct);
        return new
        {
            actor = new { actor.Id, actor.FullName, isManager = CashierManager(actor) },
            waiters = staff.Select(w => new { w.Id, name = w.FullName,
                total = orders.Where(o => o.WaiterUserId == w.Id).Sum(o => Math.Max(0, o.TotalAmountTzs - o.DiscountTzs)),
                remaining = orders.Where(o => o.WaiterUserId == w.Id).Sum(o => CashierDue(o, credits)) -
                    state.Submissions.Where(s => s.WaiterId == w.Id && s.Status is "Open" or "PendingReview").Sum(s => s.Entries.Sum(e => e.Unallocated)) }),
            bills = orders.Select(o => new { o.Id, number = o.ReceiptNumber ?? o.OrderNumber, waiterId = o.WaiterUserId,
                waiterName = o.WaiterName, table = o.TableOrTabLabel, o.CreatedAt,
                total = o.TotalAmountTzs - o.DiscountTzs, remaining = CashierDue(o, credits),
                items = items.Where(i => i.BarOrderId == o.Id),
                pendingSigned = state.Requests.Any(r => r.Type == "SignedBill" && r.Status == "Pending" && r.OrderIds.Contains(o.Id)) }),
            accounts = names.Select(a => new { a.Id, a.Name, a.IsStaff, a.Role, a.RoleLabel,
                total = credits.Values.Where(c => c.AccountId == a.Id || (c.AccountId == null && c.Name.Equals(a.Name, StringComparison.OrdinalIgnoreCase))).Sum(c => c.Remaining),
                bills = credits.Where(c => c.Value.AccountId == a.Id || (c.Value.AccountId == null && c.Value.Name.Equals(a.Name, StringComparison.OrdinalIgnoreCase)))
                    .Select(c => new { id = c.Key, c.Value.OrderId, number = creditNumbers.GetValueOrDefault(c.Value.OrderId, c.Value.OrderId.ToString()),
                        c.Value.Original, c.Value.Remaining, c.Value.CreatedAt, c.Value.WrittenOff }) }),
            requests, receipts, payments, submissions = state.Submissions.Where(s => CashierManager(actor) || s.CashierId == actor.Id),
            closures = state.Closures.Where(c => c.CashierId == actor.Id),
            audit = state.Audit.Where(a => CashierManager(actor) || a.ActorId == actor.Id).OrderByDescending(a => a.CreatedAt),
            appliedCommands = state.AppliedCommands, syncedOrders, snapshotAt = DateTime.UtcNow
        };
    }

    [HttpPost("controls/{unit:guid}/cashier/bill")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> CashierBill(Guid unit, CashierCommand input, CancellationToken ct)
    {
        if (!CashierOperator(await Staff(unit))) return Forbid();
        var bill = await _db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit && o.Id == input.ResourceId)
            .Select(o => new { o.Id, number = o.ReceiptNumber ?? o.OrderNumber, o.WaiterName,
                items = o.Items.Where(i => !i.IsVoided).Select(i => new { i.ItemName, i.Quantity, i.LineTotalTzs }),
                total = o.TotalAmountTzs - o.DiscountTzs, o.PaidAmountTzs }).SingleOrDefaultAsync(ct);
        return bill == null ? NotFound() : Ok(bill);
    }

    [HttpPost("controls/{unit:guid}/cashier/command")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> CashierExecute(Guid unit, CashierCommand input, CancellationToken ct)
    {
        var actor = await Staff(unit);
        await RequireDuty(unit);
        return await CashierExecuteCore(unit, input, actor, ct);
    }

    private async Task<IActionResult> CashierExecuteCore(Guid unit, CashierCommand input, EmployeeUser actor,
        CancellationToken ct, bool verifiedOfflineGrant = false, DateTime? occurredUtc = null)
    {
        if (!CashierOperator(actor)) return Forbid();
        if (actor.IsLocked || actor.IsBarDutyBlocked || actor.AccountStatus != AccountStatus.Active ||
            (actor.Scope != UserScope.Global && !actor.GetAllBusinessUnitIds().Contains(unit))) return Forbid();
        var eventTime = occurredUtc ?? DateTime.UtcNow;
        if (input.RequestId == Guid.Empty) return BadRequest(new { error = "A request identifier is required." });
        if (input.Reference?.Length > 120) return BadRequest(new { error = "Reference is optional; when supplied, use at most 120 characters." });
        var db = (DbContext)_db;
        await using var tx = db.Database.CurrentTransaction != null ? null : db.Database.IsRelational()
            ? await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct)
            : await db.Database.BeginTransactionAsync(ct);
        await CashierLock(unit, ct);
        var (row, state) = await CashierState(unit, ct);
        var marker = "bar.cashier-command." + input.RequestId.ToString("N");
        var previous = await _db.SystemSettings.AsNoTracking().SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == marker, ct);
        if (previous != null)
        {
            if (previous.UpdatedByUserId != actor.Id) return Forbid();
            return Ok(JsonSerializer.Deserialize<JsonElement>(previous.Value));
        }
        var credits = await Credits(unit, ct);
        if (input.ResourceId.HasValue && input.Type == "DebtWriteOff" && state.AccountAliases.TryGetValue(input.ResourceId.Value, out var aliasResource))
            input = input with { ResourceId = aliasResource };
        var orderQuery = _db.BarOrders.Where(o => o.BusinessUnitId == unit && o.Status != BarOrderStatus.Voided);
        if (input.Operation is "AddPayment" or "SignBills" or "FinishSubmission")
            orderQuery = orderQuery.Where(o => o.WaiterUserId == input.WaiterId && o.TotalAmountTzs > o.DiscountTzs + o.PaidAmountTzs + o.CashInTransitTzs);
        else if (input.Operation == "PayDebt")
        {
            var ids = credits.Values.Where(c => c.Remaining > 0).Select(c => c.OrderId).Distinct().ToList();
            orderQuery = orderQuery.Where(o => ids.Contains(o.Id));
        }
        else if (input.Operation == "Decide")
        {
            var approval = state.Requests.SingleOrDefault(r => r.Id == input.ResourceId);
            if (approval?.Type == "Difference")
            {
                var waiter = state.Submissions.Single(s => s.Id == approval.SubmissionId).WaiterId;
                orderQuery = orderQuery.Where(o => o.WaiterUserId == waiter && o.TotalAmountTzs > o.DiscountTzs + o.PaidAmountTzs + o.CashInTransitTzs);
            }
            else if (approval?.Type == "SignedBill") orderQuery = orderQuery.Where(o => approval.OrderIds.Contains(o.Id));
            else if (approval?.Type == "PaymentReversal")
            {
                var id = await _db.BarOrderPayments.Where(p => p.BusinessUnitId == unit && p.Id == approval.ResourceId).Select(p => p.BarOrderId).SingleOrDefaultAsync(ct);
                orderQuery = orderQuery.Where(o => o.Id == id);
            }
            else orderQuery = orderQuery.Where(o => o.Id == (approval == null ? null : approval.ResourceId));
        }
        else orderQuery = orderQuery.Where(o => o.Id == input.ResourceId);
        var orders = await orderQuery.Include(o => o.Items).Include(o => o.Tickets).Include(o => o.Payments)
            .OrderBy(o => o.CreatedAt).ThenBy(o => o.Id).ToListAsync(ct);
        object result;
        List<EmployeeUser>? venueStaffCache = null;
        async Task<List<EmployeeUser>> VenueStaffAsync() => venueStaffCache ??= await LoadBarSignedBillStaffAsync(unit, ct);
        async Task<CashierAccount> AccountAsync()
        {
            if (input.AccountId.HasValue)
            {
                var target = state.AccountAliases.GetValueOrDefault(input.AccountId.Value, input.AccountId.Value);
                var known = state.Accounts.SingleOrDefault(a => a.Id == target);
                if (known != null) return known;
                var legacy = credits.FirstOrDefault(c => c.Key == input.AccountId || c.Value.AccountId == input.AccountId);
                if (legacy.Value != null)
                {
                    var imported = new CashierAccount(input.AccountId.Value, legacy.Value.Name);
                    state.Accounts.Add(imported); return imported;
                }
                var member = (await VenueStaffAsync()).FirstOrDefault(u => u.Id == target);
                if (member != null)
                {
                    var byName = state.Accounts.FirstOrDefault(a => a.Name.Equals(member.FullName, StringComparison.OrdinalIgnoreCase));
                    if (byName != null) { state.AccountAliases[member.Id] = byName.Id; return byName; }
                    var staffAcc = new CashierAccount(member.Id, member.FullName);
                    state.Accounts.Add(staffAcc); return staffAcc;
                }
                throw new InvalidOperationException("Account not found. Refresh and select an account.");
            }
            var name = CashierRules.AccountName(input.AccountName);
            var account = state.Accounts.FirstOrDefault(a => a.Name.Equals(name, StringComparison.OrdinalIgnoreCase));
            if (account != null) { state.AccountAliases[input.RequestId] = account.Id; return account; }
            var staffMatch = (await VenueStaffAsync()).FirstOrDefault(u => u.FullName.Equals(name, StringComparison.OrdinalIgnoreCase));
            if (staffMatch != null)
            {
                account = new(staffMatch.Id, staffMatch.FullName); state.Accounts.Add(account);
                state.AccountAliases[input.RequestId] = account.Id; return account;
            }
            account = new(input.RequestId, name); state.Accounts.Add(account);
            state.AccountAliases[input.RequestId] = account.Id; return account;
        }
        CashierSubmission Submission()
        {
            var waiter = input.WaiterId ?? throw new InvalidOperationException("Select a waiter.");
            var other = state.Submissions.FirstOrDefault(s => s.WaiterId == waiter && s.Status is "Open" or "PendingReview");
            if (other != null)
            {
                if (other.CashierId != actor.Id) throw new InvalidOperationException("Another cashier has an open submission for this waiter.");
                if (other.Status != "Open") throw new InvalidOperationException("This submission awaits manager review.");
                return other;
            }
            var name = orders.FirstOrDefault(o => o.WaiterUserId == waiter)?.WaiterName;
            if (name == null) throw new InvalidOperationException("This waiter has no bills at this venue.");
            var created = new CashierSubmission { Id = input.RequestId, CreatedAt = eventTime, WaiterId = waiter, WaiterName = name, CashierId = actor.Id, CashierName = actor.FullName };
            state.Submissions.Add(created); return created;
        }
        CashierReceipt Receipt(string kind, string method, decimal amount, string? account = null, Guid? accountId = null,
            CashierSubmission? submission = null, decimal unallocated = 0)
        {
            var receipt = new CashierReceipt(input.RequestId, input.RequestId, actor.Id, actor.FullName, submission?.WaiterId,
                submission?.WaiterName, kind, method, amount, string.IsNullOrWhiteSpace(input.Reference) ? null : input.Reference.Trim(),
                account, eventTime, submission?.Id, unallocated, accountId);
            state.Receipts.Add(receipt); submission?.Entries.Add(receipt); return receipt;
        }
        CashierApproval Request(string type, decimal amount, string reason, CashierSubmission? submission = null,
            Guid? accountId = null, List<Guid>? ids = null)
        {
            var request = new CashierApproval { Id = input.RequestId, CreatedAt = eventTime, ClientRequestId = input.RequestId, Type = type, Amount = amount,
                Reason = reason, RequestedBy = actor.Id, RequestedByName = actor.FullName, SubmissionId = submission?.Id,
                ResourceId = input.ResourceId, AccountId = accountId, OrderIds = ids ?? [] };
            state.Requests.Add(request); return request;
        }
        switch (input.Operation)
        {
            case "CreateAccount": result = new { success = true, account = await AccountAsync() }; break;
            case "AddPayment":
            {
                if (!CashierRules.IsAmount(input.Amount)) return BadRequest(new { error = "Enter a positive amount with at most two decimals." });
                var method = CashierRules.PaymentMethod(input.Method);
                var submission = Submission();
                if (input.ExpectedWaiterBalance.HasValue && input.ExpectedWaiterBalance.Value !=
                    orders.Where(o => o.WaiterUserId == submission.WaiterId).Sum(o => CashierDue(o, credits)) - submission.Entries.Sum(e => e.Unallocated))
                    return Conflict(new { error = "Waiter balance changed on another terminal. Reconcile the saved local submission." });
                var reserved = state.Requests.Where(r => r.Type == "SignedBill" && r.Status == "Pending").SelectMany(r => r.OrderIds).ToHashSet();
                var due = orders.Where(o => o.WaiterUserId == submission.WaiterId && CashierDue(o, credits) > 0 && !reserved.Contains(o.Id)).ToList();
                var remaining = input.Amount;
                var index = 0;
                foreach (var order in due)
                {
                    var amount = Math.Min(remaining, CashierDue(order, credits));
                    if (amount <= 0) break;
                    var paymentKey = $"cashier-{input.RequestId:N}-{index}";
                    await _mediator.Send(new RecordBarOrderPaymentCommand(order.Id, amount, method,
                        index == 0 ? input.Reference : null, actor.Id, paymentKey), ct);
                    (await _db.BarOrderPayments.SingleAsync(p => p.ClientRequestId == paymentKey && p.BusinessUnitId == unit, ct)).PaidAt = eventTime;
                    index++;
                    remaining -= amount;
                }
                // A genuine excess is recorded as unallocated money, never as a fictitious sale/payment.
                var receipt = Receipt("WaiterPayment", method, input.Amount, submission: submission, unallocated: remaining);
                result = new { success = true, receipt }; break;
            }
            case "SignBills":
            {
                var submission = Submission();
                var ids = input.OrderIds?.Distinct().ToList() ?? [];
                if (ids.Count == 0) return BadRequest(new { error = "Select the actual signed bills." });
                var bills = orders.Where(o => ids.Contains(o.Id) && o.WaiterUserId == submission.WaiterId && CashierDue(o, credits) > 0).ToList();
                if (bills.Count != ids.Count || state.Requests.Any(r => r.Type == "SignedBill" && r.Status == "Pending" && r.OrderIds.Intersect(ids).Any()))
                    return Conflict(new { error = "A selected bill is unavailable or already awaiting approval." });
                var account = await AccountAsync();
                result = new { success = true, request = Request("SignedBill", bills.Sum(o => CashierDue(o, credits)),
                    "Signed bills → " + account.Name, submission, account.Id, ids) }; break;
            }
            case "PayDebt":
            {
                if (!CashierRules.IsAmount(input.Amount)) return BadRequest(new { error = "Enter a positive payment amount." });
                var method = CashierRules.PaymentMethod(input.Method);
                var account = await AccountAsync();
                var debts = credits.Where(c => c.Value.AccountId == account.Id || (c.Value.AccountId == null && c.Value.Name.Equals(account.Name, StringComparison.OrdinalIgnoreCase)))
                    .Where(c => c.Value.Remaining > 0).OrderBy(c => c.Value.CreatedAt).ThenBy(c => c.Key).ToList();
                if (input.ExpectedAccountBalance.HasValue && input.ExpectedAccountBalance != debts.Sum(c => c.Value.Remaining))
                    return Conflict(new { error = "Account balance changed on another terminal. Reconcile the saved local payment." });
                if (input.Amount > debts.Sum(c => c.Value.Remaining)) return Conflict(new { error = "Payment exceeds account debt. Refresh the balance." });
                decimal left = input.Amount; int index = 0;
                foreach (var debt in debts)
                {
                    var amount = Math.Min(left, debt.Value.Remaining);
                    if (amount == 0) break;
                    await _mediator.Send(new RecordBarOrderPaymentCommand(debt.Value.OrderId, amount, method,
                        index == 0 ? input.Reference : null, actor.Id, $"debt-{input.RequestId:N}-{index++}", DebtorCreditId: debt.Key), ct);
                    var paymentKey = $"debt-{input.RequestId:N}-{index - 1}";
                    var paymentId = await _db.BarOrderPayments.Where(p => p.BusinessUnitId == unit && p.ClientRequestId == paymentKey).Select(p => p.Id).SingleAsync(ct);
                    (await _db.BarOrderPayments.SingleAsync(p => p.Id == paymentId, ct)).PaidAt = eventTime;
                    state.DebtAllocations.Add(new(paymentId, debt.Key, account.Id, amount));
                    var setting = await _db.SystemSettings.SingleAsync(s => s.BusinessUnitId == unit && s.Category == "BarDebtorCredit" && s.Key == debt.Key.ToString(), ct);
                    setting.Value = JsonSerializer.Serialize(debt.Value with { Remaining = debt.Value.Remaining - amount, AccountId = account.Id });
                    setting.UpdatedAt = DateTime.UtcNow; setting.UpdatedByUserId = actor.Id;
                    // Each allocation must be visible to the next payment-handler invocation in this transaction.
                    await _db.SaveChangesAsync(ct); left -= amount;
                }
                result = new { success = true, receipt = Receipt("DebtPayment", method, input.Amount, account.Name, account.Id),
                    remaining = debts.Sum(c => c.Value.Remaining) - input.Amount }; break;
            }
            case "FinishSubmission":
            {
                var submission = Submission();
                if (submission.Entries.Count == 0) return BadRequest(new { error = "Record a submission before finishing." });
                if (state.Requests.Any(r => r.SubmissionId == submission.Id && r.Status == "Pending"))
                    return Conflict(new { error = "Resolve manager approvals before finishing this submission." });
                var difference = CashierRules.Difference(orders.Where(o => o.WaiterUserId == submission.WaiterId).Sum(o => CashierDue(o, credits)),
                    submission.Entries.Sum(e => e.Unallocated));
                submission.Difference = difference;
                if (difference != 0)
                {
                    if (string.IsNullOrWhiteSpace(input.Reason))
                        return Ok(new { success = false, requiresReason = true, difference });
                    submission.Status = "PendingReview";
                    var request = Request("Difference", difference, input.Reason.Trim(), submission);
                    request.ExpectedDifference = difference;
                }
                else { submission.Status = "Confirmed"; submission.ClosedAt = eventTime; }
                result = new { success = true, submission, difference }; break;
            }
            case "Request":
            {
                var allowed = new[] { "Expense", "Discount", "Correction", "CancelBill", "PaymentReversal", "DebtWriteOff" };
                if (!allowed.Contains(input.Type) || string.IsNullOrWhiteSpace(input.Reason) || input.Reason.Trim().Length > 500)
                    return BadRequest(new { error = "Choose a request type and enter a reason (maximum 500 characters)." });
                if (input.Type is "Expense" or "Discount" or "Correction" or "DebtWriteOff" && !CashierRules.IsAmount(input.Amount))
                    return BadRequest(new { error = "Enter a positive amount." });
                if (input.Type != "Expense" && !input.ResourceId.HasValue) return BadRequest(new { error = "Select the affected bill, payment or account." });
                if (input.Type is "Discount" or "Correction" or "CancelBill" && !orders.Any(o => o.Id == input.ResourceId)) return NotFound();
                if (input.Type == "PaymentReversal" && !await _db.BarOrderPayments.AnyAsync(p => p.BusinessUnitId == unit && p.Id == input.ResourceId, ct)) return NotFound();
                if (input.Type == "DebtWriteOff" && !state.Accounts.Any(a => a.Id == input.ResourceId))
                {
                    var legacy = credits.FirstOrDefault(c => c.Key == input.ResourceId || c.Value.AccountId == input.ResourceId);
                    if (legacy.Value != null)
                        state.Accounts.Add(new(input.ResourceId!.Value, legacy.Value.Name));
                    else
                    {
                        var member = (await VenueStaffAsync()).FirstOrDefault(u => u.Id == input.ResourceId);
                        if (member == null) return NotFound();
                        state.Accounts.Add(new(member.Id, member.FullName));
                    }
                }
                result = new { success = true, request = Request(input.Type!, input.Amount, input.Reason.Trim()) }; break;
            }
            case "Decide":
            {
                if (!CashierManager(actor)) return Forbid();
                var request = state.Requests.SingleOrDefault(r => r.Id == input.ResourceId);
                if (request == null) return NotFound();
                if (request.RequestedBy == actor.Id) return Forbid();
                if (request.Status != "Pending") return Conflict(new { error = "This request has already been decided." });
                if (string.IsNullOrWhiteSpace(input.Decision)) return BadRequest(new { error = "Enter the manager decision reason." });
                if (!verifiedOfflineGrant) await ConfirmAsync(unit, input.Pin, "CASHIER_APPROVAL", request.Id,
                    UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations);
                if (input.Approve) await ApplyCashierApproval(unit, request, state, orders, credits, actor, input, ct, verifiedOfflineGrant, eventTime);
                request.Status = input.Approve ? "Approved" : "Rejected";
                request.DecidedBy = actor.Id; request.DecidedByName = actor.FullName; request.DecidedAt = eventTime; request.Decision = input.Decision.Trim();
                if (!input.Approve && request.Type == "Difference")
                {
                    var submission = state.Submissions.Single(s => s.Id == request.SubmissionId); submission.Status = "Open";
                }
                result = new { success = true, request }; break;
            }
            case "PayExpense":
            {
                var request = state.Requests.SingleOrDefault(r => r.Id == input.ResourceId && r.RequestedBy == actor.Id && r.Type == "Expense");
                if (request == null) return NotFound();
                if (request.Status != "Approved") return Conflict(new { error = "Expense must be manager-approved and not already paid." });
                var method = CashierRules.PaymentMethod(input.Method);
                request.Status = "Paid";
                result = new { success = true, receipt = Receipt("Expense", method, request.Amount, request.Reason) }; break;
            }
            case "FinishWork":
            {
                if (state.Submissions.Any(s => s.CashierId == actor.Id && s.Status is "Open" or "PendingReview") ||
                    state.Requests.Any(r => r.RequestedBy == actor.Id && (r.Status == "Pending" || r.Type == "Expense" && r.Status == "Approved")))
                    return Conflict(new { error = "Resolve your open submissions, pending approvals and approved unpaid expenses first." });
                var from = state.Closures.Where(c => c.CashierId == actor.Id).Select(c => c.ToUtc).DefaultIfEmpty(DateTime.UtcNow.AddHours(3).Date.AddHours(-3)).Max();
                var close = new CashierWorkClose(input.RequestId, actor.Id, actor.FullName, from, eventTime);
                state.Closures.Add(close); result = new { success = true, close }; break;
            }
            default: return BadRequest(new { error = "Unknown cashier operation." });
        }
        state.AppliedCommands.Add(input.RequestId);
        await CashierSave(row, state, actor, input.Operation, input.RequestId, ct, eventTime);
        _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarCashierCommand", Key = marker,
            Value = JsonSerializer.Serialize(result), UpdatedByUserId = actor.Id, DataType = "Json" });
        await _db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        return Ok(result);
    }

    private async Task ApplyCashierApproval(Guid unit, CashierApproval request, CashierWorkflow state, List<BarOrder> orders,
        Dictionary<Guid, BarDebtorCredit> credits, EmployeeUser actor, CashierCommand input, CancellationToken ct,
        bool verifiedOfflineGrant = false, DateTime? occurredUtc = null)
    {
        var eventTime = occurredUtc ?? DateTime.UtcNow;
        switch (request.Type)
        {
            case "SignedBill":
            {
                var submission = state.Submissions.Single(s => s.Id == request.SubmissionId);
                var account = state.Accounts.Single(a => a.Id == request.AccountId);
                var bills = orders.Where(o => request.OrderIds.Contains(o.Id) && o.WaiterUserId == submission.WaiterId).ToList();
                if (bills.Count != request.OrderIds.Count || bills.Sum(o => CashierDue(o, credits)) != request.Amount || bills.Any(o => CashierDue(o, credits) <= 0))
                    throw new InvalidOperationException("Bills changed since this request. Reject and ask the cashier to resubmit.");
                foreach (var bill in bills)
                {
                    var credit = new BarDebtorCredit(bill.Id, account.Name, CashierDue(bill, credits), CashierDue(bill, credits), eventTime, account.Id);
                    _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarDebtorCredit", Key = Guid.NewGuid().ToString(),
                        Value = JsonSerializer.Serialize(credit), UpdatedByUserId = actor.Id });
                }
                var receipt = new CashierReceipt(request.ClientRequestId, request.ClientRequestId, request.RequestedBy, request.RequestedByName,
                    submission.WaiterId, submission.WaiterName, "SignedBill", "Signed bill", request.Amount, null, account.Name, eventTime, submission.Id, AccountId: account.Id);
                state.Receipts.Add(receipt); submission.Entries.Add(receipt); break;
            }
            case "Difference":
            {
                var submission = state.Submissions.Single(s => s.Id == request.SubmissionId);
                var current = CashierRules.Difference(orders.Where(o => o.WaiterUserId == submission.WaiterId).Sum(o => CashierDue(o, credits)), submission.Entries.Sum(e => e.Unallocated));
                if (current != request.ExpectedDifference) throw new InvalidOperationException("Waiter balance changed. Reject and reconcile again.");
                submission.Status = "ConfirmedWithDifference"; submission.ClosedAt = eventTime; break;
            }
            case "Expense": break; // Approval authorizes payment; cashier separately confirms the actual payout.
            case "Discount":
            case "Correction":
            {
                var order = orders.Single(o => o.Id == request.ResourceId);
                if (request.Amount > CashierDue(order, credits)) throw new InvalidOperationException("Adjustment exceeds the unpaid amount.");
                order.DiscountTzs += request.Amount;
                order.PaymentStatus = order.PaidAmountTzs >= order.TotalAmountTzs - order.DiscountTzs ? BarPaymentStatus.Paid : order.PaymentStatus;
                order.UpdatedAt = DateTime.UtcNow; break;
            }
            case "CancelBill":
            {
                var order = orders.Single(o => o.Id == request.ResourceId);
                if (order.PaidAmountTzs > 0 || order.CashInTransitTzs > 0 || credits.Values.Any(c => c.OrderId == order.Id && c.Remaining > 0))
                    throw new InvalidOperationException("Reverse payments and resolve signed credit before cancellation.");
                foreach (var item in order.Items.Where(i => !i.IsVoided).ToList())
                {
                    var command = new VoidBarOrderItemCommand(order.Id, item.Id, request.Reason, input.Pin, actor.Id);
                    if (verifiedOfflineGrant) await new VoidBarOrderItemCommandHandler(_db).Handle(command, ct);
                    else await _mediator.Send(command, ct);
                }
                break;
            }
            case "PaymentReversal":
            {
                var payment = await _db.BarOrderPayments.SingleAsync(p => p.BusinessUnitId == unit && p.Id == request.ResourceId, ct);
                var order = orders.Single(o => o.Id == payment.BarOrderId);
                if (payment.CashierUserId == actor.Id) throw new InvalidOperationException("Another manager must authorize reversal of your own payment.");
                if (payment.IsReversed) throw new InvalidOperationException("Payment already reversed.");
                // Debt allocations require a debt-aware reversal to restore the correct receivable.
                var allocation = state.DebtAllocations.SingleOrDefault(a => a.PaymentId == payment.Id);
                var isDebt = payment.ClientRequestId?.StartsWith("debt-", StringComparison.Ordinal) == true;
                if (isDebt && allocation == null) throw new InvalidOperationException("The original debt allocation is unavailable; ask the accountant to reconcile it.");
                if (allocation != null)
                {
                    var creditRow = await _db.SystemSettings.SingleAsync(s => s.BusinessUnitId == unit && s.Category == "BarDebtorCredit" && s.Key == allocation.CreditId.ToString(), ct);
                    var credit = JsonSerializer.Deserialize<BarDebtorCredit>(creditRow.Value)!;
                    creditRow.Value = JsonSerializer.Serialize(credit with { Remaining = credit.Remaining + allocation.Amount });
                    creditRow.UpdatedAt = DateTime.UtcNow; creditRow.UpdatedByUserId = actor.Id;
                }
                payment.IsReversed = true; payment.ReversedByUserId = actor.Id; payment.ReversedAtUtc = DateTime.UtcNow; payment.ReversalReason = request.Reason;
                order.PaidAmountTzs -= payment.AmountTzs; order.Status = BarOrderStatus.Open;
                order.PaymentStatus = order.PaidAmountTzs > 0 ? BarPaymentStatus.PartiallyPaid : BarPaymentStatus.Unpaid;
                state.Receipts.Add(new CashierReceipt(Guid.NewGuid(), input.RequestId, payment.CashierUserId, payment.CashierName,
                    allocation == null ? order.WaiterUserId : null, allocation == null ? order.WaiterName : null,
                    allocation == null ? "WaiterPayment" : "DebtPayment", payment.PaymentMethod, -payment.AmountTzs,
                    "Reversal · " + payment.Id, allocation == null ? null : state.Accounts.FirstOrDefault(a => a.Id == allocation.AccountId)?.Name,
                    DateTime.UtcNow, AccountId: allocation?.AccountId));
                break;
            }
            case "DebtWriteOff":
            {
                var account = state.Accounts.SingleOrDefault(a => a.Id == request.ResourceId) ?? throw new InvalidOperationException("Account not found.");
                var debts = credits.Where(c => c.Value.AccountId == account.Id || c.Value.AccountId == null && c.Value.Name.Equals(account.Name, StringComparison.OrdinalIgnoreCase))
                    .OrderBy(c => c.Value.CreatedAt).ToList();
                if (request.Amount > debts.Sum(c => c.Value.Remaining)) throw new InvalidOperationException("Write-off exceeds the account balance.");
                var left = request.Amount;
                foreach (var debt in debts)
                {
                    var amount = Math.Min(left, debt.Value.Remaining);
                    var row = await _db.SystemSettings.SingleAsync(s => s.BusinessUnitId == unit && s.Category == "BarDebtorCredit" && s.Key == debt.Key.ToString(), ct);
                    row.Value = JsonSerializer.Serialize(debt.Value with { Remaining = debt.Value.Remaining - amount, WrittenOff = debt.Value.WrittenOff + amount });
                    row.UpdatedAt = DateTime.UtcNow; row.UpdatedByUserId = actor.Id; left -= amount;
                    if (left == 0) break;
                }
                break;
            }
        }
    }
}
