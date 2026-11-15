using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.DTOs;

public record LoginRequest(string Email, string Password);

public record RegisterStaffRequest(
    string FullName,
    string Email,
    string? PhoneNumber,
    string DesiredDepartment,
    Guid? DesiredBusinessUnitId, // Selected company/office during self-registration
    string Password,
    string Pin // 4-digit PIN
);

public record ActivateStaffRequest(
    string OfficialEmployeeCode, // e.g. EMP-025
    UserRole AssignedRole,
    string Department,
    Guid BusinessUnitId, // Assigned company/branch
    UserScope Scope = UserScope.BusinessUnit, // Global for Owner/Group Directors, BusinessUnit for branch staff
    string? OfficeLocation = null,
    string AdminPin = ""
);

public record RejectStaffRequest(string Reason, string AdminPin = "");

public record DeactivateStaffRequest(string AdminPin = "");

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
    DateTime CreatedAt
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

public record ChangePinRequest(Guid UserId, string OldPin, string NewPin);

public record UnlockUserRequest(string AdminPin = "");
