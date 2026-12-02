using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Common;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record InviteStaffCommand(
    Guid AdminUserId,
    string FullName,
    string Email,
    string Department,
    Guid BusinessUnitId,
    string? Role = null,
    string? Password = null,
    string? InitialPin = null
) : IRequest<UserPersonaDto>;

public class InviteStaffCommandHandler : IRequestHandler<InviteStaffCommand, UserPersonaDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPasswordHasher _passwordHasher;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService _auditService;
    private readonly IEmployeeCodeGenerator _codeGenerator;

    public InviteStaffCommandHandler(
        IMagiqueDbContext dbContext,
        IPasswordHasher passwordHasher,
        IPinHasher pinHasher,
        ISecurityAuditService auditService,
        IEmployeeCodeGenerator codeGenerator)
    {
        _dbContext = dbContext;
        _passwordHasher = passwordHasher;
        _pinHasher = pinHasher;
        _auditService = auditService;
        _codeGenerator = codeGenerator;
    }

    public async Task<UserPersonaDto> Handle(InviteStaffCommand request, CancellationToken cancellationToken)
    {
        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);
        if (admin == null || admin.AccountStatus != AccountStatus.Active || admin.IsLocked)
        {
            throw new UnauthorizedAccessException("Unauthorized: Caller is not an active administrator.");
        }

        var normalizedEmail = request.Email.Trim().ToLowerInvariant();
        var existingUser = await _dbContext.Users.FirstOrDefaultAsync(u => u.Email.ToLower() == normalizedEmail, cancellationToken);

        var business = await _dbContext.BusinessUnits
            .FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, cancellationToken);
        if (business == null)
        {
            throw new ArgumentException("Specified business unit / subsidiary does not exist.");
        }

        // Parse desired role or default to EmployeeRequester
        UserRole targetRole = UserRole.EmployeeRequester;
        if (!string.IsNullOrWhiteSpace(request.Role) && Enum.TryParse<UserRole>(request.Role, true, out var parsedRole))
        {
            targetRole = parsedRole;
        }

        EmployeeUser userToActivate;

        if (existingUser != null)
        {
            // If already active, return the existing user persona
            if (existingUser.AccountStatus == AccountStatus.Active)
            {
                return CreatePersonaDto(existingUser);
            }

            // If user was in PendingActivation (holding queue), activate them directly!
            userToActivate = existingUser;
            userToActivate.FullName = string.IsNullOrWhiteSpace(request.FullName) ? userToActivate.FullName : request.FullName.Trim();
            userToActivate.Department = request.Department.Trim();
            userToActivate.BusinessUnitId = business.Id;
            userToActivate.BusinessUnitName = business.Name;
            userToActivate.OfficeLocation = business.OfficeLocation ?? "Masaki Creative Hub";
            userToActivate.Role = targetRole;
            userToActivate.AccountStatus = AccountStatus.Active;
            userToActivate.Scope = UserScope.BusinessUnit;
            userToActivate.IsLocked = false;

            if (userToActivate.EmployeeCode.StartsWith("REG-"))
            {
                userToActivate.EmployeeCode = await _codeGenerator.GenerateNextCodeAsync(UserType.Employee, cancellationToken);
            }
        }
        else
        {
            // Fresh invitation directly by Admin: auto-generate official EMP code and mark Active
            var officialCode = await _codeGenerator.GenerateNextCodeAsync(UserType.Employee, cancellationToken);

            var parts = request.FullName.Trim().Split(' ', StringSplitOptions.RemoveEmptyEntries);
            string initials = parts.Length > 1
                ? $"{parts[0][0]}{parts[1][0]}".ToUpper()
                : parts[0].Substring(0, Math.Min(2, parts[0].Length)).ToUpper();

            var rawPassword = string.IsNullOrWhiteSpace(request.Password) ? $"Mgq@{Guid.NewGuid():N}!" : request.Password;
            var (passwordHash, passwordSalt) = _passwordHasher.HashPassword(rawPassword);

            var pinHash = string.Empty;
            var pinSalt = string.Empty;
            bool pinResetDue = true;
            if (!string.IsNullOrWhiteSpace(request.InitialPin) && request.InitialPin.Trim().Length == 4)
            {
                (pinHash, pinSalt) = _pinHasher.HashPin(request.InitialPin.Trim());
                pinResetDue = false;
            }

            userToActivate = new EmployeeUser
            {
                EmployeeCode = officialCode,
                FullName = request.FullName.Trim(),
                Initials = initials,
                Email = normalizedEmail,
                Department = request.Department.Trim(),
                Role = targetRole,
                AccountStatus = AccountStatus.Active, // Instantly Active!
                Scope = UserScope.BusinessUnit,
                BusinessUnitId = business.Id,
                BusinessUnitName = business.Name,
                OfficeLocation = business.OfficeLocation ?? "Masaki Creative Hub",
                PasswordHash = passwordHash,
                PasswordSalt = passwordSalt,
                PinHash = pinHash,
                PinSalt = pinSalt,
                IsLocked = false,
                PinResetDue = pinResetDue,
                CreatedAt = DateTime.UtcNow
            };

            _dbContext.Users.Add(userToActivate);
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "STAFF_INVITED_AND_ACTIVATED",
            category: "USER_ADMINISTRATION",
            resource: "User",
            resourceId: userToActivate.Id.ToString(),
            actorUserId: admin.Id,
            actorEmployeeCode: admin.EmployeeCode,
            actorName: admin.FullName,
            businessUnitId: business.Id,
            businessUnitName: business.Name,
            isSuccess: true,
            metadataJson: $"{{\"InvitedEmail\":\"{normalizedEmail}\",\"Code\":\"{userToActivate.EmployeeCode}\",\"Department\":\"{userToActivate.Department}\"}}",
            cancellationToken: cancellationToken
        );

        return CreatePersonaDto(userToActivate);
    }

    private static UserPersonaDto CreatePersonaDto(EmployeeUser user)
    {
        var authorizedModules = RolePermissionMatrix.GetAuthorizedModules(user.Role, user.AccountStatus);
        return new UserPersonaDto(
            user.Id,
            user.EmployeeCode,
            user.FullName,
            user.Initials,
            user.Email,
            user.PhoneNumber,
            user.Department,
            user.Role,
            user.Role.ToString(),
            user.Scope,
            user.Scope.ToString(),
            user.BusinessUnitId,
            user.BusinessUnitName,
            user.OfficeLocation,
            user.AccountStatus,
            user.AccountStatus.ToString(),
            authorizedModules,
            user.IsLocked,
            user.PinResetDue,
            user.LastLoginAt,
            user.CreatedAt,
            !string.IsNullOrEmpty(user.PinHash)
        );
    }
}
