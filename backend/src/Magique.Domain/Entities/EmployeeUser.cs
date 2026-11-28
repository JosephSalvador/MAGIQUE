using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class EmployeeUser
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string EmployeeCode { get; set; } = string.Empty; // e.g. EMP-017 or REG-2026-001
    public string FullName { get; set; } = string.Empty;
    public string Initials { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;
    public string? PhoneNumber { get; set; }
    public UserType UserType { get; set; } = UserType.Employee;
    public Guid? DepartmentId { get; set; }
    public string Department { get; set; } = string.Empty;
    public UserRole Role { get; set; } = UserRole.EmployeeRequester;
    public AccountStatus AccountStatus { get; set; } = AccountStatus.PendingActivation;
    public EmployeeProfile? EmployeeProfile { get; set; }

    // Multi-Business Scope: Global (Owner / Group MD) vs BusinessUnit (branch/company staff)
    public UserScope Scope { get; set; } = UserScope.BusinessUnit;
    public Guid? BusinessUnitId { get; set; }
    public string? BusinessUnitName { get; set; }
    public string? OfficeLocation { get; set; }

    // Web/Desktop Password
    public string PasswordHash { get; set; } = string.Empty;
    public string PasswordSalt { get; set; } = string.Empty;
    public int FailedLoginAttempts { get; set; } = 0;
    public DateTime? LockoutEnd { get; set; }

    // 4-Digit Digital Handshake PIN (Argon2id)
    public string PinHash { get; set; } = string.Empty;
    public string PinSalt { get; set; } = string.Empty;
    public int FailedPinAttempts { get; set; } = 0;
    public bool IsLocked { get; set; } = false;
    public bool PinResetDue { get; set; } = false;

    // Intelligent Federated Identity & Anomaly Detection
    public string? GoogleSubjectId { get; set; }
    public string? LastKnownIp { get; set; }
    public string? LastKnownDeviceName { get; set; }
    public bool HasPin => !string.IsNullOrWhiteSpace(PinHash);

    // Security stamp for instant session revocation
    public Guid SecurityStamp { get; set; } = Guid.NewGuid();

    // Administrative Activation Tracking
    public Guid? ActivatedByUserId { get; set; }
    public DateTime? ActivatedAt { get; set; }
    public string? RejectionReason { get; set; }

    public DateTime? LastLoginAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public bool IsGroupOwner => Scope == UserScope.Global || Role == UserRole.ManagingDirector;

    public void Activate(
        Guid adminUserId,
        string officialEmployeeCode,
        UserRole role,
        string department,
        Guid? businessUnitId = null,
        string? businessUnitName = null,
        UserScope scope = UserScope.BusinessUnit,
        string? officeLocation = null)
    {
        AccountStatus = AccountStatus.Active;
        EmployeeCode = officialEmployeeCode;
        Role = role;
        Department = department;
        BusinessUnitId = businessUnitId;
        BusinessUnitName = businessUnitName;
        Scope = scope;
        OfficeLocation = officeLocation;
        ActivatedByUserId = adminUserId;
        ActivatedAt = DateTime.UtcNow;
        IsLocked = false;
        SecurityStamp = Guid.NewGuid();
        UpdatedAt = DateTime.UtcNow;
    }

    public void Reject(Guid adminUserId, string reason)
    {
        AccountStatus = AccountStatus.Rejected;
        RejectionReason = reason;
        IsLocked = true;
        SecurityStamp = Guid.NewGuid();
        UpdatedAt = DateTime.UtcNow;
    }

    public void Deactivate(Guid adminUserId)
    {
        AccountStatus = AccountStatus.Deactivated;
        IsLocked = true;
        SecurityStamp = Guid.NewGuid(); // Revokes active JWT sessions
        UpdatedAt = DateTime.UtcNow;
    }

    public void RecordSuccessfulLogin()
    {
        FailedLoginAttempts = 0;
        LockoutEnd = null;
        LastLoginAt = DateTime.UtcNow;
        UpdatedAt = DateTime.UtcNow;
    }

    public void RecordFailedLoginAttempt(int maxAttempts = 5)
    {
        FailedLoginAttempts++;
        if (FailedLoginAttempts >= maxAttempts)
        {
            IsLocked = true;
            AccountStatus = AccountStatus.Locked;
            SecurityStamp = Guid.NewGuid(); // Immediate revocation of any sessions
        }
        UpdatedAt = DateTime.UtcNow;
    }

    public void RecordSuccessfulPinVerification()
    {
        FailedPinAttempts = 0;
        UpdatedAt = DateTime.UtcNow;
    }

    public void RecordFailedPinAttempt(int maxAttempts = 3)
    {
        FailedPinAttempts++;
        if (FailedPinAttempts >= maxAttempts)
        {
            IsLocked = true;
            AccountStatus = AccountStatus.Locked;
            SecurityStamp = Guid.NewGuid();
        }
        UpdatedAt = DateTime.UtcNow;
    }

    public void UnlockUser()
    {
        IsLocked = false;
        if (AccountStatus == AccountStatus.Locked)
        {
            AccountStatus = AccountStatus.Active;
        }
        FailedPinAttempts = 0;
        FailedLoginAttempts = 0;
        LockoutEnd = null;
        SecurityStamp = Guid.NewGuid();
        UpdatedAt = DateTime.UtcNow;
    }
}
