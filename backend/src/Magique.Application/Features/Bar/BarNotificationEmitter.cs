using Magique.Application.Common.Interfaces;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Bar;

/// <summary>
/// Centralized Bar Module Notification Router.
/// Maps every Bar operational, stock, guest, shift, and revenue-control event to its exact target roles
/// and 3-tier oversight scope (Exact Venue Staff/Manager + Category GroupBarManager + Global Executive).
/// </summary>
public static class BarNotificationEmitter
{
    public static Task NotifyNewOrderAsync(
        INotificationService? svc,
        Guid businessUnitId,
        Guid orderId,
        string orderNumber,
        string tableOrGuest,
        bool hasBarItems,
        bool hasKitchenItems,
        Guid? actorUserId,
        CancellationToken ct)
    {
        if (svc == null) return Task.CompletedTask;
        var roles = new List<UserRole>();
        if (hasBarItems)
        {
            roles.Add(UserRole.BarOperationsManager);
            roles.Add(UserRole.BarSupervisor);
        }
        if (hasKitchenItems) roles.Add(UserRole.KitchenChef);
        if (roles.Count == 0)
        {
            roles.Add(UserRole.BarOperationsManager);
            roles.Add(UserRole.BarSupervisor);
        }

        return svc.NotifyRolesAsync(
            roles: roles,
            businessUnitId: businessUnitId,
            type: "BAR_ORDER_NEW",
            severity: NotificationSeverity.Info,
            title: $"New Order {orderNumber}",
            message: $"Order queued for {tableOrGuest}.",
            targetModule: AppModule.BarInventory,
            targetTab: "tickets",
            entityId: orderId.ToString(),
            cancellationToken: ct,
            excludeActorUserId: actorUserId);
    }

    public static Task NotifyTicketIssuedAsync(
        INotificationService? svc,
        Guid recipientUserId,
        Guid businessUnitId,
        Guid orderId,
        string orderNumber,
        string stationName,
        CancellationToken ct)
    {
        if (svc == null || recipientUserId == Guid.Empty) return Task.CompletedTask;
        return svc.NotifyUserAsync(
            recipientUserId: recipientUserId,
            businessUnitId: businessUnitId,
            type: "BAR_TICKET_ISSUED",
            severity: NotificationSeverity.Info,
            title: $"Order Ready · {orderNumber}",
            message: $"{stationName} has issued items for order {orderNumber}. Ready for pickup.",
            targetModule: AppModule.BarInventory,
            targetTab: "orders",
            entityId: orderId.ToString(),
            cancellationToken: ct);
    }

    public static Task NotifyGuestPingAsync(
        INotificationService? svc,
        Guid businessUnitId,
        Guid tableId,
        string tableName,
        string pingType,
        CancellationToken ct)
    {
        if (svc == null) return Task.CompletedTask;
        bool isBill = pingType.Contains("bill", StringComparison.OrdinalIgnoreCase);
        var roles = isBill
            ? new[] { UserRole.WaiterFloorStaff, UserRole.BarCashier, UserRole.BarSupervisor }
            : new[] { UserRole.WaiterFloorStaff, UserRole.BarSupervisor };

        return svc.NotifyRolesAsync(
            roles: roles,
            businessUnitId: businessUnitId,
            type: "BAR_GUEST_PING",
            severity: NotificationSeverity.Warning,
            title: isBill ? $"Bill Requested · {tableName}" : $"Guest Calling · {tableName}",
            message: isBill
                ? $"Guest at {tableName} requested their bill."
                : $"Guest at {tableName} tapped Call Waiter ({pingType}).",
            targetModule: AppModule.BarInventory,
            targetTab: "floor",
            entityId: tableId.ToString(),
            cancellationToken: ct);
    }

    public static Task NotifyGuestFeedbackAsync(
        INotificationService? svc,
        Guid businessUnitId,
        Guid feedbackId,
        int rating,
        string? comment,
        CancellationToken ct)
    {
        if (svc == null) return Task.CompletedTask;
        bool isLow = rating <= 3;
        var roles = isLow
            ? new[] { UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager, UserRole.DirectorOfOperations }
            : new[] { UserRole.BarOperationsManager, UserRole.BarSupervisor };

        return svc.NotifyRolesAsync(
            roles: roles,
            businessUnitId: businessUnitId,
            type: "BAR_GUEST_FEEDBACK",
            severity: isLow ? NotificationSeverity.Warning : NotificationSeverity.Info,
            title: isLow ? $"Low Guest Rating ({rating}★)" : $"New Guest Feedback ({rating}★)",
            message: string.IsNullOrWhiteSpace(comment) ? $"A guest submitted a {rating}-star rating." : comment.Trim(),
            targetModule: AppModule.BarInventory,
            targetTab: "guests_offers",
            entityId: feedbackId.ToString(),
            cancellationToken: ct);
    }

    public static Task NotifyGrnSubmittedAsync(
        INotificationService? svc,
        Guid businessUnitId,
        Guid grnId,
        string grnRef,
        string supplierName,
        Guid? actorUserId,
        CancellationToken ct)
    {
        if (svc == null) return Task.CompletedTask;
        return svc.NotifyRolesAsync(
            roles: new[] { UserRole.BarOperationsManager, UserRole.MainStoreManager, UserRole.AccountantBilling },
            businessUnitId: businessUnitId,
            type: "BAR_GRN_SUBMITTED",
            severity: NotificationSeverity.Info,
            title: $"GRN Awaiting Review · {grnRef}",
            message: $"Stock delivery from {supplierName} was submitted for approval.",
            targetModule: AppModule.BarInventory,
            targetTab: "grn",
            entityId: grnId.ToString(),
            cancellationToken: ct,
            excludeActorUserId: actorUserId);
    }

    public static Task NotifyRestockRequestedAsync(
        INotificationService? svc,
        Guid businessUnitId,
        Guid transferId,
        string productName,
        int quantity,
        Guid? actorUserId,
        CancellationToken ct)
    {
        if (svc == null) return Task.CompletedTask;
        return svc.NotifyRolesAsync(
            roles: new[] { UserRole.MainStoreManager, UserRole.BarOperationsManager },
            businessUnitId: businessUnitId,
            type: "BAR_RESTOCK_REQUESTED",
            severity: NotificationSeverity.Info,
            title: $"Restock Requested · {productName}",
            message: $"Counter requested {quantity} unit(s) of {productName} from Main Store.",
            targetModule: AppModule.BarInventory,
            targetTab: "restock",
            entityId: transferId.ToString(),
            cancellationToken: ct,
            excludeActorUserId: actorUserId);
    }

    public static Task NotifyRestockFulfilledAsync(
        INotificationService? svc,
        Guid businessUnitId,
        Guid transferId,
        string productName,
        int quantity,
        Guid? actorUserId,
        CancellationToken ct)
    {
        if (svc == null) return Task.CompletedTask;
        return svc.NotifyRolesAsync(
            roles: new[] { UserRole.MainStoreManager, UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager },
            businessUnitId: businessUnitId,
            type: "BAR_RESTOCK_FULFILLED",
            severity: NotificationSeverity.Info,
            title: $"Stock Dispatched · {productName}",
            message: $"{quantity} unit(s) of {productName} dispatched from Main Store — confirm receipt.",
            targetModule: AppModule.BarInventory,
            targetTab: "receive_stock",
            entityId: transferId.ToString(),
            cancellationToken: ct,
            excludeActorUserId: actorUserId);
    }

    public static Task NotifyItemVoidedAsync(
        INotificationService? svc,
        Guid businessUnitId,
        Guid orderId,
        string itemName,
        string reason,
        Guid? actorUserId,
        CancellationToken ct)
    {
        if (svc == null) return Task.CompletedTask;
        return svc.NotifyRolesAsync(
            roles: new[] { UserRole.BarSupervisor, UserRole.BarOperationsManager, UserRole.GroupBarManager },
            businessUnitId: businessUnitId,
            type: "BAR_ITEM_VOIDED",
            severity: NotificationSeverity.Warning,
            title: $"Order Item Voided · {itemName}",
            message: string.IsNullOrWhiteSpace(reason) ? $"{itemName} was voided." : $"Reason: {reason.Trim()}",
            targetModule: AppModule.BarInventory,
            targetTab: "controls",
            entityId: orderId.ToString(),
            cancellationToken: ct,
            excludeActorUserId: actorUserId);
    }

    public static Task NotifyBreakageReportedAsync(
        INotificationService? svc,
        Guid businessUnitId,
        Guid breakageId,
        string productName,
        int qty,
        Guid? actorUserId,
        CancellationToken ct)
    {
        if (svc == null) return Task.CompletedTask;
        return svc.NotifyRolesAsync(
            roles: new[] { UserRole.BarSupervisor, UserRole.BarOperationsManager, UserRole.InventoryAuditor },
            businessUnitId: businessUnitId,
            type: "BAR_BREAKAGE_REPORTED",
            severity: NotificationSeverity.Warning,
            title: $"Breakage Logged · {productName}",
            message: $"{qty} unit(s) of {productName} reported as breakage/spoilage.",
            targetModule: AppModule.BarInventory,
            targetTab: "breakages",
            entityId: breakageId.ToString(),
            cancellationToken: ct,
            excludeActorUserId: actorUserId);
    }

    public static Task NotifyShiftHandoverAsync(
        INotificationService? svc,
        Guid businessUnitId,
        Guid shiftId,
        decimal cashVariance,
        int stockVarianceUnits,
        Guid? actorUserId,
        CancellationToken ct)
    {
        if (svc == null) return Task.CompletedTask;
        bool hasVariance = Math.Abs(cashVariance) > 0 || stockVarianceUnits != 0;
        var roles = hasVariance
            ? new[] { UserRole.BarOperationsManager, UserRole.GroupBarManager, UserRole.InventoryAuditor, UserRole.AccountantBilling }
            : new[] { UserRole.BarSupervisor, UserRole.BarOperationsManager };

        return svc.NotifyRolesAsync(
            roles: roles,
            businessUnitId: businessUnitId,
            type: hasVariance ? "BAR_SHIFT_VARIANCE" : "BAR_SHIFT_HANDOVER",
            severity: hasVariance ? NotificationSeverity.Critical : NotificationSeverity.Info,
            title: hasVariance ? "Shift Handover Variance Detected" : "Bar Shift Handover Completed",
            message: hasVariance
                ? $"Shift closed with cash variance {cashVariance:N0} and stock variance {stockVarianceUnits} unit(s)."
                : "Shift closed and handed over cleanly.",
            targetModule: AppModule.BarInventory,
            targetTab: "settlement",
            entityId: shiftId.ToString(),
            cancellationToken: ct,
            excludeActorUserId: actorUserId);
    }
}
