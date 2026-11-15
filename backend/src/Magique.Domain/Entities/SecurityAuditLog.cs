using System.Security.Cryptography;
using System.Text;

namespace Magique.Domain.Entities;

public class SecurityAuditLog
{
    public const string GenesisHash = "0000000000000000000000000000000000000000000000000000000000000000";

    public Guid Id { get; set; } = Guid.NewGuid();
    public long SequenceNumber { get; set; } = 1;
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;

    // Cryptographic Hash Chaining (Blockchain-Style Tamper-Proof Audit Trail)
    public string PreviousHash { get; set; } = GenesisHash;
    public string CurrentHash { get; set; } = string.Empty;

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

    public static string ComputeHash(
        long sequenceNumber,
        string previousHash,
        DateTime timestamp,
        string action,
        string category,
        string? actorEmployeeCode,
        string resource,
        string? resourceId,
        bool isSuccess,
        string? metadataJson)
    {
        var rawPayload = FormattableString.Invariant(
            $"{sequenceNumber}|{previousHash}|{timestamp:O}|{action}|{category}|{actorEmployeeCode ?? ""}|{resource}|{resourceId ?? ""}|{isSuccess}|{metadataJson ?? ""}"
        );

        var bytes = SHA256.HashData(Encoding.UTF8.GetBytes(rawPayload));
        return Convert.ToHexString(bytes).ToLowerInvariant();
    }
}
