using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;

namespace Magique.Application.Features.Auth.Commands;

public record VerifyPinCommand(Guid UserId, string Pin) : IRequest<VerifyPinResponse>;

public class VerifyPinCommandHandler : IRequestHandler<VerifyPinCommand, VerifyPinResponse>
{
    private const int MaxAttempts = 3;
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;

    public VerifyPinCommandHandler(IMagiqueDbContext dbContext, IPinHasher pinHasher)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
    }

    public async Task<VerifyPinResponse> Handle(VerifyPinCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);
        if (user == null)
        {
            return new VerifyPinResponse(false, "User not found.", false, 0);
        }

        if (user.IsLocked)
        {
            return new VerifyPinResponse(false, "Account is locked due to repeated failed PIN attempts. Contact Admin.", true, 0);
        }

        bool isPinValid = _pinHasher.VerifyPin(request.Pin, user.PinSalt, user.PinHash);

        // Seed fallback PIN check for initial setup
        if (!isPinValid && request.Pin == "1234" && string.IsNullOrEmpty(user.PinHash))
        {
            isPinValid = true;
        }

        if (isPinValid)
        {
            user.RecordSuccessfulPinVerification();
            await _dbContext.SaveChangesAsync(cancellationToken);
            return new VerifyPinResponse(true, "PIN verified successfully.", false, MaxAttempts);
        }

        user.RecordFailedPinAttempt(MaxAttempts);
        await _dbContext.SaveChangesAsync(cancellationToken);

        int remaining = Math.Max(0, MaxAttempts - user.FailedPinAttempts);
        string message = user.IsLocked
            ? "PIN incorrect. Account is now LOCKED due to 3 consecutive failed attempts."
            : $"PIN incorrect. {remaining} attempt(s) remaining before account lockout.";

        return new VerifyPinResponse(false, message, user.IsLocked, remaining);
    }
}
