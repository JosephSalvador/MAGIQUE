using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Sync;
using Magique.Application.Features.Notifications;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Magique.Infrastructure.Sync;

/// <summary>
/// Outbound-only background synchronization coordinator running on OfficeNode servers.
/// Pushes local outbox events, pulls remote OnlineHub events, resumes chunked attachment transfers,
/// maintains durable checkpoints with exponential backoff, and notifies connected POS clients via SSE.
/// </summary>
public sealed class OfficeSyncBackgroundService : BackgroundService, ISyncCoordinator
{
    private readonly IServiceScopeFactory _scopeFactory;
    private readonly SyncOptions _options;
    private readonly INotificationBroadcaster _broadcaster;
    private readonly ILogger<OfficeSyncBackgroundService> _logger;
    private readonly SemaphoreSlim _cycleLock = new(1, 1);
    private readonly SemaphoreSlim _wakeSignal = new(0, 1);
    private readonly HttpClient _httpClient;
    private DateTime _lastUpdateCheckUtc = DateTime.MinValue;

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase
    };

    public OfficeSyncBackgroundService(
        IServiceScopeFactory scopeFactory,
        SyncOptions options,
        INotificationBroadcaster broadcaster,
        ILogger<OfficeSyncBackgroundService> logger)
    {
        _scopeFactory = scopeFactory;
        _options = options;
        _broadcaster = broadcaster;
        _logger = logger;

        var handler = new HttpClientHandler();
        if (_options.AllowInsecureLocalTls)
        {
            handler.ServerCertificateCustomValidationCallback = HttpClientHandler.DangerousAcceptAnyServerCertificateValidator;
        }
        _httpClient = new HttpClient(handler)
        {
            Timeout = TimeSpan.FromSeconds(Math.Clamp(_options.RequestTimeoutSeconds, 5, 120))
        };
    }

    public void RequestImmediateSync()
    {
        if (_wakeSignal.CurrentCount == 0)
        {
            try { _wakeSignal.Release(); } catch (SemaphoreFullException) { }
        }
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        if (!_options.Enabled || !string.Equals(_options.NodeRole, SyncNodeRoles.OfficeNode, StringComparison.OrdinalIgnoreCase))
        {
            _logger.LogInformation("Office sync worker inactive (Enabled={Enabled}, Role={Role}).", _options.Enabled, _options.NodeRole);
            return;
        }

        if (string.IsNullOrWhiteSpace(_options.RemoteBaseUrl) || string.IsNullOrWhiteSpace(_options.NodeSecret))
        {
            _logger.LogWarning("Office sync worker missing RemoteBaseUrl or NodeSecret; worker paused until configured.");
            return;
        }

        _logger.LogInformation("Office sync worker started for node '{NodeId}' -> {Remote}", _options.NodeId, _options.RemoteBaseUrl);

        var backoffSeconds = 0;
        while (!stoppingToken.IsCancellationRequested)
        {
            var result = await RunSyncCycleOnceAsync(stoppingToken);
            if (result.Succeeded)
            {
                backoffSeconds = 0;
            }
            else
            {
                backoffSeconds = backoffSeconds == 0 ? 5 : Math.Min(backoffSeconds * 2, 120);
            }

            var waitSeconds = backoffSeconds > 0 ? backoffSeconds : Math.Clamp(_options.PollIntervalSeconds, 1, 300);
            try
            {
                await _wakeSignal.WaitAsync(TimeSpan.FromSeconds(waitSeconds), stoppingToken);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
        }
    }

    public async Task<SyncCycleResult> RunSyncCycleOnceAsync(CancellationToken cancellationToken = default)
    {
        if (!_options.Enabled || !string.Equals(_options.NodeRole, SyncNodeRoles.OfficeNode, StringComparison.OrdinalIgnoreCase))
            return new SyncCycleResult(false, 0, 0, 0, 0, "Sync worker is disabled on this node.");

        if (string.IsNullOrWhiteSpace(_options.RemoteBaseUrl) || string.IsNullOrWhiteSpace(_options.NodeSecret))
            return new SyncCycleResult(false, 0, 0, 0, 0, "RemoteBaseUrl or NodeSecret not configured.");

        if (!await _cycleLock.WaitAsync(TimeSpan.FromSeconds(5), cancellationToken))
            return new SyncCycleResult(true, 0, 0, 0, 0, "Sync cycle already running.");

        try
        {
            using var scope = _scopeFactory.CreateScope();
            var db = scope.ServiceProvider.GetRequiredService<MagiqueDbContext>();
            var applyEngine = scope.ServiceProvider.GetRequiredService<SyncApplyEngine>();
            var attachmentService = scope.ServiceProvider.GetRequiredService<SyncAttachmentService>();

            var peerId = "online-hub";
            var checkpoint = await db.SyncCheckpoints.FirstOrDefaultAsync(x => x.PeerNodeId == peerId, cancellationToken);
            if (checkpoint == null)
            {
                checkpoint = new SyncCheckpoint { PeerNodeId = peerId, Status = SyncHealthStatuses.Syncing };
                db.SyncCheckpoints.Add(checkpoint);
            }
            checkpoint.LastAttemptAtUtc = DateTime.UtcNow;
            checkpoint.Status = SyncHealthStatuses.Syncing;
            await db.SaveChangesAsync(cancellationToken);

            // Run Push, Pull, and Attachment sync independently so a failing push
            // can NEVER block Priority-1 IAM revocations or catalog/price pulls.
            var pushed = 0;
            var pulled = 0;
            var failedPulls = 0;
            var attachments = 0;
            var broadcastRefresh = false;
            var revokedUserIds = new HashSet<Guid>();
            var errors = new List<string>();

            try
            {
                pushed = await PushPendingOutboxAsync(db, checkpoint, cancellationToken);
            }
            catch (Exception ex)
            {
                errors.Add($"Push: {ex.Message}");
                _logger.LogWarning("Sync push phase failed: {Message}", ex.Message);
            }

            try
            {
                (pulled, failedPulls, broadcastRefresh, revokedUserIds) = await PullRemoteEventsAsync(db, applyEngine, checkpoint, cancellationToken);
            }
            catch (Exception ex)
            {
                failedPulls++;
                errors.Add($"Pull: {ex.Message}");
                _logger.LogWarning("Sync pull phase failed: {Message}", ex.Message);
            }

            try
            {
                attachments = await SyncPendingAttachmentsAsync(db, attachmentService, cancellationToken);
            }
            catch (Exception ex)
            {
                errors.Add($"Attachments: {ex.Message}");
                _logger.LogWarning("Sync attachment phase failed: {Message}", ex.Message);
            }

            if (DateTime.UtcNow - _lastUpdateCheckUtc >= TimeSpan.FromMinutes(30))
            {
                _lastUpdateCheckUtc = DateTime.UtcNow;
                await TryPullOfficePosUpdateFromHubAsync(cancellationToken);
            }

            var now = DateTime.UtcNow;
            var combinedError = errors.Count > 0 ? string.Join(" | ", errors) : null;
            if (combinedError != null && combinedError.Length > 900) combinedError = combinedError[..900];

            if (errors.Count == 0 && failedPulls == 0)
            {
                checkpoint.LastSuccessfulSyncAtUtc = now;
                checkpoint.ConsecutiveFailures = 0;
                checkpoint.LastError = null;
                checkpoint.Status = SyncHealthStatuses.Healthy;
            }
            else
            {
                if (pushed > 0 || pulled > 0) checkpoint.LastSuccessfulSyncAtUtc = now;
                checkpoint.ConsecutiveFailures++;
                checkpoint.LastError = combinedError;
                checkpoint.Status = (pushed > 0 || pulled > 0) ? SyncHealthStatuses.Degraded : SyncHealthStatuses.Offline;
            }
            await db.SaveChangesAsync(cancellationToken);

            foreach (var uid in revokedUserIds)
            {
                _broadcaster.PublishToAll(new NotificationDto(
                    Guid.NewGuid(),
                    Guid.Empty,
                    null,
                    "SYNC_USER_REVOKED",
                    NotificationSeverity.Critical,
                    nameof(NotificationSeverity.Critical),
                    "Ufikiaji Umebadilishwa / Access Revoked",
                    uid.ToString(),
                    AppModule.UsersAccess,
                    nameof(AppModule.UsersAccess),
                    null,
                    uid.ToString(),
                    false,
                    null,
                    now));
            }
            if (broadcastRefresh)
            {
                _broadcaster.PublishToAll(new NotificationDto(
                    Guid.NewGuid(),
                    Guid.Empty,
                    null,
                    "SYNC_DATA_UPDATED",
                    NotificationSeverity.Info,
                    nameof(NotificationSeverity.Info),
                    "Data Imesasishwa / Data Updated",
                    "Mabadiliko mapya kutoka Portal yamefika.",
                    AppModule.BarInventory,
                    nameof(AppModule.BarInventory),
                    null,
                    null,
                    false,
                    null,
                    now));
            }

            return new SyncCycleResult(errors.Count == 0 && failedPulls == 0, pushed, pulled, failedPulls, attachments, combinedError);
        }
        catch (Exception ex)
        {
            var msg = ex.Message.Length > 500 ? ex.Message[..500] : ex.Message;
            _logger.LogWarning("Sync cycle failed: {Message}", msg);
            try
            {
                using var errScope = _scopeFactory.CreateScope();
                var db = errScope.ServiceProvider.GetRequiredService<MagiqueDbContext>();
                var cp = await db.SyncCheckpoints.FirstOrDefaultAsync(x => x.PeerNodeId == "online-hub", CancellationToken.None);
                if (cp == null)
                {
                    cp = new SyncCheckpoint { PeerNodeId = "online-hub" };
                    db.SyncCheckpoints.Add(cp);
                }
                cp.LastAttemptAtUtc = DateTime.UtcNow;
                cp.ConsecutiveFailures++;
                cp.LastError = msg;
                cp.Status = SyncHealthStatuses.Offline;
                await db.SaveChangesAsync(CancellationToken.None);
            }
            catch { /* swallow secondary status persistence errors */ }

            return new SyncCycleResult(false, 0, 0, 1, 0, msg);
        }
        finally
        {
            _cycleLock.Release();
        }
    }

    private async Task<int> PushPendingOutboxAsync(MagiqueDbContext db, SyncCheckpoint checkpoint, CancellationToken ct)
    {
        var totalPushed = 0;
        var batchSize = Math.Clamp(_options.MaxBatchSize, 1, 500);
        var now = DateTime.UtcNow;

        while (!ct.IsCancellationRequested)
        {
            var pending = await db.SyncOutboxEvents
                .Where(e =>
                    (e.DeliveryState == SyncDeliveryStates.Pending || e.DeliveryState == SyncDeliveryStates.Failed) &&
                    (e.NextRetryAtUtc == null || e.NextRetryAtUtc <= now))
                .OrderBy(e => e.SequenceNumber)
                .Take(batchSize)
                .ToListAsync(ct);

            if (pending.Count == 0) break;

            var req = new SyncPushRequest(
                _options.NodeId,
                pending.Select(e => new SyncEventDto(
                    e.EventId, e.OriginNodeId, e.SequenceNumber, e.BusinessUnitId, e.Priority,
                    e.EntityName, e.EntityId, e.Operation, e.AggregateVersion, e.PayloadJson, e.DeltaJson, e.OccurredAtUtc))
                    .ToList());

            var bodyBytes = JsonSerializer.SerializeToUtf8Bytes(req, JsonOptions);
            using var msg = CreateSignedRequest(HttpMethod.Post, "/api/v1/sync/push", bodyBytes);
            using var resp = await _httpClient.SendAsync(msg, ct);
            if (!resp.IsSuccessStatusCode)
            {
                var err = await resp.Content.ReadAsStringAsync(ct);
                throw new HttpRequestException($"Push failed HTTP {(int)resp.StatusCode}: {err}");
            }

            var pushResp = JsonSerializer.Deserialize<SyncPushResponse>(await resp.Content.ReadAsStringAsync(ct), JsonOptions)
                           ?? throw new InvalidDataException("Empty push response.");

            var ackMap = pushResp.Acks.ToDictionary(a => a.EventId);
            var ackedAt = DateTime.UtcNow;

            foreach (var row in pending)
            {
                row.AttemptCount++;
                if (ackMap.TryGetValue(row.EventId, out var ack))
                {
                    if (ack.Status is SyncInboxStatuses.Applied or SyncInboxStatuses.DuplicateIgnored or SyncInboxStatuses.ConflictResolved)
                    {
                        row.DeliveryState = SyncDeliveryStates.Applied;
                        row.DeliveredAtUtc ??= ackedAt;
                        row.AppliedAtUtc = ackedAt;
                        row.LastError = ack.ConflictResolution;
                        row.NextRetryAtUtc = null;
                        if (row.SequenceNumber > checkpoint.LastPushedOutboxSeq)
                            checkpoint.LastPushedOutboxSeq = row.SequenceNumber;
                        totalPushed++;
                    }
                    else
                    {
                        row.DeliveryState = row.AttemptCount >= _options.MaxRetryAttempts
                            ? SyncDeliveryStates.DeadLettered
                            : SyncDeliveryStates.Failed;
                        row.LastError = ack.Message ?? ack.Status;
                        row.NextRetryAtUtc = ackedAt.AddSeconds(Math.Min(Math.Pow(2, row.AttemptCount) * 5, 300));
                    }
                }
            }

            checkpoint.LastPushAtUtc = ackedAt;
            await db.SaveChangesAsync(ct);

            if (pending.Count < batchSize) break;
        }

        return totalPushed;
    }

    private async Task<(int Pulled, int Failed, bool BroadcastRefresh, HashSet<Guid> RevokedUsers)> PullRemoteEventsAsync(
        MagiqueDbContext db,
        SyncApplyEngine applyEngine,
        SyncCheckpoint checkpoint,
        CancellationToken ct)
    {
        var pulled = 0;
        var failed = 0;
        var broadcast = false;
        var revoked = new HashSet<Guid>();
        var batchSize = Math.Clamp(_options.MaxBatchSize, 1, 500);

        while (!ct.IsCancellationRequested)
        {
            var path = $"/api/v1/sync/pull?afterSeq={checkpoint.LastPulledRemoteSeq}&limit={batchSize}";
            using var msg = CreateSignedRequest(HttpMethod.Get, path, []);
            using var resp = await _httpClient.SendAsync(msg, ct);
            if (!resp.IsSuccessStatusCode)
            {
                var err = await resp.Content.ReadAsStringAsync(ct);
                throw new HttpRequestException($"Pull failed HTTP {(int)resp.StatusCode}: {err}");
            }

            var pullResp = JsonSerializer.Deserialize<SyncPullResponse>(await resp.Content.ReadAsStringAsync(ct), JsonOptions)
                           ?? throw new InvalidDataException("Empty pull response.");

            if (pullResp.Events.Count == 0) break;

            var maxAcked = checkpoint.LastPulledRemoteSeq;
            foreach (var evt in pullResp.Events.OrderBy(e => e.SequenceNumber))
            {
                var result = await applyEngine.ApplyEventAsync(evt, "online-hub", null, ct);
                if (result.Ack.Status == SyncInboxStatuses.Failed)
                {
                    failed++;
                    checkpoint.LastError = $"Event {evt.EventId}: {result.Ack.Message}";
                    break; // Stop advancing cursor so failed event is retried safely.
                }

                pulled++;
                if (evt.SequenceNumber > maxAcked) maxAcked = evt.SequenceNumber;
                if (result.ShouldBroadcastRefresh) broadcast = true;
                if (result.UserRevoked && result.AffectedUserId.HasValue) revoked.Add(result.AffectedUserId.Value);
            }

            if (maxAcked > checkpoint.LastPulledRemoteSeq)
            {
                checkpoint.LastPulledRemoteSeq = maxAcked;
                checkpoint.LastPullAtUtc = DateTime.UtcNow;
                await db.SaveChangesAsync(ct);

                var ackBody = JsonSerializer.SerializeToUtf8Bytes(new SyncPullAckRequest(_options.NodeId, maxAcked), JsonOptions);
                using var ackMsg = CreateSignedRequest(HttpMethod.Post, "/api/v1/sync/pull-ack", ackBody);
                using var ackResp = await _httpClient.SendAsync(ackMsg, ct);
                ackResp.EnsureSuccessStatusCode();
            }

            if (failed > 0 || !pullResp.HasMore) break;
        }

        return (pulled, failed, broadcast, revoked);
    }

    private async Task<int> SyncPendingAttachmentsAsync(MagiqueDbContext db, SyncAttachmentService service, CancellationToken ct)
    {
        var completed = 0;
        var chunkSize = Math.Clamp(_options.AttachmentChunkSizeBytes, 16_384, 2 * 1024 * 1024);

        // 1. Upload pending local attachments to OnlineHub
        var pendingUploads = await db.SyncAttachmentTransfers
            .Where(x => x.Direction == "Upload" && x.Status != "Completed")
            .OrderBy(x => x.CreatedAtUtc)
            .Take(20)
            .ToListAsync(ct);

        foreach (var item in pendingUploads)
        {
            var localPath = service.ResolveSafePath(item.StorageArea, item.StorageKey);
            if (!File.Exists(localPath))
            {
                item.Status = "Failed";
                item.LastError = "Local attachment file missing.";
                await db.SaveChangesAsync(ct);
                continue;
            }

            var registerBody = JsonSerializer.SerializeToUtf8Bytes(new
            {
                storageKey = item.StorageKey,
                storageArea = item.StorageArea,
                businessUnitId = item.BusinessUnitId,
                sha256Hash = item.Sha256Hash,
                contentType = item.ContentType,
                totalBytes = item.TotalBytes
            }, JsonOptions);

            using var regReq = CreateSignedRequest(HttpMethod.Post, "/api/v1/sync/attachments/register", registerBody);
            using var regResp = await _httpClient.SendAsync(regReq, ct);
            if (!regResp.IsSuccessStatusCode) continue;

            var remoteMeta = JsonSerializer.Deserialize<SyncAttachmentMetaDto>(await regResp.Content.ReadAsStringAsync(ct), JsonOptions);
            if (remoteMeta == null) continue;

            var offset = remoteMeta.TransferredBytes;
            if (remoteMeta.Status == "Completed")
            {
                item.TransferredBytes = item.TotalBytes;
                item.Status = "Completed";
                item.CompletedAtUtc = DateTime.UtcNow;
                await db.SaveChangesAsync(ct);
                completed++;
                continue;
            }

            await using var fs = new FileStream(localPath, FileMode.Open, FileAccess.Read, FileShare.Read);
            fs.Seek(offset, SeekOrigin.Begin);
            var buffer = new byte[chunkSize];
            while (offset < item.TotalBytes)
            {
                var read = await fs.ReadAsync(buffer, ct);
                if (read == 0) break;
                var slice = read == buffer.Length ? buffer : buffer[..read];
                var chunkPath = $"/api/v1/sync/attachments/{remoteMeta.Id}/chunk?offset={offset}";
                using var putReq = CreateSignedRequest(HttpMethod.Put, chunkPath, slice, "application/octet-stream");
                using var putResp = await _httpClient.SendAsync(putReq, ct);
                if (!putResp.IsSuccessStatusCode)
                {
                    item.Status = "InProgress";
                    item.TransferredBytes = offset;
                    item.LastError = $"Chunk upload failed HTTP {(int)putResp.StatusCode}";
                    await db.SaveChangesAsync(ct);
                    break;
                }
                offset += read;
                item.TransferredBytes = offset;
                item.UpdatedAtUtc = DateTime.UtcNow;
                item.Status = offset >= item.TotalBytes ? "Completed" : "InProgress";
                if (item.Status == "Completed")
                {
                    item.CompletedAtUtc = DateTime.UtcNow;
                    item.LastError = null;
                    completed++;
                }
                await db.SaveChangesAsync(ct);
            }
        }

        // 2. Discover & download remote attachments from OnlineHub
        using var pendingReq = CreateSignedRequest(HttpMethod.Get, "/api/v1/sync/attachments/pending", []);
        using var pendingResp = await _httpClient.SendAsync(pendingReq, ct);
        if (pendingResp.IsSuccessStatusCode)
        {
            var remoteList = JsonSerializer.Deserialize<List<SyncAttachmentMetaDto>>(
                await pendingResp.Content.ReadAsStringAsync(ct), JsonOptions) ?? [];
            foreach (var remote in remoteList)
            {
                var local = await service.RegisterTransferAsync(
                    remote.StorageKey, remote.StorageArea, remote.BusinessUnitId,
                    remote.Sha256Hash, remote.ContentType, remote.TotalBytes, "Download", ct);
                if (local.Status == "Completed") continue;

                while (local.TransferredBytes < local.TotalBytes)
                {
                    var getChunkPath = $"/api/v1/sync/attachments/{remote.Id}/chunk?offset={local.TransferredBytes}&length={chunkSize}";
                    using var getReq = CreateSignedRequest(HttpMethod.Get, getChunkPath, []);
                    using var getResp = await _httpClient.SendAsync(getReq, ct);
                    if (!getResp.IsSuccessStatusCode) break;
                    var bytes = await getResp.Content.ReadAsByteArrayAsync(ct);
                    if (bytes.Length == 0) break;
                    local = await service.WriteChunkAsync(local.Id, local.TransferredBytes, bytes, ct);
                }
                if (local.Status == "Completed") completed++;
            }
        }

        return completed;
    }

    private async Task TryPullOfficePosUpdateFromHubAsync(CancellationToken cancellationToken)
    {
        try
        {
            var baseUrl = _options.RemoteBaseUrl.TrimEnd('/');
            using var resp = await _httpClient.GetAsync($"{baseUrl}/api/v1/downloads/office-pos/latest", cancellationToken);
            if (!resp.IsSuccessStatusCode) return;

            using var doc = JsonDocument.Parse(await resp.Content.ReadAsStringAsync(cancellationToken));
            var root = doc.RootElement;
            if (!root.TryGetProperty("available", out var availProp) || !availProp.GetBoolean()) return;

            var version = root.TryGetProperty("version", out var vProp) ? vProp.GetString()?.Trim() : null;
            var fileName = root.TryGetProperty("fileName", out var fProp) ? fProp.GetString()?.Trim() : null;
            var sha256 = root.TryGetProperty("sha256", out var sProp) ? sProp.GetString()?.Trim().ToLowerInvariant() : null;
            if (string.IsNullOrWhiteSpace(version) || string.IsNullOrWhiteSpace(fileName) || string.IsNullOrWhiteSpace(sha256))
                return;
            if (fileName.Contains('/') || fileName.Contains('\\') || fileName.Contains("..") || !fileName.EndsWith(".exe", StringComparison.OrdinalIgnoreCase))
                return;
            if (!System.Text.RegularExpressions.Regex.IsMatch(sha256, "^[a-f0-9]{64}$"))
                return;

            var dir = Path.Combine(AppContext.BaseDirectory, "wwwroot", "uploads", "office-pos");
            Directory.CreateDirectory(dir);
            var manifestPath = Path.Combine(dir, "latest.json");
            if (File.Exists(manifestPath))
            {
                try
                {
                    using var curDoc = JsonDocument.Parse(await File.ReadAllTextAsync(manifestPath, cancellationToken));
                    var curHash = curDoc.RootElement.TryGetProperty("sha256", out var ch) ? ch.GetString()?.Trim().ToLowerInvariant() : null;
                    if (string.Equals(curHash, sha256, StringComparison.Ordinal)) return;
                }
                catch { }
            }

            var targetPath = Path.Combine(dir, Path.GetFileName(fileName));
            var partPath = targetPath + ".part";
            var dlUrl = root.TryGetProperty("downloadUrl", out var dProp) ? dProp.GetString() : "/api/v1/downloads/office-pos/installer";
            var fullDlUrl = dlUrl != null && dlUrl.StartsWith("http", StringComparison.OrdinalIgnoreCase)
                ? dlUrl
                : baseUrl + (dlUrl?.StartsWith('/') == true ? dlUrl : "/" + dlUrl);

            using (var dlResp = await _httpClient.GetAsync(fullDlUrl, HttpCompletionOption.ResponseHeadersRead, cancellationToken))
            {
                if (!dlResp.IsSuccessStatusCode) return;
                await using var netStream = await dlResp.Content.ReadAsStreamAsync(cancellationToken);
                await using var fs = File.Create(partPath);
                await netStream.CopyToAsync(fs, cancellationToken);
            }

            string actualHash;
            await using (var hashStream = File.OpenRead(partPath))
            {
                var hashBytes = await System.Security.Cryptography.SHA256.HashDataAsync(hashStream, cancellationToken);
                actualHash = Convert.ToHexString(hashBytes).ToLowerInvariant();
            }

            if (!string.Equals(actualHash, sha256, StringComparison.Ordinal))
            {
                File.Delete(partPath);
                _logger.LogWarning("Rejected Office POS update '{Version}' due to SHA-256 mismatch.", version);
                return;
            }

            File.Move(partPath, targetPath, overwrite: true);
            var releaseNotes = root.TryGetProperty("releaseNotes", out var rn) ? rn.GetString() : null;
            var manifestJson = JsonSerializer.Serialize(new
            {
                version,
                fileName = Path.GetFileName(fileName),
                sha256,
                releaseNotes,
                updatedAtUtc = DateTime.UtcNow
            }, JsonOptions);
            await File.WriteAllTextAsync(manifestPath, manifestJson, cancellationToken);
            _logger.LogInformation("Staged Office POS LAN update v{Version} ({FileName}) successfully.", version, fileName);
        }
        catch (Exception ex)
        {
            _logger.LogWarning("Optional Office POS update relay skipped: {Message}", ex.Message);
        }
    }

    private HttpRequestMessage CreateSignedRequest(HttpMethod method, string pathAndQuery, byte[] bodyBytes, string contentType = "application/json")
    {
        var baseUrl = _options.RemoteBaseUrl.TrimEnd('/');
        var ts = DateTime.UtcNow.ToString("O");
        var sig = SyncNodeAuth.ComputeSignature(_options.NodeSecret, ts, method.Method, pathAndQuery, bodyBytes);
        var req = new HttpRequestMessage(method, baseUrl + pathAndQuery);
        req.Headers.Add(SyncNodeAuth.NodeIdHeader, _options.NodeId);
        req.Headers.Add(SyncNodeAuth.TimestampHeader, ts);
        req.Headers.Add(SyncNodeAuth.SignatureHeader, sig);
        if (method != HttpMethod.Get && method != HttpMethod.Delete)
        {
            req.Content = new ByteArrayContent(bodyBytes);
            req.Content.Headers.ContentType = new MediaTypeHeaderValue(contentType);
        }
        return req;
    }

    public override void Dispose()
    {
        _httpClient.Dispose();
        _cycleLock.Dispose();
        _wakeSignal.Dispose();
        base.Dispose();
    }
}
