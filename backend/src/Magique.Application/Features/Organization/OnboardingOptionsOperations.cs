using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Organization;

public record DepartmentDto(
    Guid Id,
    Guid BusinessUnitId,
    string Code,
    string Name,
    string? Description,
    bool IsActive
);

public record AssignableRoleDto(
    string RoleKey,
    string DisplayName,
    string Category,
    string DefaultScope
);

public record UserTypeOptionDto(
    string TypeKey,
    string DisplayName,
    string Prefix,
    string NextCodePreview,
    bool CreatesEmployeeProfile
);

public record CompanyOnboardingOptionsDto(
    Guid BusinessUnitId,
    string BusinessUnitCode,
    string BusinessUnitName,
    string BusinessType,
    string OfficeLocation,
    List<DepartmentDto> Departments,
    List<AssignableRoleDto> AssignableRoles,
    List<UserTypeOptionDto> UserTypes
);

public record CreateDepartmentRequest(
    string Code,
    string Name,
    string? Description = null
);

public record GetDepartmentsByCompanyQuery(Guid BusinessUnitId) : IRequest<List<DepartmentDto>>;

public class GetDepartmentsByCompanyQueryHandler : IRequestHandler<GetDepartmentsByCompanyQuery, List<DepartmentDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetDepartmentsByCompanyQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<DepartmentDto>> Handle(GetDepartmentsByCompanyQuery request, CancellationToken cancellationToken)
    {
        return await _dbContext.Departments
            .AsNoTracking()
            .Where(d => d.BusinessUnitId == request.BusinessUnitId && d.IsActive)
            .OrderBy(d => d.Name)
            .Select(d => new DepartmentDto(d.Id, d.BusinessUnitId, d.Code, d.Name, d.Description, d.IsActive))
            .ToListAsync(cancellationToken);
    }
}

public record CreateDepartmentCommand(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string? Description
) : IRequest<DepartmentDto>;

public class CreateDepartmentCommandHandler : IRequestHandler<CreateDepartmentCommand, DepartmentDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public CreateDepartmentCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<DepartmentDto> Handle(CreateDepartmentCommand request, CancellationToken cancellationToken)
    {
        var buExists = await _dbContext.BusinessUnits
            .AsNoTracking()
            .AnyAsync(b => b.Id == request.BusinessUnitId, cancellationToken);
        if (!buExists)
        {
            throw new ArgumentException("Business unit not found.");
        }

        var cleanCode = request.Code.Trim().ToUpperInvariant();
        var cleanName = request.Name.Trim();

        var duplicate = await _dbContext.Departments
            .AsNoTracking()
            .AnyAsync(d => d.BusinessUnitId == request.BusinessUnitId &&
                           (d.Code.ToUpper() == cleanCode || d.Name.ToLower() == cleanName.ToLower()), cancellationToken);
        if (duplicate)
        {
            throw new InvalidOperationException($"Department '{cleanName}' ({cleanCode}) already exists in this company.");
        }

        var dept = new Department
        {
            BusinessUnitId = request.BusinessUnitId,
            Code = cleanCode,
            Name = cleanName,
            Description = request.Description?.Trim(),
            IsActive = true
        };

        await _dbContext.Departments.AddAsync(dept, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        return new DepartmentDto(dept.Id, dept.BusinessUnitId, dept.Code, dept.Name, dept.Description, dept.IsActive);
    }
}

public record GetCompanyOnboardingOptionsQuery(
    Guid BusinessUnitId,
    Guid RequestingAdminUserId
) : IRequest<CompanyOnboardingOptionsDto>;

public class GetCompanyOnboardingOptionsQueryHandler
    : IRequestHandler<GetCompanyOnboardingOptionsQuery, CompanyOnboardingOptionsDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IEmployeeCodeGenerator _codeGenerator;

    public GetCompanyOnboardingOptionsQueryHandler(
        IMagiqueDbContext dbContext,
        IEmployeeCodeGenerator codeGenerator)
    {
        _dbContext = dbContext;
        _codeGenerator = codeGenerator;
    }

    public async Task<CompanyOnboardingOptionsDto> Handle(
        GetCompanyOnboardingOptionsQuery request,
        CancellationToken cancellationToken)
    {
        var bu = await _dbContext.BusinessUnits
            .AsNoTracking()
            .FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, cancellationToken)
            ?? throw new KeyNotFoundException("Business unit not found.");

        var admin = await _dbContext.Users
            .AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == request.RequestingAdminUserId, cancellationToken);

        var departments = await _dbContext.Departments
            .AsNoTracking()
            .Where(d => d.BusinessUnitId == bu.Id && d.IsActive)
            .OrderBy(d => d.Name)
            .Select(d => new DepartmentDto(d.Id, d.BusinessUnitId, d.Code, d.Name, d.Description, d.IsActive))
            .ToListAsync(cancellationToken);

        var assignableRoles = BuildAssignableRoles(bu.BusinessType, admin?.Role);

        var empPreview = await _codeGenerator.PreviewNextCodeAsync(UserType.Employee, cancellationToken);
        var conPreview = await _codeGenerator.PreviewNextCodeAsync(UserType.Contractor, cancellationToken);
        var extPreview = await _codeGenerator.PreviewNextCodeAsync(UserType.ExternalAuditor, cancellationToken);

        var userTypes = new List<UserTypeOptionDto>
        {
            new(UserType.Employee.ToString(), "Permanent Employee", "EMP", empPreview, true),
            new(UserType.Contractor.ToString(), "Contractor / Freelancer", "CON", conPreview, true),
            new(UserType.ExternalAuditor.ToString(), "External Auditor / Consultant", "EXT", extPreview, true),
        };

        return new CompanyOnboardingOptionsDto(
            bu.Id,
            bu.Code,
            bu.Name,
            bu.BusinessType,
            bu.OfficeLocation,
            departments,
            assignableRoles,
            userTypes
        );
    }

    public static bool CanAdminAssignRole(UserRole adminRole, UserRole targetRole)
    {
        if (adminRole == UserRole.ManagingDirector)
        {
            return true;
        }
        if (adminRole == UserRole.SystemAdministrator)
        {
            // Anti-privilege-escalation: SystemAdministrator cannot grant ManagingDirector or promote to SystemAdministrator
            return targetRole != UserRole.ManagingDirector && targetRole != UserRole.SystemAdministrator;
        }
        if (adminRole == UserRole.BarOperationsManager)
        {
            return targetRole is UserRole.WaiterFloorStaff
                or UserRole.FrontBarBartender
                or UserRole.MainStoreManager
                or UserRole.EmployeeRequester;
        }
        if (adminRole == UserRole.DepartmentHead)
        {
            return targetRole == UserRole.EmployeeRequester;
        }
        return false;
    }

    private static List<AssignableRoleDto> BuildAssignableRoles(string businessType, UserRole? adminRole)
    {
        var typeLower = (businessType ?? string.Empty).ToLowerInvariant();
        bool isHospitality = typeLower.Contains("hospitality") || typeLower.Contains("lounge") || typeLower.Contains("bar") || typeLower.Contains("beverage");
        bool isProductionOrEvents = typeLower.Contains("production") || typeLower.Contains("media") || typeLower.Contains("event") || typeLower.Contains("sound") || typeLower.Contains("stage");

        var allRoles = new List<(UserRole Role, string Display, string Category, string Scope, bool Include)>
        {
            (UserRole.EmployeeRequester, "Employee / Requester", "Operations", "BusinessUnit", true),
            (UserRole.DepartmentHead, "Department Head", "Management", "BusinessUnit", true),
            (UserRole.AssetStoreKeeper, "Asset Store Keeper", "Assets & Store", "BusinessUnit", isProductionOrEvents || !isHospitality),
            (UserRole.MainStoreManager, "Main Store Manager", "Inventory & Store", "BusinessUnit", true),
            (UserRole.BarOperationsManager, "Bar Operations Manager", "Hospitality & Bar", "BusinessUnit", isHospitality),
            (UserRole.FrontBarBartender, "Front Bar Bartender", "Hospitality & Bar", "BusinessUnit", isHospitality),
            (UserRole.WaiterFloorStaff, "Waiter / Floor Staff", "Hospitality & Bar", "BusinessUnit", isHospitality),
            (UserRole.AccountantBilling, "Accountant / Billing", "Finance", "BusinessUnit", true),
            (UserRole.InventoryAuditor, "Inventory Auditor", "Audit & Compliance", "Global", true),
            (UserRole.SystemAdministrator, "System Administrator", "IT & Security", "Global", true),
            (UserRole.ManagingDirector, "Managing Director / Owner", "Executive Governance", "Global", true),
        };

        var callerRole = adminRole ?? UserRole.SystemAdministrator;
        return allRoles
            .Where(r => r.Include && CanAdminAssignRole(callerRole, r.Role))
            .Select(r => new AssignableRoleDto(r.Role.ToString(), r.Display, r.Category, r.Scope))
            .ToList();
    }
}
