namespace Magique.Domain.Entities;

/// <summary>
/// Automatic Change-Data-Capture (CDC) audit record capturing every Insert, Update, and Delete
/// across all modules with Before/After field diffs and sensitive field redaction.
/// </summary>
public class EntityChangeAuditLog
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;
    public string? CorrelationId { get; set; }

    public Guid? ActorUserId { get; set; }
    public string ActorEmployeeCode { get; set; } = string.Empty;
    public string ActorName { get; set; } = string.Empty;
    public Guid? BusinessUnitId { get; set; }

    public string Module { get; set; } = string.Empty; // Assets, Bar, Invoices, Finance, IAM, Settings
    public string EntityName { get; set; } = string.Empty;
    public string EntityId { get; set; } = string.Empty;
    public string Operation { get; set; } = string.Empty; // Insert, Update, Delete

    public string? ChangedColumns { get; set; }
    public string? OldValuesJson { get; set; }
    public string? NewValuesJson { get; set; }
}
