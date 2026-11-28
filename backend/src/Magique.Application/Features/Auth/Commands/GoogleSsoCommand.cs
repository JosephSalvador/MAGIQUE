using System;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record GoogleSsoCommand(
    string Email,
    string? IdToken = null,
    string? GoogleSubjectId = null,
    string? DeviceName = null,
    string? ClientIp = null
) : IRequest<GoogleSsoResponse>;

public class GoogleSsoCommandHandler : IRequestHandler<GoogleSsoCommand, GoogleSsoResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IJwtTokenGenerator _jwtTokenGenerator;
    private readonly ISecurityAuditService _auditService;
    private readonly INotificationService? _notificationService;

    public GoogleSsoCommandHandler(
        IMagiqueDbContext dbContext,
        IJwtTokenGenerator jwtTokenGenerator,
        ISecurityAuditService auditService,
        INotificationService? notificationService = null)
    {
        _dbContext = dbContext;
        _jwtTokenGenerator = jwtTokenGenerator;
        _auditService = auditService;
        _notificationService = notificationService;
    }

    public async Task<GoogleSsoResponse> Handle(GoogleSsoCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.Email))
        {
            throw new ArgumentException("Google email address is required.");
        }

        var normalizedEmail = request.Email.Trim().ToLowerInvariant();

        // 1. Closed-Door Zero-Trust Whitelist Lookup
        var user = await _dbContext.Users
            .FirstOrDefaultAsync(u => u.Email.ToLower() == normalizedEmail ||
                                     (!string.IsNullOrEmpty(request.GoogleSubjectId) && u.GoogleSubjectId == request.GoogleSubjectId),
                                 cancellationToken);

        if (user == null)
        {
            await _auditService.LogAsync(
                action: "GOOGLE_SSO_UNREGISTERED_DENIED",
                category: "AUTH_GATE",
                resource: "User",
                resourceId: null,
                isSuccess: false,
                failureReason: $"Unregistered Google account '{normalizedEmail}' attempted sign-in. Access denied at perimeter.",
                metadataJson: JsonSerializer.Serialize(new { Email = normalizedEmail, Device = request.DeviceName ?? "Unknown", Ip = request.ClientIp ?? "Unknown" }),
                cancellationToken: cancellationToken
            );

            throw new UnauthorizedAccessException(
                $"Account '{normalizedEmail}' is not registered on Magique Group staff registry. Please contact your Department Head or HR to activate your access.");
        }

        // 2. Status Enforcement
        if (user.AccountStatus == AccountStatus.Deactivated || user.AccountStatus == AccountStatus.Rejected)
        {
            await _auditService.LogAsync(
                action: "GOOGLE_SSO_BLOCKED_STATUS",
                category: "AUTH_GATE",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                isSuccess: false,
                failureReason: $"Attempted Google SSO login to account with status '{user.AccountStatus}'.",
                cancellationToken: cancellationToken
            );

            throw new UnauthorizedAccessException("Your employee account has been deactivated. Please contact Administration.");
        }

        if (user.IsLocked && user.AccountStatus != AccountStatus.PendingActivation)
        {
            await _auditService.LogAsync(
                action: "GOOGLE_SSO_LOCKED_ACCOUNT",
                category: "AUTH_GATE",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                isSuccess: false,
                failureReason: "Attempted Google SSO login to locked account (security policy violation).",
                cancellationToken: cancellationToken
            );

            throw new UnauthorizedAccessException("Your account is locked due to security policy. Please contact your System Administrator to unlock.");
        }

        // 3. Intelligent Anomaly & Device Detection
        bool isNewDeviceOrLocation = false;
        if (!string.IsNullOrEmpty(request.ClientIp) && user.LastKnownIp != null && user.LastKnownIp != request.ClientIp)
        {
            isNewDeviceOrLocation = true;
        }

        if (isNewDeviceOrLocation)
        {
            await _auditService.LogAsync(
                action: "NEW_LOCATION_LOGIN_DETECTED",
                category: "SECURITY_ANOMALY",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                businessUnitId: user.BusinessUnitId,
                businessUnitName: user.BusinessUnitName,
                isSuccess: true,
                metadataJson: JsonSerializer.Serialize(new
                {
                    PreviousIp = user.LastKnownIp ?? "FirstLogin",
                    CurrentIp = request.ClientIp,
                    Device = request.DeviceName ?? "Browser/App",
                    Timestamp = DateTime.UtcNow
                }),
                cancellationToken: cancellationToken
            );
        }

        // 4. Update Identity & Security Record
        if (!string.IsNullOrEmpty(request.GoogleSubjectId))
        {
            user.GoogleSubjectId = request.GoogleSubjectId;
        }
        if (!string.IsNullOrEmpty(request.ClientIp))
        {
            user.LastKnownIp = request.ClientIp;
        }
        if (!string.IsNullOrEmpty(request.DeviceName))
        {
            user.LastKnownDeviceName = request.DeviceName;
        }

        user.LastLoginAt = DateTime.UtcNow;
        user.RecordSuccessfulLogin();
        await _dbContext.SaveChangesAsync(cancellationToken);

        // 5. Zero-Trust Module Authorization
        var authorizedModules = RolePermissionMatrix.GetAuthorizedModules(user.Role, user.AccountStatus);
        var token = _jwtTokenGenerator.GenerateToken(user, authorizedModules);

        // 6. Refresh Token Generation (Cryptographically Secure)
        string plainRefreshToken = Convert.ToBase64String(System.Security.Cryptography.RandomNumberGenerator.GetBytes(64));
        string tokenHash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(plainRefreshToken))).ToLowerInvariant();

        var refreshTokenEntity = new RefreshToken
        {
            UserId = user.Id,
            TokenHash = tokenHash,
            ExpiresAt = DateTime.UtcNow.AddDays(7),
            CreatedByIp = request.ClientIp ?? "127.0.0.1"
        };
        await _dbContext.RefreshTokens.AddAsync(refreshTokenEntity, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        // 7. Security Audit
        await _auditService.LogAsync(
            action: "GOOGLE_SSO_LOGIN_SUCCESS",
            category: "AUTH",
            resource: "User",
            resourceId: user.Id.ToString(),
            actorUserId: user.Id,
            actorEmployeeCode: user.EmployeeCode,
            actorName: user.FullName,
            businessUnitId: user.BusinessUnitId,
            businessUnitName: user.BusinessUnitName,
            isSuccess: true,
            metadataJson: JsonSerializer.Serialize(new
            {
                Provider = "Google",
                Email = normalizedEmail,
                Device = request.DeviceName ?? "Magique App",
                HasPin = user.HasPin
            }),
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
            HasPin: user.HasPin
        );

        return new GoogleSsoResponse(
            Token: token,
            User: personaDto,
            RefreshToken: plainRefreshToken,
            RequiresPinSetup: !user.HasPin
        );
    }
}
