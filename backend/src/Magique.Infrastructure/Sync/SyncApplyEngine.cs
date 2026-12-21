using System.Collections.Concurrent;
using System.Reflection;
using System.Text.Json;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Sync;
using Magique.Application.Features.Notifications;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace Magique.Infrastructure.Sync;

public sealed record SyncApplyResult(
    SyncEventAckDto Ack,
    bool ShouldBroadcastRefresh,
    bool UserRevoked,
    Guid? AffectedUserId,
    string? EntityName
);

/// <summary>
/// Idempotent, ownership-aware applier for incoming server-to-server sync events.
/// Guarantees loop prevention via SyncSuppressionContext and durable duplicate suppression
/// via the unique EventId constraint on sync.sync_inbox_events.
/// </summary>
public sealed class SyncApplyEngine
{
    private readonly MagiqueDbContext _db;
    private readonly SyncOptions _options;
    private readonly ILogger<SyncApplyEngine> _logger;

    private static readonly ConcurrentDictionary<Type, PropertyInfo[]> ScalarPropertyCache = new();

    private static readonly HashSet<string> BarProductStockProps = new(StringComparer.Ordinal)
    {
        nameof(BarProduct.MainStoreUnits),
        nameof(BarProduct.FrontBarUnits),
        nameof(BarProduct.FrontBarOpenMl)
    };

    private static readonly HashSet<string> VenueTableLocalLockProps = new(StringComparer.Ordinal)
    {
        nameof(VenueTable.LockedByUserId),
        nameof(VenueTable.LockedByName),
        nameof(VenueTable.LockedUntilUtc)
    };

    public SyncApplyEngine(MagiqueDbContext db, SyncOptions options, ILogger<SyncApplyEngine> logger)
    {
        _db = db;
        _options = options;
        _logger = logger;
    }

    public async Task<SyncApplyResult> ApplyEventAsync(
        SyncEventDto evt,
        string sourceNodeId,
        IReadOnlySet<Guid>? allowedBusinessUnits,
        CancellationToken cancellationToken = default)
    {
        if (evt.EventId == Guid.Empty)
        {
            return new SyncApplyResult(
                new SyncEventAckDto(evt.EventId, SyncInboxStatuses.Rejected, "EventId is required."),
                false, false, null, evt.EntityName);
        }

        if (!SyncEntityRegistry.TryGetByName(evt.EntityName, out var descriptor))
        {
            return new SyncApplyResult(
                new SyncEventAckDto(evt.EventId, SyncInboxStatuses.Rejected, $"Unknown sync entity '{evt.EntityName}'."),
                false, false, null, evt.EntityName);
        }

        var alreadyApplied = await _db.SyncInboxEvents.AsNoTracking()
            .AnyAsync(x => x.EventId == evt.EventId, cancellationToken);
        if (alreadyApplied)
        {
            return new SyncApplyResult(
                new SyncEventAckDto(evt.EventId, SyncInboxStatuses.DuplicateIgnored, "Already processed."),
                false, false, null, evt.EntityName);
        }

        if (allowedBusinessUnits != null && allowedBusinessUnits.Count > 0 &&
            evt.BusinessUnitId.HasValue && evt.BusinessUnitId.Value != Guid.Empty &&
            !allowedBusinessUnits.Contains(evt.BusinessUnitId.Value))
        {
            await RecordInboxAsync(evt, sourceNodeId, SyncInboxStatuses.Rejected, null, "BusinessUnit outside node scope.", cancellationToken);
            return new SyncApplyResult(
                new SyncEventAckDto(evt.EventId, SyncInboxStatuses.Rejected, "BusinessUnit outside node scope."),
                false, false, null, evt.EntityName);
        }

        var supportsTransactions = _db.Database.ProviderName?.Contains("InMemory", StringComparison.OrdinalIgnoreCase) != true;
        await using var tx = supportsTransactions ? await _db.Database.BeginTransactionAsync(cancellationToken) : null;
        using var suppression = SyncSuppressionContext.Enter(sourceNodeId);

        try
        {
            var isOnlineHub = string.Equals(_options.NodeRole, SyncNodeRoles.OnlineHub, StringComparison.OrdinalIgnoreCase);
            var payload = ParseJsonObject(evt.PayloadJson);
            var delta = string.IsNullOrWhiteSpace(evt.DeltaJson) ? null : ParseJsonObject(evt.DeltaJson!);

            var status = SyncInboxStatuses.Applied;
            string? conflictSummary = null;
            bool userRevoked = false;
            Guid? affectedUserId = null;

            if (string.Equals(evt.Operation, SyncOperations.Tombstone, StringComparison.OrdinalIgnoreCase))
            {
                await ApplyTombstoneAsync(descriptor, payload, evt.EntityId, cancellationToken);
            }
            else if (descriptor.ClrType == typeof(StationStockBalance))
            {
                await ApplyStationStockBalanceAsync(evt, payload, delta, cancellationToken);
            }
            else if (descriptor.ClrType == typeof(BarProduct))
            {
                (status, conflictSummary) = await ApplyBarProductAsync(evt, sourceNodeId, isOnlineHub, payload, delta, cancellationToken);
            }
            else if (descriptor.ClrType == typeof(EmployeeUser))
            {
                (status, conflictSummary, userRevoked, affectedUserId) = await ApplyEmployeeUserAsync(evt, sourceNodeId, isOnlineHub, payload, cancellationToken);
            }
            else if (descriptor.ClrType == typeof(BarOrder))
            {
                (status, conflictSummary) = await ApplyBarOrderAsync(evt, payload, cancellationToken);
            }
            else if (descriptor.ClrType == typeof(BarOrderItem))
            {
                (status, conflictSummary) = await ApplyBarOrderItemAsync(evt, payload, cancellationToken);
            }
            else if (descriptor.ClrType == typeof(BarOrderPayment))
            {
                (status, conflictSummary) = await ApplyBarOrderPaymentAsync(evt, payload, cancellationToken);
            }
            else if (descriptor.Policy == SyncOwnershipPolicy.AppendOnly)
            {
                var inserted = await ApplyAppendOnlyAsync(descriptor, payload, evt.EntityId, cancellationToken);
                if (!inserted) status = SyncInboxStatuses.DuplicateIgnored;
            }
            else
            {
                (status, conflictSummary) = await ApplyGenericEntityAsync(descriptor, evt, sourceNodeId, isOnlineHub, payload, cancellationToken);
            }

            _db.SyncInboxEvents.Add(new SyncInboxEvent
            {
                Id = Guid.NewGuid(),
                EventId = evt.EventId,
                SourceNodeId = sourceNodeId,
                SourceSequence = evt.SequenceNumber,
                BusinessUnitId = evt.BusinessUnitId,
                EntityName = descriptor.EntityName,
                EntityId = evt.EntityId,
                Operation = evt.Operation,
                AggregateVersion = evt.AggregateVersion,
                Status = status,
                ConflictResolution = conflictSummary,
                ReceivedAtUtc = DateTime.UtcNow,
                AppliedAtUtc = DateTime.UtcNow
            });

            await _db.SaveChangesAsync(cancellationToken);
            if (tx != null) await tx.CommitAsync(cancellationToken);

            return new SyncApplyResult(
                new SyncEventAckDto(evt.EventId, status, null, conflictSummary),
                descriptor.BroadcastToPosOnApply && status != SyncInboxStatuses.DuplicateIgnored,
                userRevoked,
                affectedUserId,
                descriptor.EntityName);
        }
        catch (DbUpdateException ex) when (IsUniqueConstraintViolation(ex))
        {
            if (tx != null) await tx.RollbackAsync(cancellationToken);
            _db.ChangeTracker.Clear();
            return new SyncApplyResult(
                new SyncEventAckDto(evt.EventId, SyncInboxStatuses.DuplicateIgnored, "Duplicate EventId ignored."),
                false, false, null, evt.EntityName);
        }
        catch (Exception ex)
        {
            if (tx != null) await tx.RollbackAsync(cancellationToken);
            _db.ChangeTracker.Clear();
            _logger.LogError(ex, "Failed to apply sync event {EventId} ({EntityName}/{EntityId}) from {SourceNode}",
                evt.EventId, evt.EntityName, evt.EntityId, sourceNodeId);
            return new SyncApplyResult(
                new SyncEventAckDto(evt.EventId, SyncInboxStatuses.Failed, ex.Message.Length > 400 ? ex.Message[..400] : ex.Message),
                false, false, null, evt.EntityName);
        }
    }

    private async Task RecordInboxAsync(SyncEventDto evt, string sourceNodeId, string status, string? resolution, string? error, CancellationToken ct)
    {
        using var suppression = SyncSuppressionContext.Enter(sourceNodeId);
        _db.SyncInboxEvents.Add(new SyncInboxEvent
        {
            Id = Guid.NewGuid(),
            EventId = evt.EventId,
            SourceNodeId = sourceNodeId,
            SourceSequence = evt.SequenceNumber,
            BusinessUnitId = evt.BusinessUnitId,
            EntityName = evt.EntityName,
            EntityId = evt.EntityId,
            Operation = evt.Operation,
            AggregateVersion = evt.AggregateVersion,
            Status = status,
            ConflictResolution = resolution,
            ErrorMessage = error,
            ReceivedAtUtc = DateTime.UtcNow,
            AppliedAtUtc = DateTime.UtcNow
        });
        await _db.SaveChangesAsync(ct);
    }

    private async Task ApplyStationStockBalanceAsync(
        SyncEventDto evt,
        Dictionary<string, JsonElement> payload,
        Dictionary<string, JsonElement>? delta,
        CancellationToken ct)
    {
        var id = TryGetGuid(payload, nameof(StationStockBalance.Id)) ?? ParseGuid(evt.EntityId);
        var existing = id.HasValue
            ? await _db.StationStockBalances.FirstOrDefaultAsync(x => x.Id == id.Value, ct)
            : null;

        if (existing == null)
        {
            var stationId = TryGetGuid(payload, nameof(StationStockBalance.BarStationId));
            var productId = TryGetGuid(payload, nameof(StationStockBalance.BarProductId));
            if (stationId.HasValue && productId.HasValue)
            {
                existing = await _db.StationStockBalances
                    .FirstOrDefaultAsync(x => x.BarStationId == stationId.Value && x.BarProductId == productId.Value, ct);
            }
        }

        if (existing == null)
        {
            var entity = new StationStockBalance();
            ApplyJsonToEntity(entity, payload, excludeProps: null);
            _db.StationStockBalances.Add(entity);
            return;
        }

        // Commutative delta reconciliation — NEVER last-write-wins of stock balance!
        if (delta != null)
        {
            var dSealed = TryGetInt(delta, "DeltaSealedUnits") ?? 0;
            var dOpen = TryGetDecimal(delta, "DeltaOpenFraction") ?? 0m;
            var dEmpty = TryGetInt(delta, "DeltaEmptyBottlesOnHand") ?? 0;

            var totalEquiv = (existing.SealedUnits + dSealed) + (existing.OpenFraction + dOpen);
            var newSealed = (int)Math.Floor(totalEquiv);
            var newOpen = Math.Round(totalEquiv - newSealed, 4);
            if (Math.Abs(newOpen) < 0.0005m) newOpen = 0m;

            existing.SealedUnits = newSealed;
            existing.OpenFraction = newOpen;
            existing.EmptyBottlesOnHand = Math.Max(0, existing.EmptyBottlesOnHand + dEmpty);
            existing.UpdatedAt = DateTime.UtcNow;
        }

        if (TryGetInt(payload, nameof(StationStockBalance.MinReorderPoint)) is int minReorder)
            existing.MinReorderPoint = minReorder;
    }

    private async Task<(string Status, string? Conflict)> ApplyBarProductAsync(
        SyncEventDto evt,
        string sourceNodeId,
        bool isOnlineHub,
        Dictionary<string, JsonElement> payload,
        Dictionary<string, JsonElement>? delta,
        CancellationToken ct)
    {
        var id = TryGetGuid(payload, nameof(BarProduct.Id)) ?? ParseGuid(evt.EntityId);
        var existing = id.HasValue
            ? await _db.BarProducts.FirstOrDefaultAsync(x => x.Id == id.Value, ct)
            : null;

        if (existing == null)
        {
            var entity = new BarProduct();
            ApplyJsonToEntity(entity, payload, excludeProps: null);
            _db.BarProducts.Add(entity);
            return (SyncInboxStatuses.Applied, null);
        }

        var status = SyncInboxStatuses.Applied;
        string? conflict = null;

        var incomingUpdated = TryGetDateTime(payload, nameof(BarProduct.UpdatedAt)) ?? evt.OccurredAtUtc;
        var portalWinsConflict = isOnlineHub && existing.UpdatedAt > incomingUpdated.AddMilliseconds(50);

        if (portalWinsConflict && HasCatalogOrPriceDiff(existing, payload))
        {
            _db.SyncConflictRecords.Add(new SyncConflictRecord
            {
                EventId = evt.EventId,
                SourceNodeId = sourceNodeId,
                BusinessUnitId = existing.BusinessUnitId,
                EntityName = nameof(BarProduct),
                EntityId = existing.Id.ToString(),
                Policy = "PortalWinsCatalogAndPrice",
                WinningSide = SyncNodeRoles.OnlineHub,
                Summary = $"Kept newer Portal catalog/price ({existing.PriceTzs}) over older Office edit; stock deltas still applied.",
                LocalSnapshotJson = JsonSerializer.Serialize(new { existing.Name, existing.PriceTzs, existing.TotSellingPriceTzs, existing.CostPriceTzs, existing.IsActive, existing.UpdatedAt }),
                IncomingPayloadJson = evt.PayloadJson
            });
            status = SyncInboxStatuses.ConflictResolved;
            conflict = "OnlineHub catalog/price retained; stock deltas applied.";
        }
        else
        {
            ApplyJsonToEntity(existing, payload, BarProductStockProps);
        }

        // Always apply stock deltas commutatively (NEVER overwrite balance with snapshot!)
        if (delta != null)
        {
            existing.MainStoreUnits += TryGetInt(delta, "DeltaMainStoreUnits") ?? 0;
            existing.FrontBarUnits += TryGetInt(delta, "DeltaFrontBarUnits") ?? 0;
            existing.FrontBarOpenMl += TryGetInt(delta, "DeltaOpenMl") ?? 0;
            existing.UpdatedAt = DateTime.UtcNow;
        }

        return (status, conflict);
    }

    private static bool HasCatalogOrPriceDiff(BarProduct local, Dictionary<string, JsonElement> incoming)
    {
        if (TryGetDecimal(incoming, nameof(BarProduct.PriceTzs)) is decimal p && p != local.PriceTzs) return true;
        if (TryGetDecimal(incoming, nameof(BarProduct.TotSellingPriceTzs)) is decimal tp && tp != local.TotSellingPriceTzs) return true;
        if (TryGetDecimal(incoming, nameof(BarProduct.CostPriceTzs)) is decimal cp && cp != local.CostPriceTzs) return true;
        if (TryGetString(incoming, nameof(BarProduct.Name)) is string n && !string.Equals(n, local.Name, StringComparison.Ordinal)) return true;
        if (TryGetBool(incoming, nameof(BarProduct.IsActive)) is bool a && a != local.IsActive) return true;
        if (TryGetBool(incoming, nameof(BarProduct.IsDeleted)) is bool d && d != local.IsDeleted) return true;
        return false;
    }

    private async Task<(string Status, string? Conflict, bool Revoked, Guid? UserId)> ApplyEmployeeUserAsync(
        SyncEventDto evt,
        string sourceNodeId,
        bool isOnlineHub,
        Dictionary<string, JsonElement> payload,
        CancellationToken ct)
    {
        var id = TryGetGuid(payload, nameof(EmployeeUser.Id)) ?? ParseGuid(evt.EntityId);
        var existing = id.HasValue
            ? await _db.Users.FirstOrDefaultAsync(x => x.Id == id.Value, ct)
            : null;

        if (existing == null)
        {
            var entity = new EmployeeUser();
            ApplyJsonToEntity(entity, payload, null);
            _db.Users.Add(entity);
            return (SyncInboxStatuses.Applied, null, false, entity.Id);
        }

        var incomingUpdated = TryGetDateTime(payload, nameof(EmployeeUser.UpdatedAt)) ?? evt.OccurredAtUtc;
        if (isOnlineHub && existing.UpdatedAt > incomingUpdated.AddMilliseconds(50))
        {
            _db.SyncConflictRecords.Add(new SyncConflictRecord
            {
                EventId = evt.EventId,
                SourceNodeId = sourceNodeId,
                BusinessUnitId = existing.BusinessUnitId,
                EntityName = nameof(EmployeeUser),
                EntityId = existing.Id.ToString(),
                Policy = "PortalWinsIam",
                WinningSide = SyncNodeRoles.OnlineHub,
                Summary = "Kept newer Portal IAM state over older Office user update.",
                IncomingPayloadJson = evt.PayloadJson
            });
            return (SyncInboxStatuses.ConflictResolved, "OnlineHub IAM state retained.", false, existing.Id);
        }

        var previousStamp = existing.SecurityStamp;
        var previousStatus = existing.AccountStatus;
        var previousLocked = existing.IsLocked;

        ApplyJsonToEntity(existing, payload, null);

        var revoked = existing.IsLocked ||
                      existing.AccountStatus != AccountStatus.Active ||
                      existing.SecurityStamp != previousStamp ||
                      existing.IsBarDutyBlocked;

        if (revoked || previousLocked != existing.IsLocked || previousStatus != existing.AccountStatus)
        {
            var tokens = await _db.RefreshTokens
                .Where(t => t.UserId == existing.Id && !t.IsRevoked)
                .ToListAsync(ct);
            foreach (var token in tokens)
            {
                token.IsRevoked = true;
            }
        }

        return (SyncInboxStatuses.Applied, null, revoked, existing.Id);
    }

    private async Task<(string Status, string? Conflict)> ApplyBarOrderAsync(
        SyncEventDto evt,
        Dictionary<string, JsonElement> payload,
        CancellationToken ct)
    {
        var id = TryGetGuid(payload, nameof(BarOrder.Id)) ?? ParseGuid(evt.EntityId);
        var existing = id.HasValue
            ? await _db.BarOrders.FirstOrDefaultAsync(x => x.Id == id.Value, ct)
            : null;

        if (existing == null)
        {
            var entity = new BarOrder();
            ApplyJsonToEntity(entity, payload, null);
            _db.BarOrders.Add(entity);
            return (SyncInboxStatuses.Applied, null);
        }

        // Preserve terminal states monotonically (never regress Paid -> Pending or Completed/Voided -> Open)
        var prevStatus = existing.Status;
        var prevPayStatus = existing.PaymentStatus;
        var prevReceipt = existing.ReceiptNumber;
        ApplyJsonToEntity(existing, payload, null);
        if (prevStatus is BarOrderStatus.Completed or BarOrderStatus.Voided && existing.Status == BarOrderStatus.Open)
            existing.Status = prevStatus;
        if (prevPayStatus == BarPaymentStatus.Paid && existing.PaymentStatus != BarPaymentStatus.Paid)
            existing.PaymentStatus = prevPayStatus;
        if (!string.IsNullOrWhiteSpace(prevReceipt) && string.IsNullOrWhiteSpace(existing.ReceiptNumber))
            typeof(BarOrder).GetProperty(nameof(BarOrder.ReceiptNumber))?.SetValue(existing, prevReceipt);

        return (SyncInboxStatuses.Applied, null);
    }

    private async Task<(string Status, string? Conflict)> ApplyBarOrderItemAsync(
        SyncEventDto evt,
        Dictionary<string, JsonElement> payload,
        CancellationToken ct)
    {
        var id = TryGetGuid(payload, nameof(BarOrderItem.Id)) ?? ParseGuid(evt.EntityId);
        var existing = id.HasValue
            ? await _db.BarOrderItems.FirstOrDefaultAsync(x => x.Id == id.Value, ct)
            : null;

        if (existing == null)
        {
            var entity = new BarOrderItem();
            ApplyJsonToEntity(entity, payload, null);
            _db.BarOrderItems.Add(entity);
            return (SyncInboxStatuses.Applied, null);
        }

        // Immutable historical pricing on existing order items; allow void/amendment flags monotonically
        var origPrice = existing.UnitPriceTzs;
        var origLineTotal = existing.LineTotalTzs;
        var origVoided = existing.IsVoided;
        ApplyJsonToEntity(existing, payload, null);
        existing.UnitPriceTzs = origPrice;
        existing.LineTotalTzs = origLineTotal;
        if (origVoided) existing.IsVoided = true;
        return (SyncInboxStatuses.Applied, null);
    }

    private async Task<(string Status, string? Conflict)> ApplyBarOrderPaymentAsync(
        SyncEventDto evt,
        Dictionary<string, JsonElement> payload,
        CancellationToken ct)
    {
        var id = TryGetGuid(payload, nameof(BarOrderPayment.Id)) ?? ParseGuid(evt.EntityId);
        var existing = id.HasValue
            ? await _db.BarOrderPayments.FirstOrDefaultAsync(x => x.Id == id.Value, ct)
            : null;

        if (existing == null)
        {
            var entity = new BarOrderPayment();
            ApplyJsonToEntity(entity, payload, null);
            _db.BarOrderPayments.Add(entity);
            return (SyncInboxStatuses.Applied, null);
        }

        // Reversal is monotonic and immutable
        if (!existing.IsReversed && TryGetBool(payload, nameof(BarOrderPayment.IsReversed)) == true)
        {
            existing.IsReversed = true;
            existing.ReversedAtUtc = TryGetDateTime(payload, nameof(BarOrderPayment.ReversedAtUtc)) ?? DateTime.UtcNow;
            existing.ReversedByUserId = TryGetGuid(payload, nameof(BarOrderPayment.ReversedByUserId));
            existing.ReversalReason = TryGetString(payload, nameof(BarOrderPayment.ReversalReason));
        }
        return (SyncInboxStatuses.Applied, null);
    }

    private async Task<bool> ApplyAppendOnlyAsync(
        SyncEntityDescriptor descriptor,
        Dictionary<string, JsonElement> payload,
        string entityId,
        CancellationToken ct)
    {
        var pk = ExtractKeyValue(descriptor.ClrType, payload, entityId);
        if (pk != null)
        {
            var existing = await _db.FindAsync(descriptor.ClrType, [pk], ct);
            if (existing != null) return false;
        }

        var entity = Activator.CreateInstance(descriptor.ClrType)!;
        ApplyJsonToEntity(entity, payload, null);
        _db.Add(entity);
        return true;
    }

    private async Task<(string Status, string? Conflict)> ApplyGenericEntityAsync(
        SyncEntityDescriptor descriptor,
        SyncEventDto evt,
        string sourceNodeId,
        bool isOnlineHub,
        Dictionary<string, JsonElement> payload,
        CancellationToken ct)
    {
        var pk = ExtractKeyValue(descriptor.ClrType, payload, evt.EntityId);
        var existing = pk != null ? await _db.FindAsync(descriptor.ClrType, [pk], ct) : null;

        if (existing == null)
        {
            var entity = Activator.CreateInstance(descriptor.ClrType)!;
            ApplyJsonToEntity(entity, payload, null);
            _db.Add(entity);
            return (SyncInboxStatuses.Applied, null);
        }

        if (isOnlineHub && descriptor.Policy == SyncOwnershipPolicy.PortalAuthoritative)
        {
            var localUpdated = TryReadDateTime(existing, "UpdatedAt") ?? TryReadDateTime(existing, "UpdatedAtUtc");
            var incomingUpdated = TryGetDateTime(payload, "UpdatedAt") ?? TryGetDateTime(payload, "UpdatedAtUtc") ?? evt.OccurredAtUtc;
            if (localUpdated.HasValue && localUpdated.Value > incomingUpdated.AddMilliseconds(50))
            {
                _db.SyncConflictRecords.Add(new SyncConflictRecord
                {
                    EventId = evt.EventId,
                    SourceNodeId = sourceNodeId,
                    BusinessUnitId = evt.BusinessUnitId,
                    EntityName = descriptor.EntityName,
                    EntityId = evt.EntityId,
                    Policy = "PortalAuthoritative",
                    WinningSide = SyncNodeRoles.OnlineHub,
                    Summary = $"Kept newer Portal version of {descriptor.EntityName}/{evt.EntityId}.",
                    IncomingPayloadJson = evt.PayloadJson
                });
                return (SyncInboxStatuses.ConflictResolved, $"OnlineHub {descriptor.EntityName} retained.");
            }
        }

        var exclude = descriptor.ClrType == typeof(VenueTable) ? VenueTableLocalLockProps : null;
        ApplyJsonToEntity(existing, payload, exclude);
        return (SyncInboxStatuses.Applied, null);
    }

    private async Task ApplyTombstoneAsync(
        SyncEntityDescriptor descriptor,
        Dictionary<string, JsonElement> payload,
        string entityId,
        CancellationToken ct)
    {
        var pk = ExtractKeyValue(descriptor.ClrType, payload, entityId);
        if (pk == null) return;
        var existing = await _db.FindAsync(descriptor.ClrType, [pk], ct);
        if (existing == null) return;

        if (descriptor.SupportsSoftDelete)
        {
            var isDeletedProp = descriptor.ClrType.GetProperty("IsDeleted");
            var deletedAtProp = descriptor.ClrType.GetProperty("DeletedAt");
            isDeletedProp?.SetValue(existing, true);
            deletedAtProp?.SetValue(existing, DateTime.UtcNow);
        }
        else
        {
            _db.Remove(existing);
        }
    }

    private static void ApplyJsonToEntity(object entity, Dictionary<string, JsonElement> payload, HashSet<string>? excludeProps)
    {
        var props = ScalarPropertyCache.GetOrAdd(entity.GetType(), t =>
            t.GetProperties(BindingFlags.Public | BindingFlags.Instance)
             .Where(p => p.CanRead && p.GetSetMethod(nonPublic: true) != null && IsScalarType(p.PropertyType))
             .ToArray());

        foreach (var prop in props)
        {
            if (excludeProps != null && excludeProps.Contains(prop.Name)) continue;
            if (!payload.TryGetValue(prop.Name, out var elem)) continue;

            try
            {
                var converted = ConvertJsonElement(elem, prop.PropertyType);
                if (converted != null || Nullable.GetUnderlyingType(prop.PropertyType) != null || !prop.PropertyType.IsValueType)
                {
                    prop.SetValue(entity, converted);
                }
            }
            catch
            {
                // Ignore incompatible optional fields cleanly during schema evolution.
            }
        }
    }

    private static bool IsScalarType(Type type)
    {
        var t = Nullable.GetUnderlyingType(type) ?? type;
        return t.IsPrimitive || t.IsEnum ||
               t == typeof(string) || t == typeof(decimal) ||
               t == typeof(DateTime) || t == typeof(DateTimeOffset) ||
               t == typeof(Guid) || t == typeof(TimeSpan);
    }

    private static object? ConvertJsonElement(JsonElement elem, Type targetType)
    {
        if (elem.ValueKind is JsonValueKind.Null or JsonValueKind.Undefined)
            return null;

        var t = Nullable.GetUnderlyingType(targetType) ?? targetType;
        if (t == typeof(string)) return elem.ValueKind == JsonValueKind.String ? elem.GetString() : elem.ToString();
        if (t == typeof(Guid)) return elem.ValueKind == JsonValueKind.String && Guid.TryParse(elem.GetString(), out var g) ? g : null;
        if (t == typeof(int)) return elem.ValueKind == JsonValueKind.Number ? elem.GetInt32() : int.Parse(elem.GetString()!);
        if (t == typeof(long)) return elem.ValueKind == JsonValueKind.Number ? elem.GetInt64() : long.Parse(elem.GetString()!);
        if (t == typeof(decimal)) return elem.ValueKind == JsonValueKind.Number ? elem.GetDecimal() : decimal.Parse(elem.GetString()!, System.Globalization.CultureInfo.InvariantCulture);
        if (t == typeof(double)) return elem.ValueKind == JsonValueKind.Number ? elem.GetDouble() : double.Parse(elem.GetString()!, System.Globalization.CultureInfo.InvariantCulture);
        if (t == typeof(bool)) return elem.ValueKind is JsonValueKind.True or JsonValueKind.False ? elem.GetBoolean() : bool.Parse(elem.GetString()!);
        if (t == typeof(DateTime))
        {
            var dt = DateTime.Parse(elem.GetString()!, null, System.Globalization.DateTimeStyles.RoundtripKind);
            return dt.Kind == DateTimeKind.Unspecified ? DateTime.SpecifyKind(dt, DateTimeKind.Utc) : dt.ToUniversalTime();
        }
        if (t == typeof(DateTimeOffset)) return DateTimeOffset.Parse(elem.GetString()!, null, System.Globalization.DateTimeStyles.RoundtripKind);
        if (t == typeof(TimeSpan)) return TimeSpan.Parse(elem.GetString()!);
        if (t.IsEnum)
        {
            return elem.ValueKind == JsonValueKind.String
                ? Enum.Parse(t, elem.GetString()!, ignoreCase: true)
                : Enum.ToObject(t, elem.GetInt32());
        }
        return null;
    }

    private static object? ExtractKeyValue(Type clrType, Dictionary<string, JsonElement> payload, string entityId)
    {
        var idProp = clrType.GetProperty("Id");
        if (idProp == null) return null;
        if (idProp.PropertyType == typeof(Guid))
            return TryGetGuid(payload, "Id") ?? ParseGuid(entityId);
        if (idProp.PropertyType == typeof(string))
            return TryGetString(payload, "Id") ?? (string.IsNullOrEmpty(entityId) ? null : entityId);
        if (idProp.PropertyType == typeof(int))
            return TryGetInt(payload, "Id") ?? (int.TryParse(entityId, out var i) ? i : null);
        return null;
    }

    private static Dictionary<string, JsonElement> ParseJsonObject(string json)
    {
        using var doc = JsonDocument.Parse(string.IsNullOrWhiteSpace(json) ? "{}" : json);
        var dict = new Dictionary<string, JsonElement>(StringComparer.OrdinalIgnoreCase);
        foreach (var p in doc.RootElement.EnumerateObject())
            dict[p.Name] = p.Value.Clone();
        return dict;
    }

    private static Guid? ParseGuid(string? value) => Guid.TryParse(value, out var g) ? g : null;
    private static Guid? TryGetGuid(Dictionary<string, JsonElement> d, string key) =>
        d.TryGetValue(key, out var e) && e.ValueKind == JsonValueKind.String && Guid.TryParse(e.GetString(), out var g) ? g : null;
    private static string? TryGetString(Dictionary<string, JsonElement> d, string key) =>
        d.TryGetValue(key, out var e) && e.ValueKind == JsonValueKind.String ? e.GetString() : null;
    private static int? TryGetInt(Dictionary<string, JsonElement> d, string key) =>
        d.TryGetValue(key, out var e) && e.ValueKind == JsonValueKind.Number && e.TryGetInt32(out var i) ? i : null;
    private static decimal? TryGetDecimal(Dictionary<string, JsonElement> d, string key) =>
        d.TryGetValue(key, out var e) && e.ValueKind == JsonValueKind.Number && e.TryGetDecimal(out var dec) ? dec : null;
    private static bool? TryGetBool(Dictionary<string, JsonElement> d, string key) =>
        d.TryGetValue(key, out var e) && e.ValueKind is JsonValueKind.True or JsonValueKind.False ? e.GetBoolean() : null;
    private static DateTime? TryGetDateTime(Dictionary<string, JsonElement> d, string key) =>
        d.TryGetValue(key, out var e) && e.ValueKind == JsonValueKind.String &&
        DateTime.TryParse(e.GetString(), null, System.Globalization.DateTimeStyles.RoundtripKind, out var dt)
            ? (dt.Kind == DateTimeKind.Unspecified ? DateTime.SpecifyKind(dt, DateTimeKind.Utc) : dt.ToUniversalTime())
            : null;
    private static DateTime? TryReadDateTime(object obj, string propName)
    {
        var p = obj.GetType().GetProperty(propName);
        if (p?.GetValue(obj) is DateTime dt)
            return dt.Kind == DateTimeKind.Unspecified ? DateTime.SpecifyKind(dt, DateTimeKind.Utc) : dt.ToUniversalTime();
        return null;
    }

    private static bool IsUniqueConstraintViolation(DbUpdateException ex)
    {
        var msg = ex.InnerException?.Message ?? ex.Message;
        return msg.Contains("23505", StringComparison.OrdinalIgnoreCase) ||
               msg.Contains("duplicate key", StringComparison.OrdinalIgnoreCase) ||
               msg.Contains("UNIQUE constraint", StringComparison.OrdinalIgnoreCase);
    }
}
