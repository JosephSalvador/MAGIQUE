using System.Security.Cryptography;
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
    string? Department,
    Guid BusinessUnitId,
    string? Role = null,
    string? Password = null,
    string? InitialPin = null,
    List<string>? SecondaryRoles = null,
    List<Guid>? AdditionalBusinessUnitIds = null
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

        var resolvedDepartment = ResolveDepartment(targetRole, request.Department);

        var parsedSecondaryRoles = new List<UserRole>();
        if (request.SecondaryRoles != null)
        {
            foreach (var rawSec in request.SecondaryRoles)
            {
                if (!string.IsNullOrWhiteSpace(rawSec) &&
                    Enum.TryParse<UserRole>(rawSec.Trim(), true, out var secRole) &&
                    secRole != targetRole &&
                    !parsedSecondaryRoles.Contains(secRole))
                {
                    parsedSecondaryRoles.Add(secRole);
                }
            }
        }

        // BarOperationsManager / GroupBarManager can only provision bar floor/counter/cashier/kitchen staff within their accessible Business Units.
        var callerRoles = admin.GetAllAssignedRoles();
        bool isExecutive = callerRoles.Any(r => r is UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator or UserRole.DirectorOfOperations);
        if (!isExecutive && (callerRoles.Contains(UserRole.BarOperationsManager) || callerRoles.Contains(UserRole.GroupBarManager)))
        {
            bool IsAllowedForBarManager(UserRole r) =>
                r == UserRole.WaiterFloorStaff ||
                r == UserRole.FrontBarBartender ||
                r == UserRole.BarCashier ||
                r == UserRole.KitchenChef ||
                (callerRoles.Contains(UserRole.GroupBarManager) && (r == UserRole.BarSupervisor || r == UserRole.MainStoreManager));

            if (!IsAllowedForBarManager(targetRole) || parsedSecondaryRoles.Any(r => !IsAllowedForBarManager(r)))
            {
                throw new UnauthorizedAccessException(
                    "Manager cannot assign a role exceeding their authority.");
            }
            var allowedUnits = admin.GetAllBusinessUnitIds().ToHashSet();
            if (!allowedUnits.Contains(business.Id) ||
                (request.AdditionalBusinessUnitIds?.Any(id => !allowedUnits.Contains(id)) ?? false))
            {
                throw new UnauthorizedAccessException(
                    "Manager can only register staff for their assigned outlet(s).");
            }
        }

        EmployeeUser userToActivate;

        if (existingUser != null)
        {
            // If already active, assign this outlet as additional access (do NOT duplicate the user account!)
            if (existingUser.AccountStatus == AccountStatus.Active)
            {
                var currentUnits = existingUser.GetAllBusinessUnitIds().ToList();
                if (!currentUnits.Contains(business.Id))
                {
                    var extras = currentUnits.Where(id => id != existingUser.BusinessUnitId).ToList();
                    extras.Add(business.Id);
                    existingUser.SetAdditionalBusinessUnits(extras);
                    existingUser.UpdatedAt = DateTime.UtcNow;
                    await _dbContext.SaveChangesAsync(cancellationToken);
                }
                return CreatePersonaDto(existingUser);
            }

            // If user was in PendingActivation (holding queue), activate them directly!
            userToActivate = existingUser;
            userToActivate.FullName = string.IsNullOrWhiteSpace(request.FullName) ? userToActivate.FullName : request.FullName.Trim();
            userToActivate.Department = resolvedDepartment;
            userToActivate.BusinessUnitId = business.Id;
            userToActivate.BusinessUnitName = business.Name;
            userToActivate.OfficeLocation = business.OfficeLocation ?? "Masaki Creative Hub";
            userToActivate.Role = targetRole;
            userToActivate.SetSecondaryRoles(parsedSecondaryRoles);
            userToActivate.SetAdditionalBusinessUnits(request.AdditionalBusinessUnitIds);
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

            var rawPassword = string.IsNullOrWhiteSpace(request.Password)
                ? GenerateInitialPassword()
                : request.Password.Trim();
            var (passwordHash, passwordSalt) = _passwordHasher.HashPassword(rawPassword);

            var rawPin = (!string.IsNullOrWhiteSpace(request.InitialPin) &&
                          request.InitialPin.Trim().Length == 4 &&
                          request.InitialPin.Trim().All(char.IsDigit))
                ? request.InitialPin.Trim()
                : GenerateStrongInitialPin();
            var (pinHash, pinSalt) = _pinHasher.HashPin(rawPin);

            userToActivate = new EmployeeUser
            {
                EmployeeCode = officialCode,
                FullName = request.FullName.Trim(),
                Initials = initials,
                Email = normalizedEmail,
                Department = resolvedDepartment,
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
                PinResetDue = true,
                MustChangePassword = true,
                PendingInitialPassword = rawPassword,
                PendingInitialPin = rawPin,
                CreatedAt = DateTime.UtcNow
            };
            userToActivate.SetSecondaryRoles(parsedSecondaryRoles);
            userToActivate.SetAdditionalBusinessUnits(request.AdditionalBusinessUnitIds);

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

    private static string GenerateInitialPassword()
    {
        const string letters = "ABCDEFGHJKLMNPQRSTUVWXYZ";
        char c1 = letters[RandomNumberGenerator.GetInt32(letters.Length)];
        char c2 = letters[RandomNumberGenerator.GetInt32(letters.Length)];
        int digits = RandomNumberGenerator.GetInt32(1000, 10000);
        return $"Mgq@{c1}{c2}{digits}";
    }

    private static string GenerateStrongInitialPin()
    {
        for (int i = 0; i < 50; i++)
        {
            string candidate = RandomNumberGenerator.GetInt32(1000, 10000).ToString();
            var (valid, _) = PasswordValidator.ValidatePin(candidate);
            if (valid) return candidate;
        }
        return "4829";
    }

    private static string ResolveDepartment(UserRole role, string? requestedDepartment)
    {
        if (!string.IsNullOrWhiteSpace(requestedDepartment))
        {
            return requestedDepartment.Trim();
        }
        return role switch
        {
            UserRole.WaiterFloorStaff => "Floor Service",
            UserRole.FrontBarBartender => "Bar Dispensing",
            UserRole.BarCashier => "Cashier",
            UserRole.KitchenChef => "Kitchen",
            UserRole.BarSupervisor => "Bar Floor",
            UserRole.BarOperationsManager => "Hospitality Management",
            UserRole.MainStoreManager => "Main Store",
            UserRole.AssetStoreKeeper => "Main Store",
            UserRole.AccountantBilling => "Finance & Billing",
            UserRole.InventoryAuditor => "Audit & Compliance",
            UserRole.DepartmentHead => "Department Management",
            UserRole.ManagingDirector => "Executive Governance",
            UserRole.SystemAdministrator => "IT & Security",
            _ => "Operations",
        };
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
            HasPin: !string.IsNullOrEmpty(user.PinHash),
            SecondaryRoles: user.GetAllAssignedRoles().Skip(1).Select(r => r.ToString()).ToList(),
            AdditionalBusinessUnitIds: user.GetAllBusinessUnitIds().Skip(1).ToList(),
            MustChangePassword: user.MustChangePassword,
            HasPendingInitialCredentials: !string.IsNullOrEmpty(user.PendingInitialPassword) || !string.IsNullOrEmpty(user.PendingInitialPin),
            InitialPassword: user.PendingInitialPassword,
            InitialPin: user.PendingInitialPin
        );
    }
}
