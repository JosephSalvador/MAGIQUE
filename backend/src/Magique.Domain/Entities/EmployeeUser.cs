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
    public string? SecondaryRolesCsv { get; set; }
    public AccountStatus AccountStatus { get; set; } = AccountStatus.PendingActivation;

    public IReadOnlyList<UserRole> GetAllAssignedRoles()
    {
        var list = new List<UserRole> { Role };
        if (!string.IsNullOrWhiteSpace(SecondaryRolesCsv))
        {
            foreach (var raw in SecondaryRolesCsv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
            {
                if (Enum.TryParse<UserRole>(raw, true, out var parsed) && !list.Contains(parsed))
                {
                    list.Add(parsed);
                }
            }
        }
        return list;
    }

    public void SetSecondaryRoles(IEnumerable<UserRole>? roles)
    {
        if (roles == null)
        {
            SecondaryRolesCsv = null;
            return;
        }
        var clean = roles.Where(r => r != Role).Distinct().Select(r => r.ToString()).ToList();
        SecondaryRolesCsv = clean.Count == 0 ? null : string.Join(',', clean);
    }
    public EmployeeProfile? EmployeeProfile { get; set; }

    // Multi-Business Scope: Global (Owner / Group MD), Category (Division Overseer), or BusinessUnit (branch/company staff)
    public UserScope Scope { get; set; } = UserScope.BusinessUnit;
    public string? AssignedCategory { get; set; } // e.g. "HospitalityBar" when Scope == UserScope.Category
    public Guid? BusinessUnitId { get; set; }
    public string? BusinessUnitName { get; set; }
    public string? AdditionalBusinessUnitIdsCsv { get; set; }
    public string? OfficeLocation { get; set; }

    public IReadOnlyList<Guid> GetAllBusinessUnitIds()
    {
        var list = new List<Guid>();
        if (BusinessUnitId.HasValue && BusinessUnitId.Value != Guid.Empty)
        {
            list.Add(BusinessUnitId.Value);
        }
        if (!string.IsNullOrWhiteSpace(AdditionalBusinessUnitIdsCsv))
        {
            foreach (var raw in AdditionalBusinessUnitIdsCsv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
            {
                if (Guid.TryParse(raw, out var gid) && gid != Guid.Empty && !list.Contains(gid))
                {
                    list.Add(gid);
                }
            }
        }
        return list;
    }

    public void SetAdditionalBusinessUnits(IEnumerable<Guid>? ids)
    {
        if (ids == null)
        {
            AdditionalBusinessUnitIdsCsv = null;
            return;
        }
        var clean = ids.Where(id => id != Guid.Empty && id != BusinessUnitId).Distinct().Select(id => id.ToString()).ToList();
        AdditionalBusinessUnitIdsCsv = clean.Count == 0 ? null : string.Join(',', clean);
    }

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
    public bool MustChangePassword { get; set; } = false;

    // Bar/POS Duty Opt-Out: Every active staff member is ON DUTY by default; Manager can block specific staff off-duty.
    public bool IsBarDutyBlocked { get; set; } = false;
    public string? BarDutyBlockReason { get; set; }

    // One-time Initial Credentials: viewable by staff-invite admins ONLY until first login/change, then wiped.
    public string? PendingInitialPassword { get; set; }
    public string? PendingInitialPin { get; set; }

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

    public bool IsGroupOwner => Scope == UserScope.Global ||
        Role is UserRole.ManagingDirector or UserRole.ExecutiveOwner or UserRole.DirectorOfOperations;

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
