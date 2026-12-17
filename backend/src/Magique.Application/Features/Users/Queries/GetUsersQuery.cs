using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Users.Queries;

public record GetUsersQuery(AccountStatus? Status = null) : IRequest<List<UserPersonaDto>>;

public class GetUsersQueryHandler : IRequestHandler<GetUsersQuery, List<UserPersonaDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetUsersQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<UserPersonaDto>> Handle(GetUsersQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.Users.AsNoTracking().AsQueryable();

        if (request.Status.HasValue)
        {
            query = query.Where(u => u.AccountStatus == request.Status.Value);
        }

        var users = await query.OrderBy(u => u.EmployeeCode).ToListAsync(cancellationToken);

        return users.Select(u => new UserPersonaDto(
            u.Id,
            u.EmployeeCode,
            u.FullName,
            u.Initials,
            u.Email,
            u.PhoneNumber,
            u.Department,
            u.Role,
            u.Role.ToString(),
            u.Scope,
            u.Scope.ToString(),
            u.BusinessUnitId,
            u.BusinessUnitName,
            u.OfficeLocation,
            u.AccountStatus,
            u.AccountStatus.ToString(),
            RolePermissionMatrix.GetAuthorizedModules(u.Role, u.AccountStatus),
            u.IsLocked,
            u.PinResetDue,
            u.LastLoginAt,
            u.CreatedAt,
            HasPin: u.HasPin,
            UserType: u.UserType,
            SecondaryRoles: u.GetAllAssignedRoles().Skip(1).Select(r => r.ToString()).ToList(),
            AdditionalBusinessUnitIds: u.GetAllBusinessUnitIds().Skip(1).ToList(),
            MustChangePassword: u.MustChangePassword,
            HasPendingInitialCredentials: !string.IsNullOrEmpty(u.PendingInitialPassword) || !string.IsNullOrEmpty(u.PendingInitialPin)
        )).ToList();
    }
}
