namespace Magique.Application.Common.Sync;

public sealed class SyncOptions
{
    public const string SectionName = "Sync";

    public bool Enabled { get; set; } = false;
    public string NodeId { get; set; } = "local-node";
    public string NodeRole { get; set; } = "OfficeNode"; // OnlineHub | OfficeNode
    public string RemoteBaseUrl { get; set; } = string.Empty;
    public string NodeSecret { get; set; } = string.Empty;
    public List<Guid> AllowedBusinessUnitIds { get; set; } = new();
    public int PollIntervalSeconds { get; set; } = 5;
    public int MaxBatchSize { get; set; } = 100;
    public int MaxRetryAttempts { get; set; } = 10;
    public int AttachmentChunkSizeBytes { get; set; } = 262_144; // 256 KB
    public bool AllowInsecureLocalTls { get; set; } = false;
    public int RequestTimeoutSeconds { get; set; } = 30;
}

public sealed record SyncEventDto(
    Guid EventId,
    string OriginNodeId,
    long SequenceNumber,
    Guid? BusinessUnitId,
    int Priority,
    string EntityName,
    string EntityId,
    string Operation,
    long AggregateVersion,
    string PayloadJson,
    string? DeltaJson,
    DateTime OccurredAtUtc
);

public sealed record SyncPushRequest(
    string SourceNodeId,
    List<SyncEventDto> Events
);

public sealed record SyncEventAckDto(
    Guid EventId,
    string Status, // Applied | DuplicateIgnored | ConflictResolved | Rejected | Failed
    string? Message = null,
    string? ConflictResolution = null
);

public sealed record SyncPushResponse(
    List<SyncEventAckDto> Acks,
    long ServerLatestOutboxSeq,
    DateTime ServerTimeUtc
);

public sealed record SyncPullResponse(
    List<SyncEventDto> Events,
    long NextCursorSeq,
    long ServerLatestOutboxSeq,
    bool HasMore,
    DateTime ServerTimeUtc
);

public sealed record SyncPullAckRequest(
    string NodeId,
    long AckedSeq
);

public sealed record SyncCycleResult(
    bool Succeeded,
    int PushedCount,
    int PulledCount,
    int FailedCount,
    int AttachmentsTransferred,
    string? Error = null
);

public sealed record SyncAttachmentMetaDto(
    Guid Id,
    string StorageKey,
    string StorageArea,
    Guid BusinessUnitId,
    string Sha256Hash,
    string ContentType,
    long TotalBytes,
    long TransferredBytes,
    string Status
);

public interface ISyncCoordinator
{
    Task<SyncCycleResult> RunSyncCycleOnceAsync(CancellationToken cancellationToken = default);
    void RequestImmediateSync();
}
