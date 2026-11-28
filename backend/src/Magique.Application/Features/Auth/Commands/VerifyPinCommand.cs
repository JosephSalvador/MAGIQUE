using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record VerifyPinCommand(Guid UserId, string Pin) : IRequest<VerifyPinResponse>;

public class VerifyPinCommandHandler : IRequestHandler<VerifyPinCommand, VerifyPinResponse>
{
    private const int DefaultMaxAttempts = 3;
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService? _auditService;
    private readonly INotificationService? _notificationService;
    private readonly ISystemSettingsProvider? _settingsProvider;

    public VerifyPinCommandHandler(
        IMagiqueDbContext dbContext,
        IPinHasher pinHasher,
        ISecurityAuditService? auditService = null,
        INotificationService? notificationService = null,
        ISystemSettingsProvider? settingsProvider = null)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _auditService = auditService;
        _notificationService = notificationService;
        _settingsProvider = settingsProvider;
    }

    public async Task<VerifyPinResponse> Handle(VerifyPinCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);
        if (user == null)
        {
            return new VerifyPinResponse(false, "User not found.", false, 0);
        }

        if (user.AccountStatus != AccountStatus.Active)
        {
            return new VerifyPinResponse(false, $"Account is not active (status: {user.AccountStatus}).", user.IsLocked, 0);
        }

        if (user.IsLocked)
        {
            return new VerifyPinResponse(false, "Account is locked due to repeated failed PIN attempts. Contact Admin.", true, 0);
        }

        if (string.IsNullOrWhiteSpace(user.PinHash) || string.IsNullOrWhiteSpace(user.PinSalt))
        {
            return new VerifyPinResponse(false, "Security PIN is not configured for this account. Contact Admin.", false, 0);
        }

        int maxAttempts = _settingsProvider != null
            ? Math.Clamp(await _settingsProvider.GetIntAsync("security.max_pin_attempts", DefaultMaxAttempts, user.BusinessUnitId, cancellationToken), 2, 6)
            : DefaultMaxAttempts;

        bool isPinValid = _pinHasher.VerifyPin(request.Pin, user.PinSalt, user.PinHash);

        if (isPinValid)
        {
            user.RecordSuccessfulPinVerification();
            await _dbContext.SaveChangesAsync(cancellationToken);
            return new VerifyPinResponse(true, "PIN verified successfully.", false, maxAttempts);
        }

        user.RecordFailedPinAttempt(maxAttempts);
        await _dbContext.SaveChangesAsync(cancellationToken);

        int remaining = Math.Max(0, maxAttempts - user.FailedPinAttempts);
        string message = user.IsLocked
            ? $"PIN incorrect. Account is now LOCKED due to {maxAttempts} consecutive failed attempts."
            : $"PIN incorrect. {remaining} attempt(s) remaining before account lockout.";

        if (_auditService != null)
        {
            await _auditService.LogAsync(
                action: user.IsLocked ? "ACCOUNT_LOCKED_PIN_BRUTE_FORCE" : "PIN_VERIFICATION_FAILED",
                category: user.IsLocked ? "SECURITY_VIOLATION" : "AUTH",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                businessUnitId: user.BusinessUnitId,
                businessUnitName: user.BusinessUnitName,
                isSuccess: false,
                failureReason: message,
                cancellationToken: cancellationToken
            );
        }

        if (user.IsLocked && _notificationService != null)
        {
            await _notificationService.NotifyRolesAsync(
                roles: new[] { UserRole.ManagingDirector, UserRole.SystemAdministrator },
                businessUnitId: user.BusinessUnitId,
                type: "ACCOUNT_LOCKED",
                severity: NotificationSeverity.Critical,
                title: $"Account locked: {user.FullName} ({user.EmployeeCode})",
                message: $"Locked automatically after {maxAttempts} consecutive failed Security PIN attempts. Review and unlock if authorized.",
                targetModule: AppModule.UsersAccess,
                targetTab: "locked_accounts",
                entityId: user.Id.ToString(),
                dedupeKey: $"ACCOUNT_LOCKED:{user.Id}:{DateTime.UtcNow:yyyy-MM-dd-HH}",
                cancellationToken: cancellationToken
            );
        }

        return new VerifyPinResponse(false, message, user.IsLocked, remaining);
    }
}
