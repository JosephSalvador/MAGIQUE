using System;
using System.Collections.Concurrent;
using System.Linq;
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

public class AmbiguousPinException : Exception
{
    public AmbiguousPinException(string message) : base(message) { }
}

public record TerminalQuickPinLoginCommand(
    string Pin,
    string? TerminalCode = null,
    string? ClientIp = null,
    string? SelectedRole = null,
    Guid? TerminalBusinessUnitId = null,
    string? TerminalDeviceToken = null
) : IRequest<LoginResponse>;

public class TerminalQuickPinLoginCommandHandler : IRequestHandler<TerminalQuickPinLoginCommand, LoginResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPinHasher _pinHasher;
    private readonly IJwtTokenGenerator _jwtTokenGenerator;
    private readonly ISecurityAuditService _auditService;

    public TerminalQuickPinLoginCommandHandler(
        IMagiqueDbContext dbContext,
        IPinHasher pinHasher,
        IJwtTokenGenerator jwtTokenGenerator,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _pinHasher = pinHasher;
        _jwtTokenGenerator = jwtTokenGenerator;
        _auditService = auditService;
    }

    public async Task<LoginResponse> Handle(TerminalQuickPinLoginCommand request, CancellationToken cancellationToken)
    {
        var pin = request.Pin?.Trim() ?? string.Empty;
        if (pin.Length != 4 || !pin.All(char.IsDigit))
        {
            throw new ArgumentException("4-digit Security PIN is required.");
        }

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

        if (!resolvedVenueId.HasValue || resolvedVenueId.Value == Guid.Empty)
        {
            throw new ArgumentException("Terminal venue is required for quick PIN login.");
        }

        var venue = await _dbContext.BusinessUnits
            .AsNoTracking()
            .FirstOrDefaultAsync(b => b.Id == resolvedVenueId.Value && b.IsActive && !b.IsDeleted, cancellationToken);

        if (venue == null || !venue.HasModule(AppModule.BarInventory))
        {
            throw new UnauthorizedAccessException("This venue does not have the Bar & POS module enabled.");
        }

        var candidates = await _dbContext.Users
            .Where(u =>
                u.UserType != UserType.ClientPortal &&
                u.AccountStatus == AccountStatus.Active &&
                !u.IsLocked &&
                !string.IsNullOrEmpty(u.PinHash) &&
                !string.IsNullOrEmpty(u.PinSalt) &&
                (u.Scope == UserScope.Global ||
                 (u.Scope == UserScope.Category && u.AssignedCategory != null) ||
                 u.BusinessUnitId == venue.Id ||
                 u.AdditionalBusinessUnitIdsCsv != null))
            .ToListAsync(cancellationToken);

        var venueCandidates = candidates
            .Where(u =>
                u.Scope == UserScope.Global ||
                (u.Scope == UserScope.Category && string.Equals(u.AssignedCategory, venue.Category, StringComparison.OrdinalIgnoreCase)) ||
                u.GetAllBusinessUnitIds().Contains(venue.Id))
            .ToList();

        // Check every candidate via VerifyPin (hits the in-memory HMAC cache in <0.05ms once warmed,
        // and runs bounded parallelism on cold cache) to guarantee exact collision detection.
        var matches = new ConcurrentBag<EmployeeUser>();
        var parallelOptions = new ParallelOptions
        {
            MaxDegreeOfParallelism = Math.Max(1, Math.Min(Environment.ProcessorCount, 4)),
            CancellationToken = cancellationToken
        };

        Parallel.ForEach(venueCandidates, parallelOptions, candidate =>
        {
            if (_pinHasher.VerifyPin(pin, candidate.PinSalt, candidate.PinHash))
            {
                matches.Add(candidate);
            }
        });

        var matchList = matches.ToList();
        if (matchList.Count == 0)
        {
            await _auditService.LogAsync(
                action: "TERMINAL_QUICK_PIN_FAILED",
                category: "TERMINAL_SECURITY",
                resource: "WorkstationTerminal",
                resourceId: request.TerminalCode ?? venue.Code,
                businessUnitId: venue.Id,
                businessUnitName: venue.Name,
                isSuccess: false,
                failureReason: "Quick PIN did not match any active staff member at this venue.",
                cancellationToken: cancellationToken);

            throw new UnauthorizedAccessException("PIN haijatambulika. Gusa jina lako kushoto au jaribu tena.");
        }

        if (matchList.Count > 1)
        {
            throw new AmbiguousPinException("PIN inafanana na ya mfanyakazi mwingine. Gusa jina lako kushoto kwanza.");
        }

        var user = matchList[0];
        if (user.IsBarDutyBlocked)
        {
            var reasonText = string.IsNullOrWhiteSpace(user.BarDutyBlockReason)
                ? string.Empty
                : $" ({user.BarDutyBlockReason})";
            throw new UnauthorizedAccessException(
                $"Umezuiwa kuingia zamu na Meneja{reasonText}. / You have been set OFF DUTY by your Manager{reasonText}.");
        }

        var assignedRoles = user.GetAllAssignedRoles().ToList();
        var liveDbRoles = await _dbContext.UserBusinessUnitRoles.AsNoTracking()
            .Where(r => r.UserId == user.Id && r.IsActive &&
                        (r.BusinessUnitId == null || r.BusinessUnitId == user.BusinessUnitId || r.BusinessUnitId == venue.Id))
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

        var authorizedModules = RolePermissionMatrix.GetAuthorizedModules(activeRole, user.AccountStatus);
        var livePermissions = RolePermissionMatrix.GetPermissions(activeRole);
        var token = _jwtTokenGenerator.GenerateToken(user, authorizedModules, activeRole);

        await _auditService.LogAsync(
            action: "TERMINAL_QUICK_PIN_LOGIN_SUCCESS",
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
                Mode = "QuickPin",
                Timestamp = DateTime.UtcNow
            }),
            cancellationToken: cancellationToken);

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
            MustChangePassword: false,
            Permissions: livePermissions
        );

        return new LoginResponse(token, personaDto);
    }
}
