using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Dedicated HR / Employment Profile record (0..1 with iam.users).
/// Supports both active system users AND future non-login HR/payroll staff (UserId = null).
/// </summary>
public class EmployeeProfile
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid? UserId { get; set; }
    public string EmployeeCode { get; set; } = string.Empty; // e.g. EMP-1001, CON-1001, EMP-001 (reserved band)
    public UserType EmploymentType { get; set; } = UserType.Employee;
    public Guid? BusinessUnitId { get; set; }
    public Guid? DepartmentId { get; set; }
    public Guid? LocationId { get; set; }
    public Guid? ManagerProfileId { get; set; }
    public string DepartmentName { get; set; } = string.Empty;
    public string JobTitle { get; set; } = string.Empty;
    public string? OfficeLocation { get; set; }
    public DateTime HireDate { get; set; } = DateTime.UtcNow;
    public DateTime? TerminationDate { get; set; }
    public bool IsActive { get; set; } = true;
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
