using System;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record TerminalPinLoginCommand(
    string EmployeeCodeOrEmail,
    string Pin,
    string? TerminalCode = null,
    string? ClientIp = null,
    string? SelectedRole = null,
    Guid? TerminalBusinessUnitId = null,
    string? TerminalDeviceToken = null
) : IRequest<LoginResponse>;

public class TerminalPinLoginCommandHandler : IRequestHandler<TerminalPinLoginCommand, LoginResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly IJwtTokenGenerator _jwtTokenGenerator;
    private readonly ISecurityAuditService _auditService;
    private readonly INotificationService? _notificationService;

    public TerminalPinLoginCommandHandler(
        IMagiqueDbContext dbContext,
        IPinHasher pinHasher,
        IJwtTokenGenerator jwtTokenGenerator,
        ISecurityAuditService auditService,
        INotificationService? notificationService = null)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _jwtTokenGenerator = jwtTokenGenerator;
        _auditService = auditService;
        _notificationService = notificationService;
    }

    public async Task<LoginResponse> Handle(TerminalPinLoginCommand request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.EmployeeCodeOrEmail))
        {
            throw new ArgumentException("Employee Code or Email is required.");
        }

        if (string.IsNullOrWhiteSpace(request.Pin) || request.Pin.Trim().Length != 4)
        {
            throw new ArgumentException("4-digit Security PIN is required.");
        }

        var lookup = request.EmployeeCodeOrEmail.Trim().ToUpperInvariant();
        var lookupEmail = request.EmployeeCodeOrEmail.Trim().ToLowerInvariant();
        var paddedDigits = lookup.All(char.IsDigit) && lookup.Length > 0 && lookup.Length < 3
            ? $"EMP-{lookup.PadLeft(3, '0')}"
            : $"EMP-{lookup}";

        // 1. Flexible Staff Identification (Full Code: 'EMP-010', numeric '010' / '10', or Email)
        var user = await _dbContext.Users.FirstOrDefaultAsync(u =>
            u.EmployeeCode.ToUpper() == lookup ||
            u.EmployeeCode.ToUpper() == $"EMP-{lookup}" ||
            u.EmployeeCode.ToUpper() == paddedDigits ||
            u.Email.ToLower() == lookupEmail,
            cancellationToken);

        if (user == null)
        {
            await _auditService.LogAsync(
                action: "TERMINAL_LOGIN_UNKNOWN_STAFF",
                category: "TERMINAL_SECURITY",
                resource: "WorkstationTerminal",
                resourceId: request.TerminalCode,
                isSuccess: false,
                failureReason: $"Attempted terminal PIN login for unknown staff identifier: '{lookup}'",
                cancellationToken: cancellationToken
            );

            throw new UnauthorizedAccessException("Staff identifier not found. Please verify your Employee Code.");
        }

        if (user.UserType == UserType.ClientPortal)
        {
            throw new UnauthorizedAccessException("Client Portal accounts cannot sign in at internal workstation terminals.");
        }

        if (user.AccountStatus != AccountStatus.Active)
        {
            throw new UnauthorizedAccessException($"Account is not active (Status: {user.AccountStatus}). Terminal access denied.");
        }

        // 1B. Strict POS Venue / Terminal Binding Verification
        Guid? resolvedVenueId = request.TerminalBusinessUnitId;
        if (!string.IsNullOrWhiteSpace(request.TerminalDeviceToken))
        {
            var deviceToken = request.TerminalDeviceToken.Trim();
            var terminal = await _dbContext.PosTerminals
                .FirstOrDefaultAsync(t => t.DeviceToken == deviceToken, cancellationToken);
            if (terminal == null || !terminal.IsActive || !terminal.IsPaired)
            {
                throw new UnauthorizedAccessException("This POS terminal has been revoked or is not paired. Contact your Bar Manager to re-pair.");
            }
            resolvedVenueId = terminal.BusinessUnitId;
            terminal.LastSeenAt = DateTime.UtcNow;
        }

        if (resolvedVenueId.HasValue && resolvedVenueId.Value != Guid.Empty)
        {
            var venue = await _dbContext.BusinessUnits
                .AsNoTracking()
                .FirstOrDefaultAsync(b => b.Id == resolvedVenueId.Value && b.IsActive && !b.IsDeleted, cancellationToken);

            if (venue == null || !venue.HasModule(AppModule.BarInventory))
            {
                throw new UnauthorizedAccessException("This venue does not have the Bar & POS module enabled.");
            }

            bool venueAuthorized =
                user.Scope == UserScope.Global ||
                (user.Scope == UserScope.Category && string.Equals(user.AssignedCategory, venue.Category, StringComparison.OrdinalIgnoreCase)) ||
                user.GetAllBusinessUnitIds().Contains(venue.Id);

            if (!venueAuthorized)
            {
                await _auditService.LogAsync(
                    action: "TERMINAL_CROSS_VENUE_DENIED",
                    category: "TERMINAL_SECURITY",
                    resource: "WorkstationTerminal",
                    resourceId: request.TerminalCode ?? venue.Code,
                    actorUserId: user.Id,
                    actorEmployeeCode: user.EmployeeCode,
                    actorName: user.FullName,
                    businessUnitId: venue.Id,
                    businessUnitName: venue.Name,
                    isSuccess: false,
                    failureReason: $"User '{user.FullName}' (assigned to '{user.BusinessUnitName ?? "other"}') attempted POS login at '{venue.Name}'.",
                    cancellationToken: cancellationToken
                );

                throw new UnauthorizedAccessException($"Access denied: you are not assigned to '{venue.Name}'. Only staff and managers of this exact bar/venue can sign in on this terminal.");
            }
        }

        // 2. Lockout Check
        if (user.IsLocked)
        {
            await _auditService.LogAsync(
                action: "TERMINAL_LOCKED_ACCOUNT_ATTEMPT",
                category: "SECURITY_VIOLATION",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                isSuccess: false,
                failureReason: "Attempted PIN unlock on locked account at workstation terminal.",
                cancellationToken: cancellationToken
            );

            throw new UnauthorizedAccessException("Account is security-locked due to repeated invalid PIN attempts. Contact your Manager to unlock.");
        }

        if (string.IsNullOrWhiteSpace(user.PinHash) || string.IsNullOrWhiteSpace(user.PinSalt))
        {
            throw new UnauthorizedAccessException("Security PIN is not configured for your account. Please sign in via Google first to set up your PIN.");
        }

        // 3. Cryptographic Argon2 PIN Verification & 3-Strikes Enforcement
        bool isValid = _pinHasher.VerifyPin(request.Pin.Trim(), user.PinSalt, user.PinHash);
        const int maxAttempts = 3;

        if (!isValid)
        {
            user.RecordFailedPinAttempt(maxAttempts);
            await _dbContext.SaveChangesAsync(cancellationToken);

            int remaining = Math.Max(0, maxAttempts - user.FailedPinAttempts);

            if (user.IsLocked)
            {
                await _auditService.LogAsync(
                    action: "TERMINAL_ACCOUNT_LOCKED_BRUTE_FORCE",
                    category: "SECURITY_VIOLATION",
                    resource: "User",
                    resourceId: user.Id.ToString(),
                    actorUserId: user.Id,
                    actorEmployeeCode: user.EmployeeCode,
                    actorName: user.FullName,
                    businessUnitId: user.BusinessUnitId,
                    businessUnitName: user.BusinessUnitName,
                    isSuccess: false,
                    failureReason: $"Account locked at workstation '{request.TerminalCode ?? "POS"}' after 3 failed PIN attempts.",
                    cancellationToken: cancellationToken
                );

                if (_notificationService != null)
                {
                    await _notificationService.NotifyRolesAsync(
                        roles: new[] { UserRole.ManagingDirector, UserRole.SystemAdministrator },
                        businessUnitId: user.BusinessUnitId,
                        type: "SECURITY_LOCKOUT",
                        severity: NotificationSeverity.Critical,
                        title: "Security Lockout: Repeated PIN Failures",
                        message: $"Staff {user.FullName} ({user.EmployeeCode}) was locked out after 3 failed PIN attempts at terminal '{request.TerminalCode ?? "POS"}'.",
                        targetModule: AppModule.UsersAccess,
                        cancellationToken: cancellationToken
                    );
                }

                throw new UnauthorizedAccessException("Account locked due to 3 consecutive failed PIN attempts. Please see your Manager to unlock.");
            }

            await _auditService.LogAsync(
                action: "TERMINAL_PIN_FAILED",
                category: "TERMINAL_SECURITY",
                resource: "User",
                resourceId: user.Id.ToString(),
                actorUserId: user.Id,
                actorEmployeeCode: user.EmployeeCode,
                actorName: user.FullName,
                businessUnitId: user.BusinessUnitId,
                businessUnitName: user.BusinessUnitName,
                isSuccess: false,
                failureReason: $"Invalid PIN attempt {user.FailedPinAttempts} of {maxAttempts} at workstation '{request.TerminalCode ?? "POS"}'.",
                cancellationToken: cancellationToken
            );

            throw new UnauthorizedAccessException($"Invalid Security PIN. {remaining} attempt(s) remaining before account lockout.");
        }

        // 3b. Opt-out Duty Enforcement: Everyone is ON DUTY by default unless blocked off-duty by Manager
        if (user.IsBarDutyBlocked)
        {
            var reasonText = string.IsNullOrWhiteSpace(user.BarDutyBlockReason)
                ? string.Empty
                : $" ({user.BarDutyBlockReason})";
            throw new UnauthorizedAccessException(
                $"Umezuiwa kuingia zamu na Meneja{reasonText}. / You have been set OFF DUTY by your Manager{reasonText}.");
        }

        // 4. Resolve latest active roles & permissions directly from DB (including multi-company RBAC assignments)
        var assignedRoles = user.GetAllAssignedRoles().ToList();
        var liveDbRoles = await _dbContext.UserBusinessUnitRoles.AsNoTracking()
            .Where(r => r.UserId == user.Id && r.IsActive &&
                        (r.BusinessUnitId == null || r.BusinessUnitId == user.BusinessUnitId ||
                         (request.TerminalBusinessUnitId.HasValue && r.BusinessUnitId == request.TerminalBusinessUnitId.Value)))
            .Select(r => r.Role)
            .ToListAsync(cancellationToken);
        foreach (var dbRole in liveDbRoles)
        {
            if (!assignedRoles.Contains(dbRole))
                assignedRoles.Add(dbRole);
        }

        var activeRole = user.Role;
        if (!string.IsNullOrWhiteSpace(request.SelectedRole))
        {
            var normalizedSelected = request.SelectedRole
                .Replace(" ", string.Empty)
                .Replace("_", string.Empty)
                .Replace("-", string.Empty)
                .Trim();
            if (!Enum.TryParse<UserRole>(normalizedSelected, true, out var requestedRole) ||
                !assignedRoles.Contains(requestedRole))
            {
                throw new UnauthorizedAccessException($"Role '{request.SelectedRole}' is not assigned to this staff account.");
            }
            activeRole = requestedRole;
        }

        // 5. Successful Verification (skip redundant user write within 60s when clean)
        var nowUtc = DateTime.UtcNow;
        var ipChanged = !string.IsNullOrEmpty(request.ClientIp) && user.LastKnownIp != request.ClientIp;
        var needsUserSave = user.FailedPinAttempts > 0
            || !user.LastLoginAt.HasValue
            || (nowUtc - user.LastLoginAt.Value) >= TimeSpan.FromSeconds(60)
            || ipChanged;
        if (needsUserSave)
        {
            user.RecordSuccessfulPinVerification();
            user.LastLoginAt = nowUtc;
            if (!string.IsNullOrEmpty(request.ClientIp))
            {
                user.LastKnownIp = request.ClientIp;
            }
            await _dbContext.SaveChangesAsync(cancellationToken);
        }

        // 6. Generate Session Token & fresh permission set scoped strictly to latest activeRole
        var authorizedModules = RolePermissionMatrix.GetAuthorizedModules(activeRole, user.AccountStatus);
        var livePermissions = RolePermissionMatrix.GetPermissions(activeRole);
        var token = _jwtTokenGenerator.GenerateToken(user, authorizedModules, activeRole);

        await _auditService.LogAsync(
            action: "TERMINAL_LOGIN_SUCCESS",
            category: "AUTH",
            resource: "WorkstationTerminal",
            resourceId: request.TerminalCode ?? "POS-SHARED",
            actorUserId: user.Id,
            actorEmployeeCode: user.EmployeeCode,
            actorName: user.FullName,
            businessUnitId: user.BusinessUnitId,
            businessUnitName: user.BusinessUnitName,
            isSuccess: true,
            metadataJson: JsonSerializer.Serialize(new
            {
                Terminal = request.TerminalCode ?? "POS-SHARED",
                ActiveRole = activeRole.ToString(),
                Ip = request.ClientIp ?? "127.0.0.1",
                Timestamp = DateTime.UtcNow
            }),
            cancellationToken: cancellationToken
        );

        var secondaryRoleNames = assignedRoles.Where(r => r != activeRole).Select(r => r.ToString()).ToList();

        var personaDto = new UserPersonaDto(
            user.Id,
            user.EmployeeCode,
            user.FullName,
            user.Initials,
            user.Email,
            user.PhoneNumber,
            user.Department,
            activeRole,
            activeRole.ToString(),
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
            HasPin: true,
            SecondaryRoles: secondaryRoleNames,
            AdditionalBusinessUnitIds: user.GetAllBusinessUnitIds().Skip(1).ToList(),
            // POS terminal logins authenticate via 4-digit PIN only: never force a temporary password
            // dialog on POS; first-time / admin-reset PIN rotation is enforced via PinResetDue.
            MustChangePassword: false,
            Permissions: livePermissions
        );

        return new LoginResponse(token, personaDto);
    }
}
