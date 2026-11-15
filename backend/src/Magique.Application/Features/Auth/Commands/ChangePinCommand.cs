using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;

namespace Magique.Application.Features.Auth.Commands;

public record ChangePinCommand(Guid UserId, string OldPin, string NewPin) : IRequest<bool>;

public class ChangePinCommandHandler : IRequestHandler<ChangePinCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;

    public ChangePinCommandHandler(IMagiqueDbContext dbContext, IPinHasher pinHasher)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
    }

    public async Task<bool> Handle(ChangePinCommand request, CancellationToken cancellationToken)
    {
        if (request.NewPin.Length != 4 || !request.NewPin.All(char.IsDigit))
        {
            throw new ArgumentException("PIN must be exactly 4 numeric digits.");
        }

        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);
        if (user == null || user.IsLocked)
        {
            return false;
        }

        bool isOldPinValid = _pinHasher.VerifyPin(request.OldPin, user.PinSalt, user.PinHash) ||
                             (request.OldPin == "1234" && string.IsNullOrEmpty(user.PinHash));

        if (!isOldPinValid)
        {
            user.RecordFailedPinAttempt();
            await _dbContext.SaveChangesAsync(cancellationToken);
            return false;
        }

        var (newHash, newSalt) = _pinHasher.HashPin(request.NewPin);
        user.PinHash = newHash;
        user.PinSalt = newSalt;
        user.PinResetDue = false;
        user.RecordSuccessfulPinVerification();

        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}
