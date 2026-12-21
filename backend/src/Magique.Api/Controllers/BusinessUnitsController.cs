using System.Security.Claims;
using Microsoft.EntityFrameworkCore;
using Magique.Infrastructure.Persistence;
using Magique.Application.Common.Interfaces;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Assets.Commands;
using Magique.Application.Features.Assets.DTOs;
using Magique.Application.Features.Assets.Queries;
using Magique.Application.Features.Organization;
using Magique.Application.Features.Settings;
using Magique.Domain.Constants;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/business-units")]
[Authorize]
public class BusinessUnitsController : ControllerBase
{
    private readonly IMediator _mediator;

    public BusinessUnitsController(IMediator mediator)
    {
        _mediator = mediator;
    }

    public record OwnerAction(string Pin, string Action);

    [HttpPost("{id:guid}/lifecycle")]
    public async Task<IActionResult> Lifecycle(Guid id, OwnerAction request,
        [FromServices] MagiqueDbContext db, [FromServices] IStepUpPinVerifier pins, CancellationToken ct)
    {
        var actor = await db.Users.AsNoTracking().SingleOrDefaultAsync(x => x.Id == GetCurrentUserId(), ct);
        if (actor == null || actor.Role != UserRole.ExecutiveOwner || actor.Scope != UserScope.Global ||
            actor.AccountStatus != AccountStatus.Active || actor.IsLocked) return Forbid();
        if (request.Action is not ("delete" or "archive" or "restore" or "lock") ||
            string.IsNullOrWhiteSpace(request.Pin)) return BadRequest();
        await pins.VerifyAndAuditAsync(actor.Id, request.Pin, "company." + request.Action,
            "ORG", "BusinessUnit", id.ToString(), cancellationToken: ct);
        await using var tx = await db.Database.BeginTransactionAsync(ct);
        var company = await db.BusinessUnits.FromSqlInterpolated(
            $"SELECT * FROM org.business_units WHERE \"Id\" = {id} FOR UPDATE").SingleOrDefaultAsync(ct);
        if (company == null || company.IsDeleted) return NotFound();
        if ((company.Code == "MN-HQ" || company.Name.Equals("Magical Network", StringComparison.OrdinalIgnoreCase)) && request.Action is "delete" or "archive")
            return Conflict(new { error = "Magical Network is protected." });
        var action = request.Action;
        if (action == "delete")
        {
            // Preserve any company with linked operational records, including historical ones.
            foreach (var entity in db.Model.GetEntityTypes())
            {
                if (entity.GetTableName() is not string table || entity.IsOwned()) continue;
                var store = Microsoft.EntityFrameworkCore.Metadata.StoreObjectIdentifier.Table(table, entity.GetSchema());
                foreach (var prop in entity.GetProperties().Where(p =>
                    (p.ClrType == typeof(Guid) || p.ClrType == typeof(Guid?)) &&
                    (p.Name.EndsWith("BusinessUnitId") || p.Name.EndsWith("VenueId") || p.Name.EndsWith("CompanyId"))))
                {
                    if (prop.GetColumnName(store) is not string column) continue;
                    var sql = $"SELECT EXISTS(SELECT 1 FROM \"{entity.GetSchema() ?? "public"}\".\"{table}\" WHERE \"{column}\" = {{0}}) AS \"Value\"";
                    if (await db.Database.SqlQueryRaw<bool>(sql, id).SingleAsync(ct))
                    {
                        action = "archive";
                        break;
                    }
                }
                if (action == "archive") break;
            }
        }
        company.IsActive = action == "restore";
        company.IsDeleted = action == "delete";
        company.DeletedAt = action is "archive" or "delete" ? DateTime.UtcNow : null;
        company.UpdatedAt = DateTime.UtcNow;
        await db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return Ok(new { action });
    }

    private Guid GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub");
        return Guid.TryParse(sub, out var id) ? id : Guid.Empty;
    }

    /// <summary>
    /// Lists all registered companies / branches / business units across Magique Group Holding,
    /// including total asset counts and capitalized value.
    /// </summary>
    [HttpGet]
    [HasPermission(Permissions.BusinessUnitsRead)]
    [ProducesResponseType(typeof(List<BusinessUnitDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetBusinessUnits()
    {
        var businesses = await _mediator.Send(new GetBusinessUnitsQuery());
        var actor = await HttpContext.RequestServices.GetRequiredService<MagiqueDbContext>().Users
            .AsNoTracking().SingleOrDefaultAsync(u => u.Id == GetCurrentUserId());
        if (actor == null || actor.AccountStatus != AccountStatus.Active || actor.IsLocked) return Forbid();
        if (actor.Scope == UserScope.Global) return Ok(actor.Role == UserRole.ExecutiveOwner ? businesses : businesses.Where(b => b.IsActive));
        var ids = actor.GetAllBusinessUnitIds();
        return Ok(businesses.Where(b => b.IsActive && (ids.Contains(b.Id) ||
            (actor.Scope == UserScope.Category && actor.AssignedCategory != null && b.Category == actor.AssignedCategory))));
    }

    /// <summary>
    /// Returns cascading onboarding options for a selected company:
    /// existing departments in that company, roles assignable by the current administrator,
    /// and read-only auto-generated official code previews (e.g. EMP-1001, CON-1001, EXT-1001).
    /// </summary>
    [HttpGet("{id:guid}/onboarding-options")]
    [HasPermission(Permissions.UsersActivate)]
    [ProducesResponseType(typeof(CompanyOnboardingOptionsDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetOnboardingOptions(Guid id)
    {
        try
        {
            var options = await _mediator.Send(new GetCompanyOnboardingOptionsQuery(id, GetCurrentUserId()));
            return Ok(options);
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Lists all active departments belonging to a specific company.
    /// </summary>
    [HttpGet("{id:guid}/departments")]
    [HasPermission(Permissions.BusinessUnitsRead)]
    [ProducesResponseType(typeof(List<DepartmentDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetDepartments(Guid id)
    {
        var departments = await _mediator.Send(new GetDepartmentsByCompanyQuery(id));
        return Ok(departments);
    }

    /// <summary>
    /// Creates a new department inside a specific company.
    /// </summary>
    [HttpPost("{id:guid}/departments")]
    [HasPermission(Permissions.BusinessUnitsManage)]
    [ProducesResponseType(typeof(DepartmentDto), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> CreateDepartment(Guid id, [FromBody] CreateDepartmentRequest request)
    {
        try
        {
            var dept = await _mediator.Send(new CreateDepartmentCommand(id, request.Code, request.Name, request.Description));
            return CreatedAtAction(nameof(GetDepartments), new { id }, dept);
        }
        catch (Exception ex) when (ex is ArgumentException || ex is InvalidOperationException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Lists all physical locations (warehouses, offices, bars, lounges) for a specific company.
    /// </summary>
    [HttpGet("{id:guid}/locations")]
    [HasPermission(Permissions.BusinessUnitsRead)]
    [ProducesResponseType(typeof(List<LocationDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetLocations(Guid id)
    {
        var locations = await _mediator.Send(new GetLocationsByCompanyQuery(id));
        return Ok(locations);
    }

    /// <summary>
    /// Creates a new physical location inside a specific company.
    /// </summary>
    [HttpPost("{id:guid}/locations")]
    [HasPermission(Permissions.BusinessUnitsManage)]
    [ProducesResponseType(typeof(LocationDto), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> CreateLocation(Guid id, [FromBody] CreateLocationRequest request)
    {
        if (!Enum.TryParse<LocationType>(request.LocationType, true, out var locType))
            locType = LocationType.Branch;

        try
        {
            var loc = await _mediator.Send(new CreateLocationCommand(
                id,
                request.Code,
                request.Name,
                locType,
                request.Address ?? string.Empty,
                request.IsPrimary
            ));
            return CreatedAtAction(nameof(GetLocations), new { id }, loc);
        }
        catch (Exception ex) when (ex is ArgumentException || ex is InvalidOperationException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Updates an existing subsidiary's metadata (name, address, TIN, VRN, currency, active status).
    /// </summary>
    [HttpPut("{id:guid}")]
    [HasPermission(Permissions.BusinessUnitsManage)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> UpdateBusinessUnit(Guid id, [FromBody] UpdateBusinessUnitRequest request)
    {
        try
        {
            await _mediator.Send(new UpdateBusinessUnitCommand(
                id,
                GetCurrentUserId(),
                request.Name,
                request.BusinessType,
                request.OfficeLocation,
                request.TaxIdentificationNumber,
                request.VrnNumber,
                request.Currency,
                request.IsActive,
                request.Category,
                request.EnabledModules
            ));
            return Ok(new { updated = true });
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Registers a new subsidiary business unit or regional branch office under the holding group.
    /// Restricted to Group Managing Director (Owner) or System Administrator.
    /// </summary>
    [HttpPost]
    [HasPermission(Permissions.BusinessUnitsManage)]
    [ProducesResponseType(typeof(BusinessUnitDto), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> CreateBusinessUnit([FromBody] CreateBusinessUnitRequest request)
    {
        try
        {
            var business = await _mediator.Send(new CreateBusinessUnitCommand(
                request.Code,
                request.Name,
                request.BusinessType,
                request.OfficeLocation,
                request.TaxIdentificationNumber,
                request.Currency,
                request.VrnNumber,
                request.Category,
                request.EnabledModules,
                request.Departments,
                request.AutoCreateStarterBarSetup,
                request.ManagerFullName,
                request.ManagerEmail,
                GetCurrentUserId()
            ));

            return CreatedAtAction(nameof(GetBusinessUnits), null, business);
        }
        catch (InvalidOperationException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }
}

public record UpdateBusinessUnitRequest(
    string Name,
    string BusinessType,
    string OfficeLocation,
    string? TaxIdentificationNumber = null,
    string? VrnNumber = null,
    string Currency = "TZS",
    bool IsActive = true,
    string? Category = null,
    List<string>? EnabledModules = null
);

public record CreateLocationRequest(
    string Code,
    string Name,
    string LocationType = "Office",
    string? Address = null,
    bool IsPrimary = false
);
