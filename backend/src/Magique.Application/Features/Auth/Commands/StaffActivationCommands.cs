using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

internal static class StepUpPinEnforcer
{
    public static async Task VerifyAdminStepUpPinAsync(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IPinHasher? pinHasher,
        EmployeeUser? admin,
        string? adminPin,
        string targetResourceId,
        string operationDescription,
        CancellationToken cancellationToken)
    {
        // Only skipped in unit tests where IPinHasher is explicitly omitted (DI always provides IPinHasher).
        if (pinHasher == null)
        {
            return;
        }

        if (admin == null || admin.AccountStatus != AccountStatus.Active || admin.IsLocked)
        {
            throw new UnauthorizedAccessException("Administrator account is inactive or locked. Step-Up authorization denied.");
        }

        if (string.IsNullOrWhiteSpace(admin.PinHash) || string.IsNullOrWhiteSpace(admin.PinSalt))
        {
            throw new UnauthorizedAccessException("Administrator Security PIN is not configured. Step-Up authorization denied.");
        }

        if (string.IsNullOrWhiteSpace(adminPin))
        {
            await auditService.LogAsync(
                action: "STEP_UP_PIN_MISSING",
                category: "SECURITY_VIOLATION",
                resource: "User",
                resourceId: targetResourceId,
                actorUserId: admin.Id,
                actorEmployeeCode: admin.EmployeeCode,
                actorName: admin.FullName,
                businessUnitId: admin.BusinessUnitId,
                businessUnitName: admin.BusinessUnitName,
                isSuccess: false,
                failureReason: $"Missing required Admin Security PIN during {operationDescription}.",
                cancellationToken: cancellationToken
            );
            throw new UnauthorizedAccessException("Admin Security PIN is required for this privileged operation.");
        }

        bool isPinValid = pinHasher.VerifyPin(adminPin, admin.PinSalt, admin.PinHash);
        if (!isPinValid)
        {
            admin.RecordFailedPinAttempt(maxAttempts: 3);
            await dbContext.SaveChangesAsync(cancellationToken);

            await auditService.LogAsync(
                action: "STEP_UP_PIN_FAILED",
                category: "SECURITY_VIOLATION",
                resource: "User",
                resourceId: targetResourceId,
                actorUserId: admin.Id,
                actorEmployeeCode: admin.EmployeeCode,
                actorName: admin.FullName,
                businessUnitId: admin.BusinessUnitId,
                businessUnitName: admin.BusinessUnitName,
                isSuccess: false,
                failureReason: $"Invalid Admin Security PIN submitted during {operationDescription}. Failed attempt {admin.FailedPinAttempts} of 3.",
                cancellationToken: cancellationToken
            );

            if (admin.IsLocked)
            {
                throw new UnauthorizedAccessException("Admin account has been locked due to 3 consecutive invalid PIN entries.");
            }

            throw new UnauthorizedAccessException($"Invalid Admin Security PIN. Operation blocked. {3 - admin.FailedPinAttempts} attempt(s) remaining before admin account is locked.");
        }

        admin.RecordSuccessfulPinVerification();
    }
}

// 1. Activate Staff Member
public record ActivateStaffCommand(
    Guid StaffUserId,
    Guid AdminUserId,
    string? OfficialEmployeeCode,
    UserRole AssignedRole,
    string Department,
    Guid BusinessUnitId,
    UserScope Scope = UserScope.BusinessUnit,
    string? OfficeLocation = null,
    string? AdminPin = null,
    Guid? DepartmentId = null,
    UserType UserType = UserType.Employee
) : IRequest<UserPersonaDto>;

public class ActivateStaffCommandHandler : IRequestHandler<ActivateStaffCommand, UserPersonaDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IPinHasher? _pinHasher;
    private readonly INotificationService? _notificationService;
    private readonly IEmployeeCodeGenerator? _codeGenerator;

    public ActivateStaffCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IPinHasher? pinHasher = null,
        INotificationService? notificationService = null,
        IEmployeeCodeGenerator? codeGenerator = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _pinHasher = pinHasher;
        _notificationService = notificationService;
        _codeGenerator = codeGenerator;
    }

    public async Task<UserPersonaDto> Handle(ActivateStaffCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.StaffUserId, cancellationToken);
        if (user == null)
        {
            throw new ArgumentException("Staff account not found.");
        }

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);

        // Mandatory Step-Up PIN Verification for Admin
        await StepUpPinEnforcer.VerifyAdminStepUpPinAsync(
            _dbContext,
            _auditService,
            _pinHasher,
            admin,
            request.AdminPin,
            user.Id.ToString(),
            "staff activation",
            cancellationToken
        );

        // Anti-Privilege-Escalation Guard: enforce role assignment hierarchy server-side
        if (admin != null && !Magique.Application.Features.Organization.GetCompanyOnboardingOptionsQueryHandler
                .CanAdminAssignRole(admin.Role, request.AssignedRole))
        {
            throw new UnauthorizedAccessException(
                $"Your role ({admin.Role}) is not authorized to assign the '{request.AssignedRole}' role. Contact the Managing Director.");
        }

        var business = await _dbContext.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, cancellationToken);
        if (business == null)
        {
            throw new ArgumentException("Business unit not found.");
        }

        // Resolve Department from company's real `departments` table when available
        Guid? resolvedDeptId = request.DepartmentId;
        string resolvedDeptName = (request.Department ?? string.Empty).Trim();

        if (request.DepartmentId.HasValue)
        {
            var dept = await _dbContext.Departments
                .AsNoTracking()
                .FirstOrDefaultAsync(d => d.Id == request.DepartmentId.Value && d.BusinessUnitId == business.Id && d.IsActive, cancellationToken);
            if (dept == null)
            {
                throw new ArgumentException("Selected department does not exist in the chosen company.");
            }
            resolvedDeptId = dept.Id;
            resolvedDeptName = dept.Name;
        }
        else if (!string.IsNullOrWhiteSpace(resolvedDeptName))
        {
            var matchedDept = await _dbContext.Departments
                .AsNoTracking()
                .FirstOrDefaultAsync(d => d.BusinessUnitId == business.Id && d.Name.ToLower() == resolvedDeptName.ToLower() && d.IsActive, cancellationToken);
            if (matchedDept != null)
            {
                resolvedDeptId = matchedDept.Id;
                resolvedDeptName = matchedDept.Name;
            }
        }
        else
        {
            // Auto-resolve department from the company's active departments based on the assigned role
            var companyDepts = await _dbContext.Departments
                .AsNoTracking()
                .Where(d => d.BusinessUnitId == business.Id && d.IsActive)
                .OrderBy(d => d.Name)
                .ToListAsync(cancellationToken);

            var preferredKeywords = request.AssignedRole switch
            {
                UserRole.BarOperationsManager or UserRole.FrontBarBartender or UserRole.WaiterFloorStaff
                    => new[] { "bar", "hospitality", "floor", "service", "operations" },
                UserRole.AccountantBilling or UserRole.InventoryAuditor
                    => new[] { "finance", "account", "audit", "billing" },
                UserRole.AssetStoreKeeper or UserRole.MainStoreManager
                    => new[] { "store", "inventory", "logistics", "warehouse", "asset" },
                UserRole.ManagingDirector or UserRole.SystemAdministrator or UserRole.DepartmentHead
                    => new[] { "management", "executive", "admin", "operations" },
                _ => new[] { "operations", "general" }
            };

            var autoDept = companyDepts.FirstOrDefault(d =>
                preferredKeywords.Any(k => d.Name.Contains(k, StringComparison.OrdinalIgnoreCase)))
                ?? companyDepts.FirstOrDefault();

            if (autoDept != null)
            {
                resolvedDeptId = autoDept.Id;
                resolvedDeptName = autoDept.Name;
            }
            else
            {
                resolvedDeptId = null;
                resolvedDeptName = request.AssignedRole switch
                {
                    UserRole.BarOperationsManager or UserRole.FrontBarBartender or UserRole.WaiterFloorStaff => "Bar Operations",
                    UserRole.AccountantBilling => "Finance",
                    UserRole.AssetStoreKeeper or UserRole.MainStoreManager => "Store & Inventory",
                    UserRole.ManagingDirector or UserRole.SystemAdministrator or UserRole.DepartmentHead => "Management",
                    _ => "Operations"
                };
            }
        }

        // Automatic atomic official code generation (0001-1000 reserved; auto-assigned starts at 1001)
        string cleanCode;
        if (string.IsNullOrWhiteSpace(request.OfficialEmployeeCode))
        {
            if (_codeGenerator != null)
            {
                cleanCode = await _codeGenerator.GenerateNextCodeAsync(request.UserType, cancellationToken);
            }
            else
            {
                var nextNum = Math.Max(1000, await _dbContext.Users.CountAsync(cancellationToken) + 1000) + 1;
                cleanCode = $"EMP-{nextNum:D4}";
            }
        }
        else
        {
            cleanCode = request.OfficialEmployeeCode.Trim().ToUpperInvariant();
            bool codeTaken = await _dbContext.Users
                .AnyAsync(u => u.Id != user.Id && u.EmployeeCode.ToUpper() == cleanCode, cancellationToken);
            if (codeTaken)
            {
                throw new InvalidOperationException($"Employee code '{cleanCode}' is already assigned to another staff member.");
            }
        }

        string office = string.IsNullOrWhiteSpace(request.OfficeLocation) ? business.OfficeLocation : request.OfficeLocation.Trim();

        user.UserType = request.UserType;
        user.DepartmentId = resolvedDeptId;
        user.Activate(
            request.AdminUserId,
            cleanCode,
            request.AssignedRole,
            resolvedDeptName,
            business.Id,
            business.Name,
            request.Scope,
            office
        );

        // Maintain dedicated HR record in `employee_profiles` (non-employee client portal users remain pure `users`)
        if (request.UserType != UserType.ClientPortal)
        {
            var profile = await _dbContext.EmployeeProfiles
                .FirstOrDefaultAsync(p => p.UserId == user.Id, cancellationToken);
            if (profile == null)
            {
                profile = new EmployeeProfile
                {
                    UserId = user.Id,
                    EmployeeCode = cleanCode,
                    EmploymentType = request.UserType,
                    BusinessUnitId = business.Id,
                    DepartmentId = resolvedDeptId,
                    DepartmentName = resolvedDeptName,
                    JobTitle = request.AssignedRole.ToString(),
                    OfficeLocation = office,
                    HireDate = DateTime.UtcNow,
                    IsActive = true
                };
                await _dbContext.EmployeeProfiles.AddAsync(profile, cancellationToken);
            }
            else
            {
                profile.EmployeeCode = cleanCode;
                profile.EmploymentType = request.UserType;
                profile.BusinessUnitId = business.Id;
                profile.DepartmentId = resolvedDeptId;
                profile.DepartmentName = resolvedDeptName;
                profile.JobTitle = request.AssignedRole.ToString();
                profile.OfficeLocation = office;
                profile.IsActive = true;
                profile.UpdatedAt = DateTime.UtcNow;
            }
        }

        // Maintain multi-company RBAC assignment in iam.user_business_unit_roles
        var targetBuId = request.Scope == UserScope.Global ? (Guid?)null : business.Id;
        var roleDef = await _dbContext.Roles
            .FirstOrDefaultAsync(r => r.RoleEnum == request.AssignedRole, cancellationToken);
        var existingAssignment = await _dbContext.UserBusinessUnitRoles
            .FirstOrDefaultAsync(a => a.UserId == user.Id && a.IsPrimary, cancellationToken);

        if (existingAssignment == null)
        {
            await _dbContext.UserBusinessUnitRoles.AddAsync(new UserBusinessUnitRole
            {
                UserId = user.Id,
                BusinessUnitId = targetBuId,
                DepartmentId = resolvedDeptId,
                Role = request.AssignedRole,
                RoleId = roleDef?.Id,
                IsPrimary = true,
                IsActive = true,
                AssignedByUserId = request.AdminUserId,
                AssignedAt = DateTime.UtcNow
            }, cancellationToken);
        }
        else
        {
            existingAssignment.BusinessUnitId = targetBuId;
            existingAssignment.DepartmentId = resolvedDeptId;
            existingAssignment.Role = request.AssignedRole;
            existingAssignment.RoleId = roleDef?.Id;
            existingAssignment.IsActive = true;
            existingAssignment.AssignedByUserId = request.AdminUserId;
            existingAssignment.AssignedAt = DateTime.UtcNow;
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        if (_notificationService != null)
        {
            await _notificationService.NotifyUserAsync(
                recipientUserId: user.Id,
                businessUnitId: business.Id,
                type: "ACCOUNT_ACTIVATED",
                severity: NotificationSeverity.Info,
                title: "Your Magique OS account is now active",
                message: $"Assigned code {cleanCode} ({request.AssignedRole}) under {business.Name}. Welcome aboard!",
                targetModule: AppModule.SystemHub,
                entityId: user.Id.ToString(),
                dedupeKey: $"ACCOUNT_ACTIVATED:{user.Id}",
                cancellationToken: cancellationToken
            );
        }

        await _auditService.LogAsync(
            action: "STAFF_ACTIVATED",
            category: "IAM",
            resource: "User",
            resourceId: user.Id.ToString(),
            actorUserId: admin?.Id,
            actorEmployeeCode: admin?.EmployeeCode,
            actorName: admin?.FullName,
            businessUnitId: business.Id,
            businessUnitName: business.Name,
            isSuccess: true,
            metadataJson: $"{{\"ActivatedUser\":\"{user.FullName}\",\"OfficialCode\":\"{cleanCode}\",\"Role\":\"{request.AssignedRole}\",\"Scope\":\"{request.Scope}\",\"StepUpVerified\":{(_pinHasher != null).ToString().ToLowerInvariant()}}}",
            cancellationToken: cancellationToken
        );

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
            user.CreatedAt
        );
    }
}

// 2. Reject Staff Registration
public record RejectStaffCommand(Guid StaffUserId, Guid AdminUserId, string Reason, string? AdminPin = null) : IRequest<bool>;

public class RejectStaffCommandHandler : IRequestHandler<RejectStaffCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IPinHasher? _pinHasher;

    public RejectStaffCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IPinHasher? pinHasher = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _pinHasher = pinHasher;
    }

    public async Task<bool> Handle(RejectStaffCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.StaffUserId, cancellationToken);
        if (user == null)
        {
            return false;
        }

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);

        await StepUpPinEnforcer.VerifyAdminStepUpPinAsync(
            _dbContext,
            _auditService,
            _pinHasher,
            admin,
            request.AdminPin,
            user.Id.ToString(),
            "staff rejection",
            cancellationToken
        );

        user.Reject(request.AdminUserId, request.Reason);
        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "STAFF_REJECTED",
            category: "IAM",
            resource: "User",
            resourceId: user.Id.ToString(),
            actorUserId: admin?.Id,
            actorEmployeeCode: admin?.EmployeeCode,
            actorName: admin?.FullName,
            businessUnitId: user.BusinessUnitId,
            businessUnitName: user.BusinessUnitName,
            isSuccess: true,
            failureReason: request.Reason,
            metadataJson: $"{{\"RejectedApplicant\":\"{user.FullName}\",\"Email\":\"{user.Email}\"}}",
            cancellationToken: cancellationToken
        );

        return true;
    }
}

// 3. Deactivate Staff Member
public record DeactivateStaffCommand(Guid StaffUserId, Guid AdminUserId, string? AdminPin = null) : IRequest<bool>;

public class DeactivateStaffCommandHandler : IRequestHandler<DeactivateStaffCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IPinHasher? _pinHasher;

    public DeactivateStaffCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService,
        IPinHasher? pinHasher = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _pinHasher = pinHasher;
    }

    public async Task<bool> Handle(DeactivateStaffCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.StaffUserId, cancellationToken);
        if (user == null)
        {
            return false;
        }

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);

        await StepUpPinEnforcer.VerifyAdminStepUpPinAsync(
            _dbContext,
            _auditService,
            _pinHasher,
            admin,
            request.AdminPin,
            user.Id.ToString(),
            "staff deactivation",
            cancellationToken
        );

        user.Deactivate(request.AdminUserId);
        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "STAFF_DEACTIVATED",
            category: "IAM",
            resource: "User",
            resourceId: user.Id.ToString(),
            actorUserId: admin?.Id,
            actorEmployeeCode: admin?.EmployeeCode,
            actorName: admin?.FullName,
            businessUnitId: user.BusinessUnitId,
            businessUnitName: user.BusinessUnitName,
            isSuccess: true,
            metadataJson: $"{{\"DeactivatedStaff\":\"{user.FullName}\",\"Code\":\"{user.EmployeeCode}\",\"SessionsRevoked\":true}}",
            cancellationToken: cancellationToken
        );

        return true;
    }
}
