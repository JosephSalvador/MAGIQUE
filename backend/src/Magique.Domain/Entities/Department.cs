namespace Magique.Domain.Entities;

public class Department
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid? ParentDepartmentId { get; set; }
    public Guid? ManagerUserId { get; set; }
    public string Code { get; set; } = string.Empty; // e.g. PROD, OPS, BAR, FIN
    public string Name { get; set; } = string.Empty; // e.g. Production & Media, Bar Dispensing
    public string? Description { get; set; }
    public bool IsActive { get; set; } = true;
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
