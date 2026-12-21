using System.Data;
using System.Reflection;
using System.Text.Json;
using Magique.Application.Common.Sync;
using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.EntityFrameworkCore.Storage;

namespace Magique.Infrastructure.Sync;

/// <summary>
/// Captures syncable entity mutations into sync.sync_outbox_events inside the exact same
/// database transaction as the business write. Suppressed automatically during remote apply.
/// </summary>
public sealed class SyncOutboxSaveChangesInterceptor : SaveChangesInterceptor
{
    private readonly SyncOptions _options;

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = false
    };

    private static readonly PropertyInfo? ReceiptNumberProperty =
        typeof(BarOrder).GetProperty(nameof(BarOrder.ReceiptNumber), BindingFlags.Public | BindingFlags.Instance);

    public SyncOutboxSaveChangesInterceptor(SyncOptions options)
    {
        _options = options;
    }

    public override InterceptionResult<int> SavingChanges(DbContextEventData eventData, InterceptionResult<int> result)
    {
        if (eventData.Context != null)
        {
            PreAllocateBarOrderReceiptNumbers(eventData.Context);
            CaptureOutboxEvents(eventData.Context);
        }
        return base.SavingChanges(eventData, result);
    }

    public override async ValueTask<InterceptionResult<int>> SavingChangesAsync(
        DbContextEventData eventData,
        InterceptionResult<int> result,
        CancellationToken cancellationToken = default)
    {
        if (eventData.Context != null)
        {
            await PreAllocateBarOrderReceiptNumbersAsync(eventData.Context, cancellationToken);
            CaptureOutboxEvents(eventData.Context);
        }
        return await base.SavingChangesAsync(eventData, result, cancellationToken);
    }

    private void PreAllocateBarOrderReceiptNumbers(DbContext context)
    {
        if (!_options.Enabled || SyncSuppressionContext.IsApplyingRemoteEvent) return;
        if (!context.Database.IsNpgsql()) return;

        foreach (var entry in context.ChangeTracker.Entries<BarOrder>()
                     .Where(e => e.State == EntityState.Added && string.IsNullOrWhiteSpace(e.Entity.ReceiptNumber)))
        {
            var conn = context.Database.GetDbConnection();
            var shouldClose = conn.State != ConnectionState.Open;
            if (shouldClose) conn.Open();
            try
            {
                using var cmd = conn.CreateCommand();
                cmd.CommandText = "SELECT hospitality.allocate_order_number(@venue)";
                var p = cmd.CreateParameter();
                p.ParameterName = "venue";
                p.Value = entry.Entity.BusinessUnitId;
                cmd.Parameters.Add(p);
                var currentTx = context.Database.CurrentTransaction;
                if (currentTx != null) cmd.Transaction = currentTx.GetDbTransaction();
                var allocated = cmd.ExecuteScalar()?.ToString();
                if (!string.IsNullOrWhiteSpace(allocated))
                {
                    ReceiptNumberProperty?.SetValue(entry.Entity, allocated);
                }
            }
            finally
            {
                if (shouldClose) conn.Close();
            }
        }
    }

    private async Task PreAllocateBarOrderReceiptNumbersAsync(DbContext context, CancellationToken cancellationToken)
    {
        if (!_options.Enabled || SyncSuppressionContext.IsApplyingRemoteEvent) return;
        if (!context.Database.IsNpgsql()) return;

        foreach (var entry in context.ChangeTracker.Entries<BarOrder>()
                     .Where(e => e.State == EntityState.Added && string.IsNullOrWhiteSpace(e.Entity.ReceiptNumber)))
        {
            var conn = context.Database.GetDbConnection();
            var shouldClose = conn.State != ConnectionState.Open;
            if (shouldClose) await conn.OpenAsync(cancellationToken);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = "SELECT hospitality.allocate_order_number(@venue)";
                var p = cmd.CreateParameter();
                p.ParameterName = "venue";
                p.Value = entry.Entity.BusinessUnitId;
                cmd.Parameters.Add(p);
                var currentTx = context.Database.CurrentTransaction;
                if (currentTx != null) cmd.Transaction = currentTx.GetDbTransaction();
                var allocated = (await cmd.ExecuteScalarAsync(cancellationToken))?.ToString();
                if (!string.IsNullOrWhiteSpace(allocated))
                {
                    ReceiptNumberProperty?.SetValue(entry.Entity, allocated);
                }
            }
            finally
            {
                if (shouldClose) await conn.CloseAsync();
            }
        }
    }

    private void CaptureOutboxEvents(DbContext context)
    {
        if (!_options.Enabled || SyncSuppressionContext.IsApplyingRemoteEvent) return;

        var pending = context.ChangeTracker.Entries()
            .Where(e => e.State is EntityState.Added or EntityState.Modified or EntityState.Deleted)
            .ToList();

        if (pending.Count == 0) return;

        var nowUtc = DateTime.UtcNow;
        var outboxEvents = new List<SyncOutboxEvent>();

        foreach (var entry in pending)
        {
            if (!SyncEntityRegistry.TryGetByType(entry.Entity.GetType(), out var descriptor))
                continue;

            var operation = entry.State switch
            {
                EntityState.Added => SyncOperations.Insert,
                EntityState.Modified => SyncOperations.Update,
                EntityState.Deleted => SyncOperations.Tombstone,
                _ => SyncOperations.Update
            };

            // Skip no-op updates
            if (entry.State == EntityState.Modified &&
                !entry.Properties.Any(p => !p.Metadata.IsShadowProperty() && p.IsModified && !Equals(p.OriginalValue, p.CurrentValue)))
            {
                continue;
            }

            var entityId = ExtractPrimaryKey(entry);
            var businessUnitId = ExtractBusinessUnitId(entry);
            var payload = SerializeScalarProperties(entry);
            var deltaJson = BuildStockDeltaJson(entry);

            var aggregateVersion = ResolveAggregateVersion(entry, nowUtc);

            outboxEvents.Add(new SyncOutboxEvent
            {
                EventId = Guid.NewGuid(),
                OriginNodeId = string.IsNullOrWhiteSpace(_options.NodeId) ? "local-node" : _options.NodeId,
                BusinessUnitId = businessUnitId,
                Priority = descriptor.Priority,
                EntityName = descriptor.EntityName,
                EntityId = entityId,
                Operation = operation,
                AggregateVersion = aggregateVersion,
                PayloadJson = payload,
                DeltaJson = deltaJson,
                OccurredAtUtc = nowUtc,
                DeliveryState = SyncDeliveryStates.Pending,
                AttemptCount = 0
            });
        }

        if (outboxEvents.Count > 0)
        {
            context.Set<SyncOutboxEvent>().AddRange(outboxEvents);
        }
    }

    private static string ExtractPrimaryKey(EntityEntry entry)
    {
        var pk = entry.Metadata.FindPrimaryKey();
        if (pk == null) return string.Empty;
        return string.Join("|", pk.Properties.Select(p => entry.Property(p.Name).CurrentValue?.ToString() ?? string.Empty));
    }

    private static Guid? ExtractBusinessUnitId(EntityEntry entry)
    {
        var buProp = entry.Properties.FirstOrDefault(p =>
            p.Metadata.Name is "BusinessUnitId" or "ToBusinessUnitId" or "FromBusinessUnitId");
        if (buProp?.CurrentValue is Guid g && g != Guid.Empty) return g;

        if (entry.Entity is BusinessUnit bu && bu.Id != Guid.Empty) return bu.Id;

        if (entry.Entity is BarOrderItem item && item.BarOrder != null && item.BarOrder.BusinessUnitId != Guid.Empty)
            return item.BarOrder.BusinessUnitId;

        return null;
    }

    private static string SerializeScalarProperties(EntityEntry entry)
    {
        var dict = new Dictionary<string, object?>(StringComparer.Ordinal);
        foreach (var prop in entry.Properties)
        {
            if (prop.Metadata.IsShadowProperty()) continue;
            var value = entry.State == EntityState.Deleted ? prop.OriginalValue : prop.CurrentValue;
            if (value is Enum e)
                dict[prop.Metadata.Name] = e.ToString();
            else if (value is DateTime dt)
                dict[prop.Metadata.Name] = DateTime.SpecifyKind(dt, DateTimeKind.Utc).ToString("O");
            else
                dict[prop.Metadata.Name] = value;
        }
        return JsonSerializer.Serialize(dict, JsonOptions);
    }

    private static string? BuildStockDeltaJson(EntityEntry entry)
    {
        if (entry.Entity is StationStockBalance ssb)
        {
            if (entry.State == EntityState.Added)
            {
                return JsonSerializer.Serialize(new
                {
                    DeltaSealedUnits = ssb.SealedUnits,
                    DeltaOpenFraction = ssb.OpenFraction,
                    DeltaEmptyBottlesOnHand = ssb.EmptyBottlesOnHand
                }, JsonOptions);
            }
            if (entry.State == EntityState.Modified)
            {
                var origSealed = Convert.ToInt32(entry.Property(nameof(StationStockBalance.SealedUnits)).OriginalValue ?? 0);
                var origOpen = Convert.ToDecimal(entry.Property(nameof(StationStockBalance.OpenFraction)).OriginalValue ?? 0m);
                var origEmpty = Convert.ToInt32(entry.Property(nameof(StationStockBalance.EmptyBottlesOnHand)).OriginalValue ?? 0);
                var dSealed = ssb.SealedUnits - origSealed;
                var dOpen = ssb.OpenFraction - origOpen;
                var dEmpty = ssb.EmptyBottlesOnHand - origEmpty;
                if (dSealed == 0 && dOpen == 0m && dEmpty == 0) return null;
                return JsonSerializer.Serialize(new
                {
                    DeltaSealedUnits = dSealed,
                    DeltaOpenFraction = dOpen,
                    DeltaEmptyBottlesOnHand = dEmpty
                }, JsonOptions);
            }
        }
        else if (entry.Entity is BarProduct bp)
        {
            if (entry.State == EntityState.Added)
            {
                return JsonSerializer.Serialize(new
                {
                    DeltaMainStoreUnits = bp.MainStoreUnits,
                    DeltaFrontBarUnits = bp.FrontBarUnits,
                    DeltaOpenMl = bp.FrontBarOpenMl
                }, JsonOptions);
            }
            if (entry.State == EntityState.Modified)
            {
                var origMain = Convert.ToInt32(entry.Property(nameof(BarProduct.MainStoreUnits)).OriginalValue ?? 0);
                var origFront = Convert.ToInt32(entry.Property(nameof(BarProduct.FrontBarUnits)).OriginalValue ?? 0);
                var origMl = Convert.ToInt32(entry.Property(nameof(BarProduct.FrontBarOpenMl)).OriginalValue ?? 0);
                var dMain = bp.MainStoreUnits - origMain;
                var dFront = bp.FrontBarUnits - origFront;
                var dMl = bp.FrontBarOpenMl - origMl;
                if (dMain == 0 && dFront == 0 && dMl == 0) return null;
                return JsonSerializer.Serialize(new
                {
                    DeltaMainStoreUnits = dMain,
                    DeltaFrontBarUnits = dFront,
                    DeltaOpenMl = dMl
                }, JsonOptions);
            }
        }
        return null;
    }

    private static long ResolveAggregateVersion(EntityEntry entry, DateTime nowUtc)
    {
        var updatedProp = entry.Properties.FirstOrDefault(p => p.Metadata.Name is "UpdatedAt" or "UpdatedAtUtc");
        if (updatedProp?.CurrentValue is DateTime dt)
            return DateTime.SpecifyKind(dt, DateTimeKind.Utc).Ticks;
        return nowUtc.Ticks;
    }
}
