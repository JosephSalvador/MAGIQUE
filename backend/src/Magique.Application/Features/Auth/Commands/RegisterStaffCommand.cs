using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Common;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record RegisterStaffCommand(
    string FullName,
    string Email,
    string? PhoneNumber,
    string? DesiredDepartment,
    Guid? DesiredBusinessUnitId,
    string Password,
    string? Pin = null
) : IRequest<UserPersonaDto>;

public class RegisterStaffCommandHandler : IRequestHandler<RegisterStaffCommand, UserPersonaDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPasswordHasher _passwordHasher;
    private readonly IPinHasher _pinHasher;
    private readonly ISecurityAuditService _auditService;
    private readonly INotificationService? _notificationService;

    public RegisterStaffCommandHandler(
        IMagiqueDbContext dbContext,
        IPasswordHasher passwordHasher,
        IPinHasher pinHasher,
        ISecurityAuditService auditService,
        INotificationService? notificationService = null)
    {
        _dbContext = dbContext;
        _passwordHasher = passwordHasher;
        _pinHasher = pinHasher;
        _auditService = auditService;
        _notificationService = notificationService;
    }

    public async Task<UserPersonaDto> Handle(RegisterStaffCommand request, CancellationToken cancellationToken)
    {
        var normalizedEmail = request.Email.Trim().ToLowerInvariant();
        bool exists = await _dbContext.Users.AnyAsync(u => u.Email.ToLower() == normalizedEmail, cancellationToken);
        if (exists)
        {
            throw new InvalidOperationException($"An account with email '{request.Email}' already exists.");
        }

        var (isPasswordValid, passwordError) = PasswordValidator.ValidatePassword(request.Password);
        if (!isPasswordValid)
        {
            throw new ArgumentException(passwordError);
        }

        // PIN is optional during self-registration; staff sets their personal 4-digit PIN after login.
        string pinHash = string.Empty;
        string pinSalt = string.Empty;
        if (!string.IsNullOrWhiteSpace(request.Pin))
        {
            if (request.Pin.Length != 4)
                throw new ArgumentException("New PIN must contain 4 digits.");
            var (isPinValid, pinError) = PasswordValidator.ValidatePin(request.Pin);
            if (!isPinValid)
            {
                throw new ArgumentException(pinError);
            }
            (pinHash, pinSalt) = _pinHasher.HashPin(request.Pin);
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

        int count = await _dbContext.Users.CountAsync(cancellationToken);
        string provisionalCode = $"REG-2026-{(count + 1):D3}";

        var parts = request.FullName.Trim().Split(' ', StringSplitOptions.RemoveEmptyEntries);
        string initials = parts.Length > 1
            ? $"{parts[0][0]}{parts[1][0]}".ToUpper()
            : parts[0].Substring(0, Math.Min(2, parts[0].Length)).ToUpper();

        var department = string.IsNullOrWhiteSpace(request.DesiredDepartment)
            ? "Unassigned"
            : request.DesiredDepartment.Trim();

        var newUser = new EmployeeUser
        {
            EmployeeCode = provisionalCode,
            FullName = request.FullName.Trim(),
            Initials = initials,
            Email = normalizedEmail,
            PhoneNumber = request.PhoneNumber?.Trim(),
            Department = department,
            BusinessUnitId = request.DesiredBusinessUnitId,
            BusinessUnitName = businessName,
            OfficeLocation = officeLocation,
            Scope = UserScope.BusinessUnit,
            Role = UserRole.EmployeeRequester, // Holding role until Admin assigns role & company
            AccountStatus = AccountStatus.PendingActivation,
            PasswordHash = passwordHash,
            PasswordSalt = passwordSalt,
            PinHash = pinHash,
            PinSalt = pinSalt,
            PinResetDue = true, // Staff will set/confirm PIN on first active login
            IsLocked = false
        };

        await _dbContext.Users.AddAsync(newUser, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "STAFF_SELF_REGISTERED",
            category: "AUTH",
            resource: "User",
            resourceId: newUser.Id.ToString(),
            actorUserId: newUser.Id,
            actorEmployeeCode: newUser.EmployeeCode,
            actorName: newUser.FullName,
            businessUnitId: newUser.BusinessUnitId,
            businessUnitName: newUser.BusinessUnitName,
            isSuccess: true,
            metadataJson: $"{{\"ProvisionalCode\":\"{newUser.EmployeeCode}\",\"Status\":\"{newUser.AccountStatus}\"}}",
            cancellationToken: cancellationToken
        );

        if (_notificationService != null)
        {
            await _notificationService.NotifyRolesAsync(
                roles: new[] { UserRole.ManagingDirector, UserRole.SystemAdministrator },
                businessUnitId: null,
                type: "STAFF_REGISTERED",
                severity: NotificationSeverity.Warning,
                title: $"New staff registration: {newUser.FullName}",
                message: $"{newUser.EmployeeCode} ({newUser.Email}) is waiting in the Holding Queue for activation.",
                targetModule: AppModule.UsersAccess,
                targetTab: "holding_queue",
                entityId: newUser.Id.ToString(),
                dedupeKey: $"STAFF_REGISTERED:{newUser.Id}",
                cancellationToken: cancellationToken
            );
        }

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
            newUser.CreatedAt,
            HasPin: !string.IsNullOrWhiteSpace(newUser.PinHash)
        );
    }
}
