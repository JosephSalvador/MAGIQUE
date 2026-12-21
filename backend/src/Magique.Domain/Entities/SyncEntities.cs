namespace Magique.Domain.Entities;

public static class SyncDeliveryStates
{
    public const string Pending = "Pending";
    public const string Delivered = "Delivered";
    public const string Applied = "Applied";
    public const string Failed = "Failed";
    public const string DeadLettered = "DeadLettered";
}

public static class SyncInboxStatuses
{
    public const string Applied = "Applied";
    public const string DuplicateIgnored = "DuplicateIgnored";
    public const string ConflictResolved = "ConflictResolved";
    public const string Rejected = "Rejected";
    public const string Failed = "Failed";
}

public static class SyncOperations
{
    public const string Insert = "Insert";
    public const string Update = "Update";
    public const string Tombstone = "Tombstone";
}

public static class SyncNodeRoles
{
    public const string OnlineHub = "OnlineHub";
    public const string OfficeNode = "OfficeNode";
}

public static class SyncHealthStatuses
{
    public const string Idle = "Idle";
    public const string Syncing = "Syncing";
    public const string Healthy = "Healthy";
    public const string Degraded = "Degraded";
    public const string Offline = "Offline";
    public const string Disabled = "Disabled";
}

public sealed class SyncNode
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string NodeId { get; set; } = string.Empty;
    public string DisplayName { get; set; } = string.Empty;
    public string NodeRole { get; set; } = SyncNodeRoles.OfficeNode;
    public string AllowedBusinessUnitIdsCsv { get; set; } = string.Empty;
    public string SecretHash { get; set; } = string.Empty;
    public string SigningSecret { get; set; } = string.Empty;
    public bool IsActive { get; set; } = true;
    public DateTime? RevokedAtUtc { get; set; }
    public DateTime? LastSeenAtUtc { get; set; }
    public long LastPushAckSeq { get; set; }
    public long LastPullAckSeq { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAtUtc { get; set; } = DateTime.UtcNow;

    public IReadOnlySet<Guid> GetAllowedBusinessUnitIds()
    {
        var set = new HashSet<Guid>();
        if (string.IsNullOrWhiteSpace(AllowedBusinessUnitIdsCsv)) return set;
        foreach (var raw in AllowedBusinessUnitIdsCsv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
        {
            if (Guid.TryParse(raw, out var gid) && gid != Guid.Empty)
                set.Add(gid);
        }
        return set;
    }
}

public sealed class SyncOutboxEvent
{
    public long SequenceNumber { get; set; }
    public Guid EventId { get; set; } = Guid.NewGuid();
    public string OriginNodeId { get; set; } = string.Empty;
    public Guid? BusinessUnitId { get; set; }
    public int Priority { get; set; } = 3; // 1=IAM/Security, 2=Catalog/Master, 3=Transactions/Ledger, 4=Audit/Notifications
    public string EntityName { get; set; } = string.Empty;
    public string EntityId { get; set; } = string.Empty;
    public string Operation { get; set; } = SyncOperations.Insert;
    public long AggregateVersion { get; set; } = 1;
    public string PayloadJson { get; set; } = "{}";
    public string? DeltaJson { get; set; }
    public DateTime OccurredAtUtc { get; set; } = DateTime.UtcNow;
    public string DeliveryState { get; set; } = SyncDeliveryStates.Pending;
    public int AttemptCount { get; set; }
    public DateTime? NextRetryAtUtc { get; set; }
    public string? LastError { get; set; }
    public DateTime? DeliveredAtUtc { get; set; }
    public DateTime? AppliedAtUtc { get; set; }
}

public sealed class SyncInboxEvent
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid EventId { get; set; }
    public string SourceNodeId { get; set; } = string.Empty;
    public long SourceSequence { get; set; }
    public Guid? BusinessUnitId { get; set; }
    public string EntityName { get; set; } = string.Empty;
    public string EntityId { get; set; } = string.Empty;
    public string Operation { get; set; } = SyncOperations.Insert;
    public long AggregateVersion { get; set; } = 1;
    public string Status { get; set; } = SyncInboxStatuses.Applied;
    public string? ConflictResolution { get; set; }
    public string? ErrorMessage { get; set; }
    public DateTime ReceivedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? AppliedAtUtc { get; set; }
}

public sealed class SyncCheckpoint
{
    public string PeerNodeId { get; set; } = string.Empty;
    public long LastPushedOutboxSeq { get; set; }
    public long LastPulledRemoteSeq { get; set; }
    public DateTime? LastPushAtUtc { get; set; }
    public DateTime? LastPullAtUtc { get; set; }
    public DateTime? LastSuccessfulSyncAtUtc { get; set; }
    public DateTime? LastAttemptAtUtc { get; set; }
    public int ConsecutiveFailures { get; set; }
    public string? LastError { get; set; }
    public string Status { get; set; } = SyncHealthStatuses.Idle;
}

public sealed class SyncConflictRecord
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid EventId { get; set; }
    public string SourceNodeId { get; set; } = string.Empty;
    public Guid? BusinessUnitId { get; set; }
    public string EntityName { get; set; } = string.Empty;
    public string EntityId { get; set; } = string.Empty;
    public string Policy { get; set; } = string.Empty;
    public string WinningSide { get; set; } = string.Empty;
    public string Summary { get; set; } = string.Empty;
    public string? LocalSnapshotJson { get; set; }
    public string? IncomingPayloadJson { get; set; }
    public DateTime ResolvedAtUtc { get; set; } = DateTime.UtcNow;
}

public sealed class SyncAttachmentTransfer
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string StorageKey { get; set; } = string.Empty;
    public string StorageArea { get; set; } = "PrivateFiles"; // PrivateFiles | Uploads
    public Guid BusinessUnitId { get; set; }
    public string Sha256Hash { get; set; } = string.Empty;
    public string ContentType { get; set; } = "application/octet-stream";
    public long TotalBytes { get; set; }
    public string Direction { get; set; } = "Upload"; // Upload | Download
    public long TransferredBytes { get; set; }
    public string Status { get; set; } = "Pending"; // Pending | InProgress | Completed | Failed
    public int AttemptCount { get; set; }
    public DateTime? NextRetryAtUtc { get; set; }
    public string? LastError { get; set; }
    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAtUtc { get; set; } = DateTime.UtcNow;
    public DateTime? CompletedAtUtc { get; set; }
}
