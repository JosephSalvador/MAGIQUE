using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;

namespace Magique.Application.Features.Auth.Commands;

public record UnlockUserCommand(Guid UserId, Guid? AdminUserId = null, string? AdminPin = null) : IRequest<bool>;

public class UnlockUserCommandHandler : IRequestHandler<UnlockUserCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IPinHasher? _pinHasher;

    public UnlockUserCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IPinHasher? pinHasher = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _pinHasher = pinHasher;
    }

    public async Task<bool> Handle(UnlockUserCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);
        if (user == null)
        {
            return false;
        }

        EmployeeUser? admin = null;
        if (request.AdminUserId.HasValue)
        {
            admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId.Value, cancellationToken);
        }

        // Step-Up PIN Verification for Admin
        if (_pinHasher != null && !string.IsNullOrWhiteSpace(request.AdminPin) && admin != null && !string.IsNullOrWhiteSpace(admin.PinHash))
        {
            bool isPinValid = _pinHasher.VerifyPin(request.AdminPin, admin.PinSalt, admin.PinHash);
            if (!isPinValid)
            {
                admin.RecordFailedPinAttempt(maxAttempts: 3);
                await _dbContext.SaveChangesAsync(cancellationToken);

                await _auditService.LogAsync(
                    action: "STEP_UP_PIN_FAILED",
                    category: "SECURITY_VIOLATION",
                    resource: "User",
                    resourceId: user.Id.ToString(),
                    actorUserId: admin.Id,
                    actorEmployeeCode: admin.EmployeeCode,
                    actorName: admin.FullName,
                    businessUnitId: admin.BusinessUnitId,
                    businessUnitName: admin.BusinessUnitName,
                    isSuccess: false,
                    failureReason: $"Invalid Admin Security PIN submitted during account unlock. Failed attempt {admin.FailedPinAttempts} of 3.",
                    cancellationToken: cancellationToken
                );

                if (admin.IsLocked)
                {
                    throw new UnauthorizedAccessException("Admin account has been locked due to 3 consecutive invalid PIN entries.");
                }

                throw new UnauthorizedAccessException($"Invalid Admin Security PIN. Operation blocked. {3 - admin.FailedPinAttempts} attempt(s) remaining before admin account is locked.");
            }

            admin.RecordSuccessfulPinVerification();
        }

        user.UnlockUser();
        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "ACCOUNT_UNLOCKED",
            category: "SECURITY",
            resource: "User",
            resourceId: user.Id.ToString(),
            actorUserId: admin?.Id,
            actorEmployeeCode: admin?.EmployeeCode ?? "SYSTEM_ADMIN",
            actorName: admin?.FullName ?? "System Administrator",
            businessUnitId: user.BusinessUnitId,
            businessUnitName: user.BusinessUnitName,
            isSuccess: true,
            metadataJson: $"{{\"UnlockedUser\":\"{user.FullName}\",\"Code\":\"{user.EmployeeCode}\",\"ResetFailedAttempts\":true,\"StepUpVerified\":{(!string.IsNullOrWhiteSpace(request.AdminPin)).ToString().ToLowerInvariant()}}}",
            cancellationToken: cancellationToken
        );

        return true;
    }
}
