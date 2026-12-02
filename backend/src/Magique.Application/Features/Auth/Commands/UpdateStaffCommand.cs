using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Auth.Commands;

public record UpdateStaffCommand(
    Guid UserId,
    Guid AdminUserId,
    string? FullName = null,
    string? PhoneNumber = null,
    string? Department = null,
    UserRole? Role = null,
    UserScope? Scope = null,
    Guid? BusinessUnitId = null,
    string? OfficeLocation = null
) : IRequest<UserPersonaDto>;

public class UpdateStaffCommandHandler : IRequestHandler<UpdateStaffCommand, UserPersonaDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public UpdateStaffCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<UserPersonaDto> Handle(UpdateStaffCommand request, CancellationToken cancellationToken)
    {
        var user = await _dbContext.Users
            .FirstOrDefaultAsync(u => u.Id == request.UserId, cancellationToken);

        if (user == null) throw new KeyNotFoundException($"User with ID '{request.UserId}' not found.");

        if (!string.IsNullOrWhiteSpace(request.FullName)) user.FullName = request.FullName.Trim();
        if (request.PhoneNumber != null) user.PhoneNumber = request.PhoneNumber.Trim();
        if (!string.IsNullOrWhiteSpace(request.Department)) user.Department = request.Department.Trim();
        if (request.Role.HasValue) user.Role = request.Role.Value;
        if (request.Scope.HasValue) user.Scope = request.Scope.Value;
        if (!string.IsNullOrWhiteSpace(request.OfficeLocation)) user.OfficeLocation = request.OfficeLocation.Trim();

        if (request.BusinessUnitId.HasValue && request.BusinessUnitId.Value != Guid.Empty)
        {
            var bu = await _dbContext.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId.Value, cancellationToken);
            if (bu != null)
            {
                user.BusinessUnitId = bu.Id;
                user.BusinessUnitName = bu.Name;
            }
        }

        user.UpdatedAt = DateTime.UtcNow;
        await _dbContext.SaveChangesAsync(cancellationToken);

        var admin = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.AdminUserId, cancellationToken);
        await _auditService.LogAsync(
            action: "STAFF_PROFILE_UPDATED",
            category: "USER_ADMINISTRATION",
            resource: "EmployeeUser",
            resourceId: user.Id.ToString(),
            actorUserId: admin?.Id,
            actorEmployeeCode: admin?.EmployeeCode,
            actorName: admin?.FullName,
            isSuccess: true,
            metadataJson: $"{{\"Target\":\"{user.FullName}\",\"Role\":\"{user.Role}\",\"Department\":\"{user.Department}\"}}",
            cancellationToken: cancellationToken);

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
