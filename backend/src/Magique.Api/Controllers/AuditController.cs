using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Infrastructure.Security.Authorization;
using Magique.Application.Common.Models;
using Magique.Application.Features.Audit.DTOs;
using Magique.Application.Features.Audit.Queries;
using Magique.Domain.Constants;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/audit")]
[Authorize]
public class AuditController : ControllerBase
{
    private readonly IMediator _mediator;

    public AuditController(IMediator mediator)
    {
        _mediator = mediator;
    }

    /// <summary>
    /// Retrieves tamper-evident security audit logs with filtering by category, action, and business unit.
    /// Restricted strictly to personas holding the 'audit:read' permission (e.g. Managing Director, System Administrator, Inventory Auditor).
    /// </summary>
    [HttpGet]
    [HasPermission(Permissions.AuditRead)]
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

    [HttpGet("paged")]
    [HasPermission(Permissions.AuditRead)]
    [ProducesResponseType(typeof(PagedResult<SecurityAuditLogDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetPagedAuditLogs(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        [FromQuery] string? category = null,
        [FromQuery] string? action = null,
        [FromQuery] Guid? businessUnitId = null,
        [FromQuery] bool? isSuccess = null,
        [FromQuery] string? search = null)
    {
        var result = await _mediator.Send(new GetPagedSecurityAuditLogsQuery(
            page, pageSize, category, action, businessUnitId, isSuccess, search));
        return Ok(result);
    }

    [HttpGet("changes/paged")]
    [HasPermission(Permissions.AuditRead)]
    [ProducesResponseType(typeof(PagedResult<EntityChangeAuditLogDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetPagedEntityChanges(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 25,
        [FromQuery] string? module = null,
        [FromQuery] string? operation = null,
        [FromQuery] Guid? businessUnitId = null,
        [FromQuery] string? search = null)
    {
        var result = await _mediator.Send(new GetPagedEntityChangeAuditLogsQuery(
            page, pageSize, module, operation, businessUnitId, search));
        return Ok(result);
    }

    /// <summary>
    /// Performs full cryptographic SHA-256 hash-chain verification across all stored audit records.
    /// Mathematically proves zero tampering, deletion, or backdating.
    /// </summary>
    [HttpGet("verify-integrity")]
    [HasPermission(Permissions.AuditRead)]
    [ProducesResponseType(typeof(AuditIntegrityResultDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> VerifyIntegrity()
    {
        var result = await _mediator.Send(new VerifyAuditLedgerQuery());
        return Ok(result);
    }
}
