using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

// 1. Activate Staff Member
public record ActivateStaffCommand(
    Guid StaffUserId,
    Guid AdminUserId,
    string OfficialEmployeeCode,
    UserRole AssignedRole,
    string Department,
    Guid BusinessUnitId,
    UserScope Scope = UserScope.BusinessUnit,
    string? OfficeLocation = null
) : IRequest<UserPersonaDto>;

public class ActivateStaffCommandHandler : IRequestHandler<ActivateStaffCommand, UserPersonaDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public ActivateStaffCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<UserPersonaDto> Handle(ActivateStaffCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.StaffUserId, cancellationToken);
        if (user == null)
        {
            throw new ArgumentException("Staff account not found.");
        }

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);

        var business = await _dbContext.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, cancellationToken);
        if (business == null)
        {
            throw new ArgumentException("Business unit not found.");
        }

        // Verify code uniqueness if changed
        var cleanCode = request.OfficialEmployeeCode.Trim().ToUpperInvariant();
        bool codeTaken = await _dbContext.Users
            .AnyAsync(u => u.Id != user.Id && u.EmployeeCode.ToUpper() == cleanCode, cancellationToken);
        if (codeTaken)
        {
            throw new InvalidOperationException($"Employee code '{cleanCode}' is already assigned to another staff member.");
        }

        string office = string.IsNullOrWhiteSpace(request.OfficeLocation) ? business.OfficeLocation : request.OfficeLocation.Trim();

        user.Activate(
            request.AdminUserId,
            cleanCode,
            request.AssignedRole,
            request.Department.Trim(),
            business.Id,
            business.Name,
            request.Scope,
            office
        );

        await _dbContext.SaveChangesAsync(cancellationToken);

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
            metadataJson: $"{{\"ActivatedUser\":\"{user.FullName}\",\"OfficialCode\":\"{cleanCode}\",\"Role\":\"{request.AssignedRole}\",\"Scope\":\"{request.Scope}\"}}",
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
public record RejectStaffCommand(Guid StaffUserId, Guid AdminUserId, string Reason) : IRequest<bool>;

public class RejectStaffCommandHandler : IRequestHandler<RejectStaffCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public RejectStaffCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<bool> Handle(RejectStaffCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.StaffUserId, cancellationToken);
        if (user == null)
        {
            return false;
        }

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);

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
public record DeactivateStaffCommand(Guid StaffUserId, Guid AdminUserId) : IRequest<bool>;

public class DeactivateStaffCommandHandler : IRequestHandler<DeactivateStaffCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public DeactivateStaffCommandHandler(
        IMagiqueDbContext dbContext,
        ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<bool> Handle(DeactivateStaffCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.StaffUserId, cancellationToken);
        if (user == null)
        {
            return false;
        }

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);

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
            metadataJson: $"{{\"DeactivatedUser\":\"{user.FullName}\",\"Code\":\"{user.EmployeeCode}\",\"SessionsRevoked\":true}}",
            cancellationToken: cancellationToken
        );

        return true;
    }
}
