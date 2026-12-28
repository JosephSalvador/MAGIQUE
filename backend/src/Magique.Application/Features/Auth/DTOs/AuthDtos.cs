using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.DTOs;

public record LoginRequest(string Email, string Password);

public record RegisterStaffRequest(
    string FullName,
    string Email,
    string? PhoneNumber = null,
    string? DesiredDepartment = null,
    Guid? DesiredBusinessUnitId = null, // Assigned by Admin during activation
    string Password = "",
    string? Pin = null // Optional on registration; staff sets 4-digit PIN after login
);

public record ActivateStaffRequest(
    string? OfficialEmployeeCode, // Optional: auto-generated atomically (EMP-1001+, CON-1001+, EXT-1001+) when omitted
    UserRole AssignedRole,
    string Department,
    Guid BusinessUnitId, // Assigned company/branch
    UserScope Scope = UserScope.BusinessUnit, // Global for Owner/Group Directors, BusinessUnit for branch staff
    string? OfficeLocation = null,
    string AdminPin = "",
    Guid? DepartmentId = null,
    UserType UserType = UserType.Employee
);

public record RejectStaffRequest(string Reason, string AdminPin = "");

public record DeactivateStaffRequest(string AdminPin = "");

public record InviteStaffRequest(
    string FullName,
    string Email,
    Guid BusinessUnitId,
    string? Department = null,
    string? Role = null,
    string? Password = null,
    string? InitialPin = null,
    List<string>? SecondaryRoles = null,
    List<Guid>? AdditionalBusinessUnitIds = null
);

public record UpdateStaffRequest(
    string? FullName = null,
    string? PhoneNumber = null,
    string? Department = null,
    UserRole? Role = null,
    UserScope? Scope = null,
    Guid? BusinessUnitId = null,
    string? OfficeLocation = null,
    List<string>? SecondaryRoles = null,
    List<Guid>? AdditionalBusinessUnitIds = null
);

public record UserPersonaDto(
    Guid Id,
    string EmployeeCode,
    string FullName,
    string Initials,
    string Email,
    string? PhoneNumber,
    string Department,
    UserRole Role,
    string RoleTitle,
    UserScope Scope,
    string ScopeName,
    Guid? BusinessUnitId,
    string? BusinessUnitName,
    string? OfficeLocation,
    AccountStatus AccountStatus,
    string AccountStatusName,
    IReadOnlyList<AppModule> AuthorizedModules,
    bool IsLocked,
    bool PinResetDue,
    DateTime? LastLoginAt,
    DateTime CreatedAt,
    bool HasPin = true,
    UserType UserType = UserType.Employee,
    IReadOnlyList<string>? SecondaryRoles = null,
    IReadOnlyList<Guid>? AdditionalBusinessUnitIds = null,
    bool MustChangePassword = false,
    bool HasPendingInitialCredentials = false,
    string? InitialPassword = null,
    string? InitialPin = null,
    IReadOnlyList<string>? Permissions = null
);

public record ChangePasswordRequest(string OldPassword, string NewPassword);

public record AdminResetCredentialsRequest(bool ResetPassword = false, bool ResetPin = false);

public record InitialCredentialsDto(
    Guid UserId,
    string EmployeeCode,
    string FullName,
    string Email,
    string? InitialPassword,
    string? InitialPin,
    bool MustChangePassword,
    bool PinResetDue
);

public record LoginResponse(
    string Token,
    UserPersonaDto User,
    string? RefreshToken = null
);

public record RefreshTokenRequest(string RefreshToken);

public record RefreshTokenResponse(string Token, string RefreshToken);

public record RevokeTokenRequest(string RefreshToken);

public record VerifyPinRequest(Guid UserId, string Pin);

public record VerifyPinResponse(
    bool IsSuccess,
    string Message,
    bool IsLocked,
    int RemainingAttempts
);

public record ChangePinRequest(Guid UserId, string? OldPin, string NewPin);

public record UnlockUserRequest(string AdminPin = "");

// Intelligent Federated Identity (Google SSO) & Terminal Authentication
public record GoogleSsoRequest(
    string? Email = null,
    string? IdToken = null,
    string? GoogleSubjectId = null,
    string? DeviceName = null,
    string? ClientIp = null,
    bool RequestAccessIfUnregistered = false,
    string? PhoneOrNote = null,
    string? FullName = null
);

public record GoogleSsoResponse(
    string Token,
    UserPersonaDto User,
    string? RefreshToken = null,
    bool RequiresPinSetup = false
);

public record TerminalPinLoginRequest(
    string EmployeeCodeOrEmail,
    string Pin,
    string? TerminalCode = null,
    string? ClientIp = null,
    string? SelectedRole = null,
    Guid? TerminalBusinessUnitId = null,
    string? TerminalDeviceToken = null
);

public record TerminalQuickPinLoginRequest(
    string Pin,
    string? TerminalCode = null,
    string? ClientIp = null,
    string? SelectedRole = null,
    Guid? TerminalBusinessUnitId = null,
    string? TerminalDeviceToken = null
);

public record SetInitialPinRequest(
    string Pin
);

public record AdminResetPinRequest(
    string NewPin
);
