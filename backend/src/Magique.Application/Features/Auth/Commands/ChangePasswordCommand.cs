using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record ChangePasswordCommand(Guid UserId, string OldPassword, string NewPassword) : IRequest<bool>;

public class ChangePasswordCommandHandler : IRequestHandler<ChangePasswordCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPasswordHasher _passwordHasher;
    private readonly ISecurityAuditService? _auditService;

    public ChangePasswordCommandHandler(
        IMagiqueDbContext dbContext,
        IPasswordHasher passwordHasher,
        ISecurityAuditService? auditService = null)
    {
        _dbContext = dbContext;
        _passwordHasher = passwordHasher;
        _auditService = auditService;
    }

    public async Task<bool> Handle(ChangePasswordCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.NewPassword) || request.NewPassword.Trim().Length < 6)
        {
            throw new ArgumentException("New password must be at least 6 characters long.");
        }

        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);
        if (user == null || user.IsLocked || user.AccountStatus != AccountStatus.Active)
        {
            return false;
        }

        if (!_passwordHasher.VerifyPassword(request.OldPassword, user.PasswordSalt, user.PasswordHash))
        {
            return false;
        }

        if (request.OldPassword == request.NewPassword)
        {
            throw new ArgumentException("New password must be different from your current password.");
        }

        var (newHash, newSalt) = _passwordHasher.HashPassword(request.NewPassword);
        user.PasswordHash = newHash;
        user.PasswordSalt = newSalt;
        user.MustChangePassword = false;
        // Permanently wipe temporary initial password once the user changes it
        user.PendingInitialPassword = null;
        user.UpdatedAt = DateTime.UtcNow;

        await _dbContext.SaveChangesAsync(cancellationToken);

        if (_auditService != null)
        {
            await _auditService.LogAsync(
                action: "PASSWORD_CHANGED",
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
