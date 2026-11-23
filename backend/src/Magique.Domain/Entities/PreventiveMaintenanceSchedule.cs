namespace Magique.Domain.Entities;

public class PreventiveMaintenanceSchedule
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid AssetItemId { get; set; }
    public string TaskTitle { get; set; } = string.Empty;
    public int FrequencyIntervalDays { get; set; } = 90;
    public int? MileageIntervalKm { get; set; }
    public DateTime? LastCompletedDate { get; set; }
    public DateTime NextDueDate { get; set; }
    public decimal? EstimatedCostTzs { get; set; }
    public string? AssignedFundiName { get; set; }
    public string? AssignedFundiPhone { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
