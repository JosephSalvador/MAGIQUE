using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Common;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record ChangePinCommand(Guid UserId, string? OldPin, string NewPin, string? CurrentPassword = null) : IRequest<bool>;

public class ChangePinCommandHandler : IRequestHandler<ChangePinCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService? _auditService;
    private readonly IPasswordHasher? _passwordHasher;

    public ChangePinCommandHandler(
        IMagiqueDbContext dbContext,
        IPinHasher pinHasher,
        ISecurityAuditService? auditService = null,
        IPasswordHasher? passwordHasher = null)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _auditService = auditService;
        _passwordHasher = passwordHasher;
    }

    public async Task<bool> Handle(ChangePinCommand request, CancellationToken cancellationToken)
    {
        if (request.NewPin?.Length != 4)
            throw new ArgumentException("New PIN must contain 4 digits.");
        var (isValidPin, pinError) = PasswordValidator.ValidatePin(request.NewPin);
        if (!isValidPin)
        {
            throw new ArgumentException(pinError ?? "PIN must be a valid non-trivial 4-digit code.");
        }

        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);
        if (user == null || user.IsLocked || user.AccountStatus != AccountStatus.Active)
        {
            return false;
        }

        bool isFirstTimeSetup = string.IsNullOrWhiteSpace(user.PinHash) || string.IsNullOrWhiteSpace(user.PinSalt);

        if (!isFirstTimeSetup)
        {
            if (string.IsNullOrWhiteSpace(request.OldPin) && string.IsNullOrEmpty(request.CurrentPassword))
            {
                return false;
            }

            bool isOldPinValid = !string.IsNullOrWhiteSpace(request.OldPin)
                ? _pinHasher.VerifyPin(request.OldPin, user.PinSalt, user.PinHash)
                : _passwordHasher != null && _passwordHasher.VerifyPassword(request.CurrentPassword!, user.PasswordSalt, user.PasswordHash);
            if (!isOldPinValid)
            {
                user.RecordFailedPinAttempt();
                await _dbContext.SaveChangesAsync(cancellationToken);
                if (_auditService != null)
                {
                    await _auditService.LogAsync(
                        action: user.IsLocked ? "ACCOUNT_LOCKED_PIN_CHANGE" : "PIN_CHANGE_FAILED",
                        category: "SECURITY_VIOLATION",
                        resource: "User",
                        resourceId: user.Id.ToString(),
                        actorUserId: user.Id,
                        actorEmployeeCode: user.EmployeeCode,
                        actorName: user.FullName,
                        businessUnitId: user.BusinessUnitId,
                        businessUnitName: user.BusinessUnitName,
                        isSuccess: false,
                        failureReason: "Invalid credential provided during PIN change.",
                        cancellationToken: cancellationToken
                    );
                }
                return false;
            }

            if (_pinHasher.VerifyPin(request.NewPin, user.PinSalt, user.PinHash))
            {
                throw new ArgumentException("New PIN must be different from your current PIN.");
            }
        }

        var (newHash, newSalt) = _pinHasher.HashPin(request.NewPin);
        user.PinHash = newHash;
        user.PinSalt = newSalt;
        user.PinResetDue = false;
        user.PendingInitialPin = null;
        user.RecordSuccessfulPinVerification();

        await _dbContext.SaveChangesAsync(cancellationToken);

        if (_auditService != null)
        {
            await _auditService.LogAsync(
                action: isFirstTimeSetup ? "PIN_INITIALIZED" : "PIN_CHANGED",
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
        }

        return true;
    }
}
