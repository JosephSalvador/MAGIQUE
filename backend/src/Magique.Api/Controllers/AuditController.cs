using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Audit.DTOs;
using Magique.Application.Features.Audit.Queries;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/audit")]
[Authorize(Roles = "ManagingDirector,SystemAdministrator,InventoryAuditor")]
public class AuditController : ControllerBase
{
    private readonly IMediator _mediator;

    public AuditController(IMediator mediator)
    {
        _mediator = mediator;
    }

    /// <summary>
    /// Retrieves tamper-evident security audit logs with filtering by category, action, and business unit.
    /// Restricted strictly to Managing Director (Owner), System Administrator, and Inventory Auditor.
    /// </summary>
    [HttpGet]
    [ProducesResponseType(typeof(List<SecurityAuditLogDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetAuditLogs(
        [FromQuery] string? category,
        [FromQuery] string? action,
        [FromQuery] Guid? businessUnitId,
        [FromQuery] bool? isSuccess,
        [FromQuery] int limit = 100)
    {
        var logs = await _mediator.Send(new GetSecurityAuditLogsQuery(
            category,
            action,
            businessUnitId,
            isSuccess,
            limit
        ));

        return Ok(logs);
    }
}
