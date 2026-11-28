using Magique.Domain.Enums;

namespace Magique.Application.Common.Interfaces;

public interface IEmployeeCodeGenerator
{
    string GetPrefixForUserType(UserType userType);
    Task<string> PreviewNextCodeAsync(UserType userType, CancellationToken cancellationToken = default);
    Task<string> GenerateNextCodeAsync(UserType userType, CancellationToken cancellationToken = default);
}
