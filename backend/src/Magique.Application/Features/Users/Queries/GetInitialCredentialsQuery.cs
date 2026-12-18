using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;

namespace Magique.Application.Features.Users.Queries;

public record GetInitialCredentialsQuery(Guid TargetUserId) : IRequest<InitialCredentialsDto?>;

public class GetInitialCredentialsQueryHandler : IRequestHandler<GetInitialCredentialsQuery, InitialCredentialsDto?>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetInitialCredentialsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<InitialCredentialsDto?> Handle(GetInitialCredentialsQuery request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users
            .AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == request.TargetUserId, cancellationToken);

        if (user == null)
        {
            return null;
        }

        if (string.IsNullOrEmpty(user.PendingInitialPassword) && string.IsNullOrEmpty(user.PendingInitialPin))
        {
            return null;
        }

        return new InitialCredentialsDto(
            user.Id,
            user.EmployeeCode,
            user.FullName,
            user.Email,
            user.PendingInitialPassword,
            user.PendingInitialPin,
            user.MustChangePassword,
            user.PinResetDue
        );
    }
}
