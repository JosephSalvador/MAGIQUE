using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;

namespace Magique.Application.Features.Auth.Commands;

public record UnlockUserCommand(Guid UserId, Guid? AdminUserId = null) : IRequest<bool>;

public class UnlockUserCommandHandler : IRequestHandler<UnlockUserCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public UnlockUserCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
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
            metadataJson: $"{{\"UnlockedUser\":\"{user.FullName}\",\"Code\":\"{user.EmployeeCode}\",\"ResetFailedAttempts\":true}}",
            cancellationToken: cancellationToken
        );

        return true;
    }
}
