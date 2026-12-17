using Magique.Application.Common.Interfaces;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Magique.Infrastructure.Notifications;

/// <summary>
/// Scheduled background sweeper that evaluates time-based operational triggers:
/// 1. Overdue Invoices (DueDate passed with open balance)
/// 2. Upcoming / Overdue Asset Preventive Maintenance (within 3 days)
/// 3. Pending Staff Registrations waiting in the Holding Queue
/// Uses daily DedupeKeys so alerts are never spammed repeatedly on the same day.
/// </summary>
public class NotificationSchedulerService : BackgroundService
{
    private static readonly TimeSpan InitialDelay = TimeSpan.FromSeconds(20);
    private static readonly TimeSpan SweepInterval = TimeSpan.FromMinutes(30);

    private readonly IServiceScopeFactory _scopeFactory;
    private readonly ILogger<NotificationSchedulerService> _logger;

    public NotificationSchedulerService(
        IServiceScopeFactory scopeFactory,
        ILogger<NotificationSchedulerService> logger)
    {
        _scopeFactory = scopeFactory;
        _logger = logger;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        try
        {
            await Task.Delay(InitialDelay, stoppingToken);
        }
        catch (OperationCanceledException)
        {
            return;
        }

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                await RunSweepAsync(stoppingToken);
            }
            catch (OperationCanceledException)
            {
                break;
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Scheduled notification sweep encountered an error.");
            }

            try
            {
                await Task.Delay(SweepInterval, stoppingToken);
            }
            catch (OperationCanceledException)
            {
                break;
            }
        }
    }

    public async Task RunSweepAsync(CancellationToken cancellationToken)
    {
        using var scope = _scopeFactory.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<IMagiqueDbContext>();
        var notificationService = scope.ServiceProvider.GetRequiredService<INotificationService>();

        var now = DateTime.UtcNow;
        var todayKey = now.ToString("yyyy-MM-dd");

        // 1. Overdue Invoices
        var openInvoices = await db.Invoices
            .AsNoTracking()
            .Include(i => i.Items)
            .Include(i => i.Payments)
            .Include(i => i.ClientProfile)
            .Where(i => i.DueDate < now &&
                        i.Status != InvoiceStatus.Paid &&
                        i.Status != InvoiceStatus.Draft &&
                        i.Status != InvoiceStatus.ProForma &&
                        i.Status != InvoiceStatus.Cancelled)
            .ToListAsync(cancellationToken);

        foreach (var inv in openInvoices)
        {
            if (inv.BalanceDue <= 0) continue;

            var clientName = inv.ClientProfile?.Name ?? inv.WalkInClientName ?? "Client";
            await notificationService.NotifyRolesAsync(
                roles: new[] { UserRole.ManagingDirector, UserRole.AccountantBilling },
                businessUnitId: inv.BusinessUnitId,
                type: "INVOICE_OVERDUE",
                severity: NotificationSeverity.Warning,
                title: $"Overdue invoice: {inv.InvoiceNumber}",
                message: $"{clientName} owes {inv.BalanceDue:N0} {inv.CurrencyCode} (due {inv.DueDate:yyyy-MM-dd}).",
                targetModule: AppModule.InvoiceManagement,
                targetTab: "overdue_invoices",
                entityId: inv.Id.ToString(),
                dedupeKey: $"INVOICE_OVERDUE:{inv.Id}:{todayKey}",
                cancellationToken: cancellationToken);
        }

        // 2. Upcoming / Overdue Asset Preventive Maintenance (next 3 days)
        var dueThreshold = now.AddDays(3);
        var dueSchedules = await db.PreventiveMaintenanceSchedules
            .AsNoTracking()
            .Where(s => s.IsActive && s.NextDueDate <= dueThreshold)
            .ToListAsync(cancellationToken);

        if (dueSchedules.Count > 0)
        {
            var assetIds = dueSchedules.Select(s => s.AssetItemId).Distinct().ToList();
            var assetsById = await db.Assets
                .AsNoTracking()
                .Where(a => assetIds.Contains(a.Id))
                .ToDictionaryAsync(a => a.Id, cancellationToken);

            foreach (var sched in dueSchedules)
            {
                assetsById.TryGetValue(sched.AssetItemId, out var asset);
                var isOverdue = sched.NextDueDate < now;
                var assetLabel = asset != null ? $"{asset.ShortTag} ({asset.Name})" : sched.AssetItemId.ToString();

                await notificationService.NotifyRolesAsync(
                    roles: new[] { UserRole.ManagingDirector, UserRole.AssetStoreKeeper, UserRole.DepartmentHead },
                    businessUnitId: asset?.BusinessUnitId,
                    type: "MAINTENANCE_DUE",
                    severity: isOverdue ? NotificationSeverity.Critical : NotificationSeverity.Warning,
                    title: isOverdue ? $"Maintenance overdue: {assetLabel}" : $"Maintenance due soon: {assetLabel}",
                    message: $"{sched.TaskTitle} scheduled for {sched.NextDueDate:yyyy-MM-dd}.",
                    targetModule: AppModule.AssetManagement,
                    targetTab: "maintenance",
                    entityId: sched.AssetItemId.ToString(),
                    dedupeKey: $"MAINTENANCE_DUE:{sched.Id}:{todayKey}",
                    cancellationToken: cancellationToken);
            }
        }

        // 3. Pending Staff in Holding Queue (ensures existing unapproved applicants trigger a daily reminder)
        var pendingUsers = await db.Users
            .AsNoTracking()
            .Where(u => u.AccountStatus == AccountStatus.PendingActivation)
            .ToListAsync(cancellationToken);

        foreach (var pending in pendingUsers)
        {
            await notificationService.NotifyRolesAsync(
                roles: new[] { UserRole.ManagingDirector, UserRole.SystemAdministrator },
                businessUnitId: null,
                type: "STAFF_REGISTERED",
                severity: NotificationSeverity.Warning,
                title: $"Pending staff activation: {pending.FullName}",
                message: $"{pending.EmployeeCode} ({pending.Email}) is awaiting administrative activation in the Holding Queue.",
                targetModule: AppModule.UsersAccess,
                targetTab: "holding_queue",
                entityId: pending.Id.ToString(),
                dedupeKey: $"STAFF_PENDING:{pending.Id}:{todayKey}",
                cancellationToken: cancellationToken);
        }
        // 4. Bar Guest Ping Escalations (unanswered Call Waiter / Bill Request > 3 minutes)
        var escalationThreshold = now.AddMinutes(-3);
        var overdueTables = await db.VenueTables
            .AsNoTracking()
            .Where(t => (t.WaiterCallRequested || t.BillRequested) &&
                        t.ServiceRequestedAtUtc != null &&
                        t.ServiceRequestedAtUtc <= escalationThreshold)
            .ToListAsync(cancellationToken);

        foreach (var tbl in overdueTables)
        {
            var reason = tbl.BillRequested ? "Bill request" : "Waiter call";
            await notificationService.NotifyRolesAsync(
                roles: new[] { UserRole.BarSupervisor, UserRole.BarOperationsManager },
                businessUnitId: tbl.BusinessUnitId,
                type: "BAR_GUEST_PING_ESCALATED",
                severity: NotificationSeverity.Critical,
                title: $"Escalated: {tbl.Label} waiting >3 min",
                message: $"{reason} at {tbl.Label} has not been attended yet.",
                targetModule: AppModule.BarInventory,
                targetTab: "floor",
                entityId: tbl.Id.ToString(),
                dedupeKey: $"BAR_PING_ESC:{tbl.Id}:{tbl.ServiceRequestedAtUtc:yyyyMMddHHmm}",
                cancellationToken: cancellationToken);
        }
    }
}
