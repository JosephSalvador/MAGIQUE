using System.Security.Claims;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Common.Models;
using Magique.Application.Features.ClientPortal;
using Magique.Application.Features.Invoices.DTOs;
using Magique.Application.Features.Invoices.Queries;
using Magique.Domain.Enums;

namespace Magique.Api.Controllers;

/// <summary>
/// Strictly isolated external Client Portal API.
/// Resolves client identity solely from the authenticated ClientPortal JWT (`PortalUserId == sub`),
/// preventing any cross-client or internal staff data access.
/// </summary>
[ApiController]
[Route("api/v1/client-portal")]
[Authorize(Policy = "ClientPortalOnly")]
public class ClientPortalController : ControllerBase
{
    private readonly IMediator _mediator;

    public ClientPortalController(IMediator mediator)
    {
        _mediator = mediator;
    }

    private Guid GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub");
        return Guid.TryParse(sub, out var id) ? id : Guid.Empty;
    }

    [HttpGet("profile")]
    [ProducesResponseType(typeof(ClientProfileDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> GetMyProfile()
    {
        try
        {
            var profile = await _mediator.Send(new GetClientPortalProfileQuery(GetCurrentUserId()));
            return Ok(profile);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    [HttpGet("invoices")]
    [ProducesResponseType(typeof(List<InvoiceDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> GetMyInvoices()
    {
        try
        {
            var invoices = await _mediator.Send(new GetClientPortalInvoicesQuery(GetCurrentUserId()));
            return Ok(invoices);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    [HttpGet("invoices/paged")]
    [ProducesResponseType(typeof(PagedResult<InvoiceDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> GetMyPagedInvoices(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        [FromQuery] DocumentType? documentType = null,
        [FromQuery] InvoiceStatus? status = null,
        [FromQuery] string? search = null,
        [FromQuery] string? sortBy = null,
        [FromQuery] string? sortDir = "desc")
    {
        try
        {
            var result = await _mediator.Send(new GetPagedClientPortalInvoicesQuery(
                GetCurrentUserId(), page, pageSize, documentType, status, search, sortBy, sortDir));
            return Ok(result);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    [HttpGet("invoices/{id:guid}")]
    [ProducesResponseType(typeof(InvoiceDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetMyInvoiceById(Guid id)
    {
        try
        {
            var invoice = await _mediator.Send(new GetClientPortalInvoiceByIdQuery(GetCurrentUserId(), id));
            return Ok(invoice);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [HttpGet("statement")]
    [ProducesResponseType(typeof(ClientStatementDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetMyStatement(
        [FromQuery] DateTime? startDate,
        [FromQuery] DateTime? endDate)
    {
        try
        {
            var end = endDate ?? DateTime.UtcNow;
            var start = startDate ?? end.AddDays(-90);
            var statement = await _mediator.Send(new GetClientPortalStatementQuery(GetCurrentUserId(), start, end));
            return Ok(statement);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }
}
