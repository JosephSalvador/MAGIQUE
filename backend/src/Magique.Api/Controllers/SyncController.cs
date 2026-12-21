using Magique.Application.Common.Sync;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Infrastructure.Persistence;
using Magique.Infrastructure.Security.Authorization;
using Magique.Infrastructure.Sync;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/sync")]
public sealed class SyncController : ControllerBase
{
    private readonly MagiqueDbContext _db;
    private readonly SyncOptions _options;
    private readonly SyncApplyEngine _applyEngine;
    private readonly SyncAttachmentService _attachments;
    private readonly ISyncCoordinator _coordinator;

    public SyncController(
        MagiqueDbContext db,
        SyncOptions options,
        SyncApplyEngine applyEngine,
        SyncAttachmentService attachments,
        ISyncCoordinator coordinator)
    {
        _db = db;
        _options = options;
        _applyEngine = applyEngine;
        _attachments = attachments;
        _coordinator = coordinator;
    }

    public sealed record RegisterNodeRequest(string NodeId, string DisplayName, List<Guid>? AllowedBusinessUnitIds);
    public sealed record RegisterAttachmentRequest(string StorageKey, string StorageArea, Guid BusinessUnitId, string Sha256Hash, string ContentType, long TotalBytes);

    // ─── Node-to-Node HMAC Endpoints ───────────────────────────────────────────

    [HttpPost("push")]
    [AllowAnonymous]
    public async Task<IActionResult> Push(CancellationToken ct)
    {
        var (node, bodyBytes, authError) = await AuthenticateSyncNodeAsync(ct);
        if (node == null) return Unauthorized(new { message = authError });

        SyncPushRequest? request;
        try
        {
            request = System.Text.Json.JsonSerializer.Deserialize<SyncPushRequest>(bodyBytes,
                new System.Text.Json.JsonSerializerOptions { PropertyNameCaseInsensitive = true });
        }
        catch
        {
            return BadRequest(new { message = "Invalid push payload." });
        }
        if (request == null || request.Events == null)
            return BadRequest(new { message = "Events list is required." });

        var allowed = node.GetAllowedBusinessUnitIds();
        var acks = new List<SyncEventAckDto>(request.Events.Count);
        long maxSeq = node.LastPushAckSeq;

        foreach (var evt in request.Events.OrderBy(e => e.SequenceNumber))
        {
            var result = await _applyEngine.ApplyEventAsync(evt, node.NodeId, allowed, ct);
            acks.Add(result.Ack);
            if (result.Ack.Status is SyncInboxStatuses.Applied or SyncInboxStatuses.DuplicateIgnored or SyncInboxStatuses.ConflictResolved &&
                evt.SequenceNumber > maxSeq)
            {
                maxSeq = evt.SequenceNumber;
            }
        }

        var nowUtc = DateTime.UtcNow;
        var nodeIdToUpdate = node.Id;
        await _db.SyncNodes.Where(n => n.Id == nodeIdToUpdate)
            .ExecuteUpdateAsync(s => s
                .SetProperty(n => n.LastSeenAtUtc, nowUtc)
                .SetProperty(n => n.LastPushAckSeq, maxSeq)
                .SetProperty(n => n.UpdatedAtUtc, nowUtc), ct);

        var latestOutboxSeq = await _db.SyncOutboxEvents.AsNoTracking()
            .Select(x => (long?)x.SequenceNumber).MaxAsync(ct) ?? 0L;

        return Ok(new SyncPushResponse(acks, latestOutboxSeq, DateTime.UtcNow));
    }

    [HttpGet("pull")]
    [AllowAnonymous]
    public async Task<IActionResult> Pull([FromQuery] long afterSeq = 0, [FromQuery] int limit = 100, CancellationToken ct = default)
    {
        var (node, _, authError) = await AuthenticateSyncNodeAsync(ct);
        if (node == null) return Unauthorized(new { message = authError });

        var safeLimit = Math.Clamp(limit, 1, 500);
        var allowed = node.GetAllowedBusinessUnitIds();

        // Pull strictly by monotonic SequenceNumber ASC so no event is ever skipped by the cursor.
        var query = _db.SyncOutboxEvents.AsNoTracking()
            .Where(e => e.SequenceNumber > afterSeq && e.OriginNodeId != node.NodeId);

        if (allowed.Count > 0)
        {
            query = query.Where(e => e.BusinessUnitId == null || allowed.Contains(e.BusinessUnitId.Value));
        }

        var rows = await query
            .OrderBy(e => e.SequenceNumber)
            .Take(safeLimit + 1)
            .ToListAsync(ct);

        var hasMore = rows.Count > safeLimit;
        var page = hasMore ? rows.Take(safeLimit).ToList() : rows;
        var nextCursor = page.Count > 0 ? page[^1].SequenceNumber : afterSeq;
        var latestSeq = await _db.SyncOutboxEvents.AsNoTracking()
            .Select(x => (long?)x.SequenceNumber).MaxAsync(ct) ?? 0L;

        var pullNowUtc = DateTime.UtcNow;
        var pullNodeId = node.Id;
        await _db.SyncNodes.Where(n => n.Id == pullNodeId)
            .ExecuteUpdateAsync(s => s
                .SetProperty(n => n.LastSeenAtUtc, pullNowUtc)
                .SetProperty(n => n.UpdatedAtUtc, pullNowUtc), ct);

        return Ok(new SyncPullResponse(
            page.Select(e => new SyncEventDto(
                e.EventId, e.OriginNodeId, e.SequenceNumber, e.BusinessUnitId, e.Priority,
                e.EntityName, e.EntityId, e.Operation, e.AggregateVersion, e.PayloadJson, e.DeltaJson, e.OccurredAtUtc))
                .ToList(),
            nextCursor, latestSeq, hasMore, DateTime.UtcNow));
    }

    [HttpPost("pull-ack")]
    [AllowAnonymous]
    public async Task<IActionResult> PullAck(CancellationToken ct)
    {
        var (node, bodyBytes, authError) = await AuthenticateSyncNodeAsync(ct);
        if (node == null) return Unauthorized(new { message = authError });

        var req = System.Text.Json.JsonSerializer.Deserialize<SyncPullAckRequest>(bodyBytes,
            new System.Text.Json.JsonSerializerOptions { PropertyNameCaseInsensitive = true });
        if (req == null) return BadRequest();

        if (req.AckedSeq > node.LastPullAckSeq)
            node.LastPullAckSeq = req.AckedSeq;
        node.LastSeenAtUtc = DateTime.UtcNow;
        node.UpdatedAtUtc = DateTime.UtcNow;

        var acked = await _db.SyncOutboxEvents
            .Where(e => e.SequenceNumber <= req.AckedSeq && e.OriginNodeId != node.NodeId && e.DeliveryState == SyncDeliveryStates.Pending)
            .ToListAsync(ct);
        var now = DateTime.UtcNow;
        foreach (var row in acked)
        {
            row.DeliveryState = SyncDeliveryStates.Applied;
            row.DeliveredAtUtc ??= now;
            row.AppliedAtUtc = now;
        }

        await _db.SaveChangesAsync(ct);
        return Ok(new { ackedSeq = node.LastPullAckSeq });
    }

    [HttpPost("attachments/register")]
    [AllowAnonymous]
    public async Task<IActionResult> RegisterAttachment(CancellationToken ct)
    {
        var (node, bodyBytes, authError) = await AuthenticateSyncNodeAsync(ct);
        if (node == null) return Unauthorized(new { message = authError });

        var req = System.Text.Json.JsonSerializer.Deserialize<RegisterAttachmentRequest>(bodyBytes,
            new System.Text.Json.JsonSerializerOptions { PropertyNameCaseInsensitive = true });
        if (req == null || string.IsNullOrWhiteSpace(req.StorageKey)) return BadRequest();

        var allowed = node.GetAllowedBusinessUnitIds();
        if (allowed.Count > 0 && !allowed.Contains(req.BusinessUnitId))
            return Forbid();

        var t = await _attachments.RegisterTransferAsync(
            req.StorageKey, req.StorageArea, req.BusinessUnitId, req.Sha256Hash, req.ContentType, req.TotalBytes, "Upload", ct);
        return Ok(new SyncAttachmentMetaDto(t.Id, t.StorageKey, t.StorageArea, t.BusinessUnitId, t.Sha256Hash, t.ContentType, t.TotalBytes, t.TransferredBytes, t.Status));
    }

    [HttpGet("attachments/pending")]
    [AllowAnonymous]
    public async Task<IActionResult> ListPendingAttachments(CancellationToken ct)
    {
        var (node, _, authError) = await AuthenticateSyncNodeAsync(ct);
        if (node == null) return Unauthorized(new { message = authError });

        var allowed = node.GetAllowedBusinessUnitIds();
        var query = _db.SyncAttachmentTransfers.AsNoTracking()
            .Where(x => x.Status == "Completed" && x.Direction == "Download");
        if (allowed.Count > 0)
            query = query.Where(x => allowed.Contains(x.BusinessUnitId));

        var list = await query.OrderBy(x => x.CreatedAtUtc).Take(50)
            .Select(t => new SyncAttachmentMetaDto(t.Id, t.StorageKey, t.StorageArea, t.BusinessUnitId, t.Sha256Hash, t.ContentType, t.TotalBytes, t.TransferredBytes, t.Status))
            .ToListAsync(ct);
        return Ok(list);
    }

    [HttpPut("attachments/{id:guid}/chunk")]
    [AllowAnonymous]
    [RequestSizeLimit(4 * 1024 * 1024)]
    public async Task<IActionResult> UploadAttachmentChunk(Guid id, [FromQuery] long offset, CancellationToken ct)
    {
        var (node, bodyBytes, authError) = await AuthenticateSyncNodeAsync(ct);
        if (node == null) return Unauthorized(new { message = authError });

        try
        {
            var t = await _attachments.WriteChunkAsync(id, offset, bodyBytes, ct);
            return Ok(new SyncAttachmentMetaDto(t.Id, t.StorageKey, t.StorageArea, t.BusinessUnitId, t.Sha256Hash, t.ContentType, t.TotalBytes, t.TransferredBytes, t.Status));
        }
        catch (KeyNotFoundException) { return NotFound(); }
        catch (Exception ex) when (ex is InvalidOperationException or InvalidDataException) { return Conflict(new { message = ex.Message }); }
    }

    [HttpGet("attachments/{id:guid}/chunk")]
    [AllowAnonymous]
    public async Task<IActionResult> DownloadAttachmentChunk(Guid id, [FromQuery] long offset = 0, [FromQuery] int length = 262_144, CancellationToken ct = default)
    {
        var (node, _, authError) = await AuthenticateSyncNodeAsync(ct);
        if (node == null) return Unauthorized(new { message = authError });

        try
        {
            var bytes = await _attachments.ReadChunkAsync(id, offset, length, ct);
            return File(bytes, "application/octet-stream");
        }
        catch (KeyNotFoundException) { return NotFound(); }
        catch (FileNotFoundException) { return NotFound(); }
    }

    // ─── Authenticated Portal / POS Status & Admin Endpoints ───────────────────

    [HttpGet("status")]
    [Authorize]
    public async Task<IActionResult> GetStatus(CancellationToken ct)
    {
        var pendingOutbox = await _db.SyncOutboxEvents.AsNoTracking().CountAsync(e => e.DeliveryState == SyncDeliveryStates.Pending, ct);
        var deliveredOrApplied = await _db.SyncOutboxEvents.AsNoTracking().CountAsync(e => e.DeliveryState == SyncDeliveryStates.Delivered || e.DeliveryState == SyncDeliveryStates.Applied, ct);
        var failed = await _db.SyncOutboxEvents.AsNoTracking().CountAsync(e => e.DeliveryState == SyncDeliveryStates.Failed, ct);
        var deadLettered = await _db.SyncOutboxEvents.AsNoTracking().CountAsync(e => e.DeliveryState == SyncDeliveryStates.DeadLettered, ct);
        var inboxApplied = await _db.SyncInboxEvents.AsNoTracking().CountAsync(e => e.Status == SyncInboxStatuses.Applied || e.Status == SyncInboxStatuses.ConflictResolved, ct);
        var conflicts = await _db.SyncConflictRecords.AsNoTracking().CountAsync(ct);
        var pendingAttachments = await _db.SyncAttachmentTransfers.AsNoTracking().CountAsync(a => a.Status != "Completed", ct);
        var checkpoint = await _db.SyncCheckpoints.AsNoTracking().FirstOrDefaultAsync(x => x.PeerNodeId == "online-hub", ct);
        var nodes = await _db.SyncNodes.AsNoTracking()
            .OrderByDescending(n => n.LastSeenAtUtc)
            .Select(n => new
            {
                n.NodeId,
                n.DisplayName,
                n.NodeRole,
                n.IsActive,
                isRevoked = n.RevokedAtUtc != null,
                n.LastSeenAtUtc,
                n.LastPushAckSeq,
                n.LastPullAckSeq
            })
            .ToListAsync(ct);

        string overallStatus;
        if (!_options.Enabled) overallStatus = SyncHealthStatuses.Disabled;
        else if (failed > 0 || deadLettered > 0) overallStatus = SyncHealthStatuses.Degraded;
        else if (checkpoint != null) overallStatus = checkpoint.Status;
        else if (string.Equals(_options.NodeRole, SyncNodeRoles.OnlineHub, StringComparison.OrdinalIgnoreCase))
            overallStatus = nodes.Any(n => n.IsActive && n.LastSeenAtUtc > DateTime.UtcNow.AddMinutes(-2))
                ? SyncHealthStatuses.Healthy
                : SyncHealthStatuses.Idle;
        else overallStatus = SyncHealthStatuses.Idle;

        var lastSync = checkpoint?.LastSuccessfulSyncAtUtc ?? nodes.Select(n => n.LastSeenAtUtc).Max();

        return Ok(new
        {
            enabled = _options.Enabled,
            nodeId = _options.NodeId,
            nodeRole = _options.NodeRole,
            status = overallStatus,
            pendingOutboxCount = pendingOutbox,
            deliveredOrAppliedCount = deliveredOrApplied,
            failedCount = failed,
            deadLetteredCount = deadLettered,
            inboxAppliedCount = inboxApplied,
            conflictCount = conflicts,
            pendingAttachmentsCount = pendingAttachments,
            lastSuccessfulSyncAtUtc = lastSync,
            lastAttemptAtUtc = checkpoint?.LastAttemptAtUtc,
            lastError = checkpoint?.LastError,
            consecutiveFailures = checkpoint?.ConsecutiveFailures ?? 0,
            lastPushedSeq = checkpoint?.LastPushedOutboxSeq ?? 0,
            lastPulledSeq = checkpoint?.LastPulledRemoteSeq ?? 0,
            nodes
        });
    }

    [HttpGet("failures")]
    [HasPermission(Permissions.SettingsRead)]
    public async Task<IActionResult> GetFailures(CancellationToken ct)
    {
        var outboxFailures = await _db.SyncOutboxEvents.AsNoTracking()
            .Where(e => e.DeliveryState == SyncDeliveryStates.Failed || e.DeliveryState == SyncDeliveryStates.DeadLettered)
            .OrderByDescending(e => e.SequenceNumber)
            .Take(50)
            .Select(e => new { e.SequenceNumber, e.EventId, e.EntityName, e.EntityId, e.Operation, e.DeliveryState, e.AttemptCount, e.LastError, e.OccurredAtUtc, e.NextRetryAtUtc })
            .ToListAsync(ct);

        var conflicts = await _db.SyncConflictRecords.AsNoTracking()
            .OrderByDescending(c => c.ResolvedAtUtc)
            .Take(50)
            .Select(c => new { c.Id, c.EventId, c.SourceNodeId, c.EntityName, c.EntityId, c.Policy, c.WinningSide, c.Summary, c.ResolvedAtUtc })
            .ToListAsync(ct);

        return Ok(new { outboxFailures, conflicts });
    }

    [HttpPost("retry")]
    [HasPermission(Permissions.SettingsSecurityManage)]
    public async Task<IActionResult> RetryFailed(CancellationToken ct)
    {
        var rows = await _db.SyncOutboxEvents
            .Where(e => e.DeliveryState == SyncDeliveryStates.Failed || e.DeliveryState == SyncDeliveryStates.DeadLettered)
            .ToListAsync(ct);
        foreach (var row in rows)
        {
            row.DeliveryState = SyncDeliveryStates.Pending;
            row.NextRetryAtUtc = DateTime.UtcNow;
            row.AttemptCount = 0;
        }
        await _db.SaveChangesAsync(ct);
        _coordinator.RequestImmediateSync();
        return Ok(new { resetCount = rows.Count });
    }

    [HttpPost("trigger")]
    [HasPermission(Permissions.SettingsSecurityManage)]
    public async Task<IActionResult> TriggerSync(CancellationToken ct)
    {
        var result = await _coordinator.RunSyncCycleOnceAsync(ct);
        return Ok(result);
    }

    [HttpGet("nodes")]
    [HasPermission(Permissions.SettingsSecurityManage)]
    public async Task<IActionResult> ListNodes(CancellationToken ct)
    {
        var nodes = await _db.SyncNodes.AsNoTracking()
            .OrderBy(n => n.NodeId)
            .Select(n => new
            {
                n.Id,
                n.NodeId,
                n.DisplayName,
                n.NodeRole,
                n.AllowedBusinessUnitIdsCsv,
                n.IsActive,
                n.RevokedAtUtc,
                n.LastSeenAtUtc,
                n.LastPushAckSeq,
                n.LastPullAckSeq,
                n.CreatedAtUtc
            })
            .ToListAsync(ct);
        return Ok(nodes);
    }

    [HttpPost("nodes")]
    [HasPermission(Permissions.SettingsSecurityManage)]
    public async Task<IActionResult> RegisterNode([FromBody] RegisterNodeRequest request, CancellationToken ct)
    {
        var nodeId = (request.NodeId ?? "").Trim().ToLowerInvariant();
        if (nodeId.Length < 3 || nodeId.Length > 80 || !nodeId.All(c => char.IsAsciiLetterOrDigit(c) || c is '-' or '_'))
            return BadRequest(new { message = "NodeId must be 3-80 chars (a-z, 0-9, -, _)." });

        var existing = await _db.SyncNodes.FirstOrDefaultAsync(n => n.NodeId == nodeId, ct);
        if (existing != null)
            return Conflict(new { message = "Sync node already exists." });

        var secret = SyncNodeAuth.GenerateNodeSecret();
        var allowedCsv = request.AllowedBusinessUnitIds == null || request.AllowedBusinessUnitIds.Count == 0
            ? ""
            : string.Join(',', request.AllowedBusinessUnitIds.Distinct());

        var node = new SyncNode
        {
            NodeId = nodeId,
            DisplayName = string.IsNullOrWhiteSpace(request.DisplayName) ? nodeId : request.DisplayName.Trim(),
            NodeRole = SyncNodeRoles.OfficeNode,
            AllowedBusinessUnitIdsCsv = allowedCsv,
            SecretHash = SyncNodeAuth.HashSecret(secret),
            SigningSecret = secret,
            IsActive = true
        };
        _db.SyncNodes.Add(node);
        await _db.SaveChangesAsync(ct);

        // Return secret ONCE on creation; never echoed again by any endpoint.
        return StatusCode(StatusCodes.Status201Created, new
        {
            node.Id,
            node.NodeId,
            node.DisplayName,
            node.AllowedBusinessUnitIdsCsv,
            nodeSecret = secret
        });
    }

    [HttpPost("nodes/{nodeId}/revoke")]
    [HasPermission(Permissions.SettingsSecurityManage)]
    public async Task<IActionResult> RevokeNode(string nodeId, CancellationToken ct)
    {
        var node = await _db.SyncNodes.FirstOrDefaultAsync(n => n.NodeId == nodeId, ct);
        if (node == null) return NotFound();
        node.IsActive = false;
        node.RevokedAtUtc = DateTime.UtcNow;
        node.UpdatedAtUtc = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);
        return Ok(new { node.NodeId, node.IsActive, node.RevokedAtUtc });
    }

    private async Task<(SyncNode? Node, byte[] BodyBytes, string Error)> AuthenticateSyncNodeAsync(CancellationToken ct)
    {
        if (!_options.Enabled)
            return (null, [], "Sync is disabled on this server.");

        var nodeId = Request.Headers[SyncNodeAuth.NodeIdHeader].FirstOrDefault();
        var timestamp = Request.Headers[SyncNodeAuth.TimestampHeader].FirstOrDefault();
        var signature = Request.Headers[SyncNodeAuth.SignatureHeader].FirstOrDefault();

        if (string.IsNullOrWhiteSpace(nodeId))
            return (null, [], "Missing sync node ID header.");

        using var ms = new MemoryStream();
        await Request.Body.CopyToAsync(ms, ct);
        var bodyBytes = ms.ToArray();

        var node = await _db.SyncNodes.FirstOrDefaultAsync(n => n.NodeId == nodeId, ct);
        var pathAndQuery = Request.Path.Value + Request.QueryString.Value;
        if (!SyncNodeAuth.VerifyRequest(node, timestamp, signature, Request.Method, pathAndQuery, bodyBytes, DateTime.UtcNow, out var err))
            return (null, bodyBytes, err);

        return (node, bodyBytes, string.Empty);
    }
}
