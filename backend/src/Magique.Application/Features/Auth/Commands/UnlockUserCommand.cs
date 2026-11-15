using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;

namespace Magique.Application.Features.Auth.Commands;

public record UnlockUserCommand(Guid UserId) : IRequest<bool>;

public class UnlockUserCommandHandler : IRequestHandler<UnlockUserCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;

    public UnlockUserCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> Handle(UnlockUserCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);
        if (user == null)
        {
            return false;
        }

        user.UnlockUser();
        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}
