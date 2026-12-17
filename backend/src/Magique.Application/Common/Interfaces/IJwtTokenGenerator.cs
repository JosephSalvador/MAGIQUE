using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Common.Interfaces;

public interface IJwtTokenGenerator
{
    string GenerateToken(EmployeeUser user, IReadOnlyList<AppModule> authorizedModules);
    string GenerateToken(EmployeeUser user, IReadOnlyList<AppModule> authorizedModules, UserRole? activeRoleOverride)
        => GenerateToken(user, authorizedModules);
}
