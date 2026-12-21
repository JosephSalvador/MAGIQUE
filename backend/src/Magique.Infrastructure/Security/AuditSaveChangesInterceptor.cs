using System.Security.Claims;
using System.Text.Json;
using Magique.Domain.Entities;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace Magique.Infrastructure.Security;

/// <summary>
/// Enterprise Change-Data-Capture (CDC) interceptor that automatically records every
/// Insert, Update, and Delete across all entities with Before/After diffs and secret redaction.
/// </summary>
public class AuditSaveChangesInterceptor : SaveChangesInterceptor
{
    private readonly IHttpContextAccessor? _httpContextAccessor;

    private static readonly HashSet<string> SensitiveFragments = new(StringComparer.OrdinalIgnoreCase)
    {
        "Password", "PinHash", "PinSalt", "Salt", "Token", "Secret"
    };

    public AuditSaveChangesInterceptor(IHttpContextAccessor? httpContextAccessor = null)
    {
        _httpContextAccessor = httpContextAccessor;
    }

    public override InterceptionResult<int> SavingChanges(DbContextEventData eventData, InterceptionResult<int> result)
    {
        CaptureChanges(eventData.Context);
        return base.SavingChanges(eventData, result);
    }

    public override ValueTask<InterceptionResult<int>> SavingChangesAsync(
        DbContextEventData eventData,
        InterceptionResult<int> result,
        CancellationToken cancellationToken = default)
    {
        CaptureChanges(eventData.Context);
        return base.SavingChangesAsync(eventData, result, cancellationToken);
    }

    private void CaptureChanges(DbContext? context)
    {
        if (context == null) return;

        var entries = context.ChangeTracker.Entries()
            .Where(e => e.State is EntityState.Added or EntityState.Modified or EntityState.Deleted)
            .Where(e => e.Entity is not EntityChangeAuditLog &&
                        e.Entity is not SecurityAuditLog &&
                        e.Entity is not RefreshToken &&
                        e.Entity is not SyncOutboxEvent &&
                        e.Entity is not SyncInboxEvent &&
                        e.Entity is not SyncCheckpoint &&
                        e.Entity is not SyncConflictRecord &&
                        e.Entity is not SyncAttachmentTransfer &&
                        e.Entity is not SyncNode)
            .ToList();

        if (entries.Count == 0) return;

        var (actorId, actorCode, actorName, correlationId) = ResolveActorContext();
        var logs = new List<EntityChangeAuditLog>(entries.Count);

        foreach (var entry in entries)
        {
            var entityName = entry.Entity.GetType().Name;
            var operation = entry.State switch
            {
                EntityState.Added => "Insert",
                EntityState.Modified => "Update",
                EntityState.Deleted => "Delete",
                _ => "Unknown"
            };

            var entityId = ExtractPrimaryKey(entry);
            var buId = ExtractBusinessUnitId(entry);
            var changedCols = new List<string>();
            var oldValues = new Dictionary<string, object?>();
            var newValues = new Dictionary<string, object?>();

            foreach (var prop in entry.Properties)
            {
                if (prop.Metadata.IsShadowProperty()) continue;
                var propName = prop.Metadata.Name;
                var isSensitive = SensitiveFragments.Any(f => propName.Contains(f, StringComparison.OrdinalIgnoreCase));

                if (entry.State == EntityState.Added)
                {
                    newValues[propName] = isSensitive ? "***REDACTED***" : prop.CurrentValue;
                }
                else if (entry.State == EntityState.Deleted)
                {
                    oldValues[propName] = isSensitive ? "***REDACTED***" : prop.OriginalValue;
                }
                else if (entry.State == EntityState.Modified && prop.IsModified)
                {
                    if (Equals(prop.OriginalValue, prop.CurrentValue)) continue;
                    changedCols.Add(propName);
                    oldValues[propName] = isSensitive ? "***REDACTED***" : prop.OriginalValue;
                    newValues[propName] = isSensitive ? "***REDACTED***" : prop.CurrentValue;
                }
            }

            if (entry.State == EntityState.Modified && changedCols.Count == 0)
                continue;

            logs.Add(new EntityChangeAuditLog
            {
                CorrelationId = correlationId,
                ActorUserId = actorId,
                ActorEmployeeCode = actorCode,
                ActorName = actorName,
                BusinessUnitId = buId,
                Module = MapModule(entityName),
                EntityName = entityName,
                EntityId = entityId,
                Operation = operation,
                ChangedColumns = changedCols.Count > 0 ? string.Join(", ", changedCols) : null,
                OldValuesJson = oldValues.Count > 0 ? JsonSerializer.Serialize(oldValues) : null,
                NewValuesJson = newValues.Count > 0 ? JsonSerializer.Serialize(newValues) : null
            });
        }

        if (logs.Count > 0)
        {
            context.Set<EntityChangeAuditLog>().AddRange(logs);
        }
    }

    private (Guid? ActorId, string ActorCode, string ActorName, string? CorrelationId) ResolveActorContext()
    {
        var http = _httpContextAccessor?.HttpContext;
        if (http == null)
            return (null, "SYSTEM", "System / Background", null);

        var user = http.User;
        Guid? actorId = Guid.TryParse(user.FindFirst(ClaimTypes.NameIdentifier)?.Value, out var uid) ? uid : null;
        var code = user.FindFirst("employeeCode")?.Value ?? user.FindFirst(ClaimTypes.Name)?.Value ?? "SYSTEM";
        var name = user.FindFirst("fullName")?.Value ?? user.FindFirst(ClaimTypes.Email)?.Value ?? "System";
        return (actorId, code, name, http.TraceIdentifier);
    }

    private static string ExtractPrimaryKey(EntityEntry entry)
    {
        var pk = entry.Metadata.FindPrimaryKey();
        if (pk == null) return string.Empty;
        return string.Join("|", pk.Properties.Select(p => entry.Property(p.Name).CurrentValue?.ToString() ?? ""));
    }

    private static Guid? ExtractBusinessUnitId(EntityEntry entry)
    {
        var prop = entry.Properties.FirstOrDefault(p => p.Metadata.Name == "BusinessUnitId");
        if (prop?.CurrentValue is Guid g) return g;
        return null;
    }

    private static string MapModule(string entityName)
    {
        if (entityName.StartsWith("Bar") || entityName.StartsWith("Drink") || entityName.StartsWith("Venue") || entityName.Contains("Station"))
            return "Bar";
        if (entityName.StartsWith("Asset") || entityName.Contains("Maintenance"))
            return "Assets";
        if (entityName.StartsWith("Invoice") || entityName == "PaymentRecord" || entityName == "ClientProfile")
            return "Invoices";
        if (entityName is "ChartOfAccount" or "FiscalPeriod" or "TaxCode" or "FinancialAccount" or "JournalEntry" or "JournalLine" or "FinanceRequest" or "ImprestRetirementLine" or "Vendor")
            return "Finance";
        if (entityName is "EmployeeUser" or "EmployeeProfile" or "RoleDefinition" or "PermissionDefinition" or "RolePermissionGrant" or "UserBusinessUnitRole")
            return "IAM";
        return "System";
    }
}
