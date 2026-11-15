namespace Magique.Domain.Entities;

public class SecurityAuditLog
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;

    // Actor Identity
    public Guid? ActorUserId { get; set; }
    public string ActorEmployeeCode { get; set; } = string.Empty;
    public string ActorName { get; set; } = string.Empty;

    // Security Action & Category
    // Actions: LOGIN_SUCCESS, LOGIN_FAILURE, PIN_VERIFIED, PIN_FAILURE, ACCOUNT_LOCKED,
    //          ACCOUNT_UNLOCKED, STAFF_ACTIVATED, STAFF_REJECTED, CROSS_BUSINESS_BLOCKED, CHECKOUT_HANDSHAKE
    public string Action { get; set; } = string.Empty;
    public string Category { get; set; } = string.Empty; // AUTH, IAM, ASSETS, BAR, BILLING
    public string Resource { get; set; } = string.Empty; // User, Asset, BusinessUnit, Order, Invoice
    public string? ResourceId { get; set; }

    // Multi-Business Scoping
    public Guid? BusinessUnitId { get; set; }
    public string BusinessUnitName { get; set; } = string.Empty;

    // Network & Environment Telemetry (Anti-Spoofing & Forensic Detection)
    public string IpAddress { get; set; } = string.Empty;
    public string UserAgent { get; set; } = string.Empty;
    public bool IsSuccess { get; set; } = true;
    public string? FailureReason { get; set; }
    public string? MetadataJson { get; set; }
}
