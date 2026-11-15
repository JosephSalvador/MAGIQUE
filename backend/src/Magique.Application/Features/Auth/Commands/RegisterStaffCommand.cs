using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record RegisterStaffCommand(
    string FullName,
    string Email,
    string? PhoneNumber,
    string DesiredDepartment,
    Guid? DesiredBusinessUnitId,
    string Password,
    string Pin
) : IRequest<UserPersonaDto>;

public class RegisterStaffCommandHandler : IRequestHandler<RegisterStaffCommand, UserPersonaDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPasswordHasher _passwordHasher;
    private readonly IPinHasher _pinHasher;

    public RegisterStaffCommandHandler(
        IMagiqueDbContext dbContext,
        IPasswordHasher passwordHasher,
        IPinHasher pinHasher)
    {
        _dbContext = dbContext;
        _passwordHasher = passwordHasher;
        _pinHasher = pinHasher;
    }

    public async Task<UserPersonaDto> Handle(RegisterStaffCommand request, CancellationToken cancellationToken)
    {
        var normalizedEmail = request.Email.Trim().ToLowerInvariant();
        bool exists = await _dbContext.Users.AnyAsync(u => u.Email.ToLower() == normalizedEmail, cancellationToken);
        if (exists)
        {
            throw new InvalidOperationException($"An employee account with email '{request.Email}' already exists.");
        }

        if (request.Pin.Length != 4 || !request.Pin.All(char.IsDigit))
        {
            throw new ArgumentException("PIN must be exactly 4 numeric digits.");
        }

        if (string.IsNullOrWhiteSpace(request.Password) || request.Password.Length < 6)
        {
            throw new ArgumentException("Password must be at least 6 characters.");
        }

        string? businessName = null;
        string? officeLocation = null;
        if (request.DesiredBusinessUnitId.HasValue)
        {
            var business = await _dbContext.BusinessUnits
                .FirstOrDefaultAsync(b => b.Id == request.DesiredBusinessUnitId.Value, cancellationToken);
            if (business != null)
            {
                businessName = business.Name;
                officeLocation = business.OfficeLocation;
            }
        }

        var (passwordHash, passwordSalt) = _passwordHasher.HashPassword(request.Password);
        var (pinHash, pinSalt) = _pinHasher.HashPin(request.Pin);

        int count = await _dbContext.Users.CountAsync(cancellationToken);
        string provisionalCode = $"REG-2026-{(count + 1):D3}";

        var parts = request.FullName.Trim().Split(' ', StringSplitOptions.RemoveEmptyEntries);
        string initials = parts.Length > 1
            ? $"{parts[0][0]}{parts[1][0]}".ToUpper()
            : parts[0].Substring(0, Math.Min(2, parts[0].Length)).ToUpper();

        var newUser = new EmployeeUser
        {
            EmployeeCode = provisionalCode,
            FullName = request.FullName.Trim(),
            Initials = initials,
            Email = normalizedEmail,
            PhoneNumber = request.PhoneNumber?.Trim(),
            Department = request.DesiredDepartment.Trim(),
            BusinessUnitId = request.DesiredBusinessUnitId,
            BusinessUnitName = businessName,
            OfficeLocation = officeLocation,
            Scope = UserScope.BusinessUnit,
            Role = UserRole.EmployeeRequester, // Holding role
            AccountStatus = AccountStatus.PendingActivation,
            PasswordHash = passwordHash,
            PasswordSalt = passwordSalt,
            PinHash = pinHash,
            PinSalt = pinSalt,
            IsLocked = false
        };

        await _dbContext.Users.AddAsync(newUser, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        // Access to NOTHING until activated
        var emptyModules = RolePermissionMatrix.GetAuthorizedModules(newUser.Role, newUser.AccountStatus);

        return new UserPersonaDto(
            newUser.Id,
            newUser.EmployeeCode,
            newUser.FullName,
            newUser.Initials,
            newUser.Email,
            newUser.PhoneNumber,
            newUser.Department,
            newUser.Role,
            "Pending Activation",
            newUser.Scope,
            newUser.Scope.ToString(),
            newUser.BusinessUnitId,
            newUser.BusinessUnitName,
            newUser.OfficeLocation,
            newUser.AccountStatus,
            newUser.AccountStatus.ToString(),
            emptyModules,
            newUser.IsLocked,
            newUser.PinResetDue,
            newUser.LastLoginAt,
            newUser.CreatedAt
        );
    }
}
