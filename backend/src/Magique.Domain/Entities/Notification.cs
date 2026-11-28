using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class Notification
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid RecipientUserId { get; set; }
    public Guid? BusinessUnitId { get; set; }

    public string Type { get; set; } = string.Empty; // e.g. STAFF_REGISTERED, ACCOUNT_LOCKED, ASSET_DAMAGED, BAR_LOW_STOCK, INVOICE_OVERDUE
    public NotificationSeverity Severity { get; set; } = NotificationSeverity.Info;

    public string Title { get; set; } = string.Empty;
    public string Message { get; set; } = string.Empty;

    public AppModule TargetModule { get; set; } = AppModule.SystemHub;
    public string? TargetTab { get; set; } // e.g. "holding_queue", "locked_accounts", "repair_queue", "stock_alerts", "overdue_invoices"
    public string? EntityId { get; set; }
    public string? DedupeKey { get; set; }

    public bool IsRead { get; set; } = false;
    public DateTime? ReadAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public void MarkAsRead()
    {
        if (!IsRead)
        {
            IsRead = true;
            ReadAt = DateTime.UtcNow;
        }
    }
}

public class UserDeviceToken
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public string Token { get; set; } = string.Empty;
    public string Platform { get; set; } = "android"; // android, ios, web, windows, macos
    public string? DeviceName { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime LastSeenAt { get; set; } = DateTime.UtcNow;
}
