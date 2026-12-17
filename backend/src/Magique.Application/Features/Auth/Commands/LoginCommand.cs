using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record LoginCommand(string Email, string Password) : IRequest<LoginResponse>;

public class LoginCommandHandler : IRequestHandler<LoginCommand, LoginResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPasswordHasher _passwordHasher;
    private readonly IJwtTokenGenerator _jwtTokenGenerator;
    private readonly ISecurityAuditService _auditService;
    private readonly ISystemSettingsProvider? _settingsProvider;

    public LoginCommandHandler(
        IMagiqueDbContext dbContext,
        IPasswordHasher passwordHasher,
        IJwtTokenGenerator jwtTokenGenerator,
        ISecurityAuditService auditService,
        ISystemSettingsProvider? settingsProvider = null)
    {
        _dbContext = dbContext;
        _passwordHasher = passwordHasher;
        _jwtTokenGenerator = jwtTokenGenerator;
        _auditService = auditService;
        _settingsProvider = settingsProvider;
    }

    public async Task<LoginResponse> Handle(LoginCommand request, CancellationToken cancellationToken)
    {
        var normalizedEmail = request.Email.Trim().ToLowerInvariant();
        var user = await _dbContext.Users
            .FirstOrDefaultAsync(u => u.Email.ToLower() == normalizedEmail, cancellationToken);

        if (user == null)
        {
            await _auditService.LogAsync(
                action: "LOGIN_FAILURE",
                category: "AUTH",
                resource: "User",
                resourceId: null,
                isSuccess: false,
                failureReason: $"Attempted login for non-existent email: {normalizedEmail}",
                cancellationToken: cancellationToken
            );
            throw new UnauthorizedAccessException("Invalid email or password.");
        }

        if (user.AccountStatus == AccountStatus.Deactivated || user.AccountStatus == AccountStatus.Rejected)
        {
            await _auditService.LogAsync(
                action: "LOGIN_BLOCKED",
                category: "AUTH",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                businessUnitId: user.BusinessUnitId,
                businessUnitName: user.BusinessUnitName,
                isSuccess: false,
                failureReason: $"Attempted login to disabled account with status {user.AccountStatus}",
                cancellationToken: cancellationToken
            );
            throw new UnauthorizedAccessException("Account is disabled. Access denied.");
        }

        if (user.IsLocked && user.AccountStatus != AccountStatus.PendingActivation)
        {
            await _auditService.LogAsync(
                action: "LOGIN_LOCKED_ACCOUNT",
                category: "AUTH",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                businessUnitId: user.BusinessUnitId,
                businessUnitName: user.BusinessUnitName,
                isSuccess: false,
                failureReason: "Attempted login to locked account (exceeded max PIN or login attempts)",
                cancellationToken: cancellationToken
            );
            throw new UnauthorizedAccessException("Account is locked due to security policy. Please contact your System Administrator.");
        }

        bool isPasswordValid = _passwordHasher.VerifyPassword(request.Password, user.PasswordSalt, user.PasswordHash);

        if (!isPasswordValid)
        {
            int maxLoginAttempts = _settingsProvider != null
                ? Math.Clamp(await _settingsProvider.GetIntAsync("security.max_login_attempts", 5, user.BusinessUnitId, cancellationToken), 3, 10)
                : 5;

            user.RecordFailedLoginAttempt(maxAttempts: maxLoginAttempts);
            await _dbContext.SaveChangesAsync(cancellationToken);

            if (user.IsLocked)
            {
                await _auditService.LogAsync(
                    action: "ACCOUNT_LOCKED_PASSWORD_BRUTE_FORCE",
                    category: "SECURITY_VIOLATION",
                    resource: "User",
                    resourceId: user.Id.ToString(),
                    actorUserId: user.Id,
                    actorEmployeeCode: user.EmployeeCode,
                    actorName: user.FullName,
                    businessUnitId: user.BusinessUnitId,
                    businessUnitName: user.BusinessUnitName,
                    isSuccess: false,
                    failureReason: $"Account locked after {maxLoginAttempts} consecutive failed login attempts (brute-force defense triggered)",
                    metadataJson: $"{{\"MaxAttempts\":{maxLoginAttempts},\"IsLocked\":true,\"ActionRequired\":\"AdminUnlock\"}}",
                    cancellationToken: cancellationToken
                );
                throw new UnauthorizedAccessException($"Account has been locked due to {maxLoginAttempts} consecutive failed login attempts. Please contact your System Administrator.");
            }

            int remaining = Math.Max(0, maxLoginAttempts - user.FailedLoginAttempts);
            await _auditService.LogAsync(
                action: "LOGIN_BAD_CREDENTIALS",
                category: "AUTH",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                businessUnitId: user.BusinessUnitId,
                businessUnitName: user.BusinessUnitName,
                isSuccess: false,
                failureReason: $"Invalid password provided. Attempt {user.FailedLoginAttempts} of {maxLoginAttempts}",
                metadataJson: $"{{\"FailedAttempts\":{user.FailedLoginAttempts},\"RemainingAttempts\":{remaining}}}",
                cancellationToken: cancellationToken
            );
            throw new UnauthorizedAccessException($"Invalid email or password. You have {remaining} attempt(s) remaining before your account is locked.");
        }

        user.RecordSuccessfulLogin();
        await _dbContext.SaveChangesAsync(cancellationToken);

        // Zero-Trust: If user is PendingActivation or ClientPortal, internal modules are EMPTY
        var authorizedModules = user.UserType == UserType.ClientPortal
            ? Array.Empty<AppModule>()
            : RolePermissionMatrix.GetAuthorizedModules(user.Role, user.AccountStatus);
        var token = _jwtTokenGenerator.GenerateToken(user, authorizedModules);

        await _auditService.LogAsync(
            action: "LOGIN_SUCCESS",
            category: "AUTH",
            resource: "User",
            resourceId: user.Id.ToString(),
            actorUserId: user.Id,
            actorEmployeeCode: user.EmployeeCode,
            actorName: user.FullName,
            businessUnitId: user.BusinessUnitId,
            businessUnitName: user.BusinessUnitName,
            isSuccess: true,
            cancellationToken: cancellationToken
        );

        var personaDto = new UserPersonaDto(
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
            HasPin: !string.IsNullOrWhiteSpace(user.PinHash) && !string.IsNullOrWhiteSpace(user.PinSalt),
            UserType: user.UserType,
            SecondaryRoles: user.GetAllAssignedRoles().Skip(1).Select(r => r.ToString()).ToList(),
            AdditionalBusinessUnitIds: user.GetAllBusinessUnitIds().Skip(1).ToList(),
            MustChangePassword: user.MustChangePassword
        );

        // Issue Cryptographically Secure Refresh Token (7-day validity)
        string plainRefreshToken = Convert.ToBase64String(System.Security.Cryptography.RandomNumberGenerator.GetBytes(64));
        string tokenHash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(plainRefreshToken))).ToLowerInvariant();

        var refreshTokenEntity = new RefreshToken
        {
            UserId = user.Id,
            TokenHash = tokenHash,
            ExpiresAt = DateTime.UtcNow.AddDays(7)
        };
        await _dbContext.RefreshTokens.AddAsync(refreshTokenEntity, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        return new LoginResponse(token, personaDto, plainRefreshToken);
    }
}
