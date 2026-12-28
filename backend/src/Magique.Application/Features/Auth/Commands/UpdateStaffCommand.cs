using System.Security.Cryptography;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Common;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record UpdateStaffCommand(
    Guid UserId,
    Guid AdminUserId,
    string? FullName = null,
    string? PhoneNumber = null,
    string? Department = null,
    UserRole? Role = null,
    UserScope? Scope = null,
    Guid? BusinessUnitId = null,
    string? OfficeLocation = null,
    List<string>? SecondaryRoles = null,
    List<Guid>? AdditionalBusinessUnitIds = null
) : IRequest<UserPersonaDto>;

public class UpdateStaffCommandHandler : IRequestHandler<UpdateStaffCommand, UserPersonaDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public UpdateStaffCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<UserPersonaDto> Handle(UpdateStaffCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users
            .FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);

        if (user == null) throw new KeyNotFoundException($"User with ID '{request.UserId}' not found.");

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);
        bool securitySensitiveChange = false;

        if (!string.IsNullOrWhiteSpace(request.FullName)) user.FullName = request.FullName.Trim();
        if (request.PhoneNumber != null) user.PhoneNumber = request.PhoneNumber.Trim();
        if (!string.IsNullOrWhiteSpace(request.Department)) user.Department = request.Department.Trim();
        if (request.Role.HasValue && request.Role.Value != user.Role)
        {
            // Prevent privilege escalation above caller authority
            if (admin != null && admin.Role is not (UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator))
            {
                if (request.Role.Value is UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator or UserRole.DirectorOfOperations)
                    throw new UnauthorizedAccessException("Cannot assign a role exceeding your authority.");
            }
            user.Role = request.Role.Value;
            securitySensitiveChange = true;
        }
        if (request.SecondaryRoles != null)
        {
            var parsedSec = new List<UserRole>();
            foreach (var raw in request.SecondaryRoles)
            {
                if (!string.IsNullOrWhiteSpace(raw))
                {
                    var norm = raw.Replace(" ", string.Empty).Replace("_", string.Empty).Replace("-", string.Empty).Trim();
                    if (Enum.TryParse<UserRole>(norm, true, out var secRole) && secRole != user.Role && !parsedSec.Contains(secRole))
                    {
                        if (admin != null && admin.Role is not (UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator))
                        {
                            if (secRole is UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator or UserRole.DirectorOfOperations)
                                throw new UnauthorizedAccessException("Cannot assign a secondary role exceeding your authority.");
                        }
                        parsedSec.Add(secRole);
                    }
                }
            }
            user.SetSecondaryRoles(parsedSec);
            securitySensitiveChange = true;
        }
        if (request.AdditionalBusinessUnitIds != null)
        {
            user.SetAdditionalBusinessUnits(request.AdditionalBusinessUnitIds);
            securitySensitiveChange = true;
        }
        if (request.Scope.HasValue && request.Scope.Value != user.Scope)
        {
            user.Scope = request.Scope.Value;
            securitySensitiveChange = true;
        }
        if (!string.IsNullOrWhiteSpace(request.OfficeLocation)) user.OfficeLocation = request.OfficeLocation.Trim();

        if (request.BusinessUnitId.HasValue && request.BusinessUnitId.Value != Guid.Empty)
        {
            var bu = await _dbContext.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId.Value, cancellationToken);
            if (bu != null)
            {
                if (user.BusinessUnitId != bu.Id) securitySensitiveChange = true;
                user.BusinessUnitId = bu.Id;
                user.BusinessUnitName = bu.Name;
            }
        }

        if (securitySensitiveChange)
        {
            user.SecurityStamp = Guid.NewGuid();
            var tokens = await _dbContext.RefreshTokens.Where(t => t.UserId == user.Id).ToListAsync(cancellationToken);
            if (tokens.Count > 0) _dbContext.RefreshTokens.RemoveRange(tokens);
        }

        user.UpdatedAt = DateTime.UtcNow;
        await _dbContext.SaveChangesAsync(cancellationToken);
        await _auditService.LogAsync(
            action: "STAFF_PROFILE_UPDATED",
            category: "USER_ADMINISTRATION",
            resource: "EmployeeUser",
            resourceId: user.Id.ToString(),
            actorUserId: admin?.Id,
            actorEmployeeCode: admin?.EmployeeCode,
            actorName: admin?.FullName,
            isSuccess: true,
            metadataJson: $"{{\"Target\":\"{user.FullName}\",\"Role\":\"{user.Role}\",\"Department\":\"{user.Department}\"}}",
            cancellationToken: cancellationToken);

        var authorizedModules = RolePermissionMatrix.GetAuthorizedModules(user.Role, user.AccountStatus);
        return new UserPersonaDto(
            user.Id,
            user.EmployeeCode,
            user.FullName,
            user.Initials,
            user.Email,
            user.PhoneNumber,
            user.Department,
            user.Role,
            user.Role.ToString(),
            user.Scope,
            user.Scope.ToString(),
            user.BusinessUnitId,
            user.BusinessUnitName,
            user.OfficeLocation,
            user.AccountStatus,
            user.AccountStatus.ToString(),
            authorizedModules,
            user.IsLocked,
            user.PinResetDue,
            user.LastLoginAt,
            user.CreatedAt,
            HasPin: !string.IsNullOrEmpty(user.PinHash),
            SecondaryRoles: user.GetAllAssignedRoles().Skip(1).Select(r => r.ToString()).ToList(),
            AdditionalBusinessUnitIds: user.GetAllBusinessUnitIds().Skip(1).ToList()
        );
    }
}

public record AdminResetStaffPinCommand(
    Guid TargetUserId,
    Guid AdminUserId,
    string NewPin
) : IRequest<bool>;

public class AdminResetStaffPinCommandHandler : IRequestHandler<AdminResetStaffPinCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService _auditService;

    public AdminResetStaffPinCommandHandler(
        IMagiqueDbContext dbContext,
        IPinHasher pinHasher,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _auditService = auditService;
    }

    public async Task<bool> Handle(AdminResetStaffPinCommand request, CancellationToken cancellationToken)
    {
        var cleanPin = request.NewPin?.Trim() ?? string.Empty;
        if (cleanPin.Length != 4 || !cleanPin.All(char.IsDigit))
        {
            throw new ArgumentException("4-digit numeric PIN is required.");
        }

        var user = await _dbContext.Users
            .FirstOrDefaultAsync(u => u.Id == request.TargetUserId, cancellationToken);
        if (user == null)
        {
            throw new KeyNotFoundException($"User with ID '{request.TargetUserId}' not found.");
        }

        var (hash, salt) = _pinHasher.HashPin(cleanPin);
        user.PinHash = hash;
        user.PinSalt = salt;
        user.FailedPinAttempts = 0;
        user.IsLocked = false;
        user.PinResetDue = false;
        user.PendingInitialPin = null;
        user.SecurityStamp = Guid.NewGuid();
        user.UpdatedAt = DateTime.UtcNow;

        var pinTokens = await _dbContext.RefreshTokens.Where(t => t.UserId == user.Id).ToListAsync(cancellationToken);
        if (pinTokens.Count > 0) _dbContext.RefreshTokens.RemoveRange(pinTokens);

        await _dbContext.SaveChangesAsync(cancellationToken);

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "STAFF_PIN_RESET_BY_ADMIN",
            category: "USER_ADMINISTRATION",
            resource: "EmployeeUser",
            resourceId: user.Id.ToString(),
            actorUserId: admin?.Id,
            actorEmployeeCode: admin?.EmployeeCode,
            actorName: admin?.FullName,
            isSuccess: true,
            metadataJson: $"{{\"Target\":\"{user.FullName}\",\"Code\":\"{user.EmployeeCode}\"}}",
            cancellationToken: cancellationToken);

        return true;
    }
}

public record AdminLockUserCommand(
    Guid TargetUserId,
    Guid AdminUserId,
    string AdminPin
) : IRequest<bool>;

public class AdminLockUserCommandHandler : IRequestHandler<AdminLockUserCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService _auditService;

    public AdminLockUserCommandHandler(
        IMagiqueDbContext dbContext,
        IPinHasher pinHasher,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _auditService = auditService;
    }

    public async Task<bool> Handle(AdminLockUserCommand request, CancellationToken cancellationToken)
    {
        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);
        if (admin == null || !_pinHasher.VerifyPin(request.AdminPin?.Trim() ?? string.Empty, admin.PinSalt, admin.PinHash))
        {
            throw new UnauthorizedAccessException("Invalid administrator security PIN.");
        }

        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.TargetUserId, cancellationToken);
        if (user == null)
        {
            throw new KeyNotFoundException($"User with ID '{request.TargetUserId}' not found.");
        }
        if (user.Id == admin.Id)
        {
            throw new InvalidOperationException("You cannot lock your own active administrator account.");
        }

        user.IsLocked = true;
        user.SecurityStamp = Guid.NewGuid();
        user.UpdatedAt = DateTime.UtcNow;
        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "STAFF_ACCOUNT_LOCKED_BY_ADMIN",
            category: "SECURITY_GOVERNANCE",
            resource: "EmployeeUser",
            resourceId: user.Id.ToString(),
            actorUserId: admin.Id,
            actorEmployeeCode: admin.EmployeeCode,
            actorName: admin.FullName,
            isSuccess: true,
            metadataJson: $"{{\"Target\":\"{user.FullName}\",\"Code\":\"{user.EmployeeCode}\"}}",
            cancellationToken: cancellationToken);

        return true;
    }
}

public record AdminResetStaffCredentialsCommand(
    Guid TargetUserId,
    Guid AdminUserId,
    bool ResetPassword,
    bool ResetPin
) : IRequest<InitialCredentialsDto>;

public class AdminResetStaffCredentialsCommandHandler : IRequestHandler<AdminResetStaffCredentialsCommand, InitialCredentialsDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPasswordHasher _passwordHasher;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService _auditService;

    public AdminResetStaffCredentialsCommandHandler(
        IMagiqueDbContext dbContext,
        IPasswordHasher passwordHasher,
        IPinHasher pinHasher,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _passwordHasher = passwordHasher;
        _pinHasher = pinHasher;
        _auditService = auditService;
    }

    public async Task<InitialCredentialsDto> Handle(AdminResetStaffCredentialsCommand request, CancellationToken cancellationToken)
    {
        if (!request.ResetPassword && !request.ResetPin)
        {
            throw new ArgumentException("Select at least Password or PIN to reset.");
        }

        var user = await _dbContext.Users
            .FirstOrDefaultAsync(u => u.Id == request.TargetUserId, cancellationToken);
        if (user == null)
        {
            throw new KeyNotFoundException($"User with ID '{request.TargetUserId}' not found.");
        }

        string? generatedPassword = null;
        string? generatedPin = null;

        if (request.ResetPassword)
        {
            generatedPassword = GenerateInitialPassword();
            var (pHash, pSalt) = _passwordHasher.HashPassword(generatedPassword);
            user.PasswordHash = pHash;
            user.PasswordSalt = pSalt;
            user.FailedLoginAttempts = 0;
            user.LockoutEnd = null;
            user.MustChangePassword = true;
            user.PendingInitialPassword = generatedPassword;
        }

        if (request.ResetPin)
        {
            generatedPin = GenerateStrongInitialPin();
            var (pinHash, pinSalt) = _pinHasher.HashPin(generatedPin);
            user.PinHash = pinHash;
            user.PinSalt = pinSalt;
            user.FailedPinAttempts = 0;
            user.PinResetDue = true;
            user.PendingInitialPin = generatedPin;
        }

        user.IsLocked = false;
        if (user.AccountStatus == AccountStatus.Locked)
        {
            user.AccountStatus = AccountStatus.Active;
        }
        user.SecurityStamp = Guid.NewGuid();
        user.UpdatedAt = DateTime.UtcNow;

        var credTokens = await _dbContext.RefreshTokens.Where(t => t.UserId == user.Id).ToListAsync(cancellationToken);
        if (credTokens.Count > 0) _dbContext.RefreshTokens.RemoveRange(credTokens);

        await _dbContext.SaveChangesAsync(cancellationToken);

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "STAFF_CREDENTIALS_RESET_BY_ADMIN",
            category: "USER_ADMINISTRATION",
            resource: "EmployeeUser",
            resourceId: user.Id.ToString(),
            actorUserId: admin?.Id,
            actorEmployeeCode: admin?.EmployeeCode,
            actorName: admin?.FullName,
            isSuccess: true,
            metadataJson: $"{{\"Target\":\"{user.FullName}\",\"Code\":\"{user.EmployeeCode}\",\"ResetPassword\":{request.ResetPassword.ToString().ToLowerInvariant()},\"ResetPin\":{request.ResetPin.ToString().ToLowerInvariant()}}}",
            cancellationToken: cancellationToken);

        return new InitialCredentialsDto(
            user.Id,
            user.EmployeeCode,
            user.FullName,
            user.Email,
            user.PendingInitialPassword,
            user.PendingInitialPin,
            user.MustChangePassword,
            user.PinResetDue
        );
    }

    private static string GenerateInitialPassword()
    {
        const string letters = "ABCDEFGHJKLMNPQRSTUVWXYZ";
        char c1 = letters[RandomNumberGenerator.GetInt32(letters.Length)];
        char c2 = letters[RandomNumberGenerator.GetInt32(letters.Length)];
        int digits = RandomNumberGenerator.GetInt32(1000, 10000);
        return $"Mgq@{c1}{c2}{digits}";
    }

    private static string GenerateStrongInitialPin()
    {
        for (int i = 0; i < 50; i++)
        {
            string candidate = RandomNumberGenerator.GetInt32(1000, 10000).ToString();
            var (valid, _) = PasswordValidator.ValidatePin(candidate);
            if (valid) return candidate;
        }
        return "4829";
    }
}
