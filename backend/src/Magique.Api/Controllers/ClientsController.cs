using System.Security.Claims;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Common.Models;
using Magique.Application.Features.ClientPortal;
using Magique.Application.Features.Clients;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/clients")]
[Authorize]
public class ClientsController : ControllerBase
{
    private readonly IMediator _mediator;

    public ClientsController(IMediator mediator)
    {
        _mediator = mediator;
    }

    private Guid GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return Guid.TryParse(sub, out var id) ? id : Guid.Empty;
    }

    [HttpGet]
    [HasPermission(Permissions.InvoicesRead)]
    [ProducesResponseType(typeof(List<ClientSummaryDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetClients([FromQuery] string? search)
    {
        var clients = await _mediator.Send(new GetClientsQuery(search));
        return Ok(clients);
    }

    [HttpGet("paged")]
    [HasPermission(Permissions.InvoicesRead)]
    [ProducesResponseType(typeof(PagedResult<ClientSummaryDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetPagedClients(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        [FromQuery] string? search = null,
        [FromQuery] string? sortBy = null,
        [FromQuery] string? sortDir = "asc")
    {
        var result = await _mediator.Send(new GetPagedClientsQuery(
            page, pageSize, search, sortBy, sortDir));
        return Ok(result);
    }

    [HttpPost]
    [HasPermission(Permissions.InvoicesCreate)]
    [ProducesResponseType(typeof(ClientSummaryDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateClient([FromBody] CreateClientRequest request)
    {
        var client = await _mediator.Send(new CreateClientProfileCommand(
            request.Name,
            request.TinNumber,
            request.VrnNumber,
            request.BillingAddress,
            request.Email,
            request.PhoneNumber,
            request.MaxCreditLimit,
            GetCurrentUserId()
        ));
        return CreatedAtAction(nameof(GetClients), new { id = client.Id }, client);
    }

    [HttpPut("{id:guid}")]
    [HasPermission(Permissions.InvoicesCreate)]
    [ProducesResponseType(typeof(ClientSummaryDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> UpdateClient(Guid id, [FromBody] CreateClientRequest request)
    {
        try
        {
            var client = await _mediator.Send(new UpdateClientProfileCommand(
                id,
                request.Name,
                request.TinNumber,
                request.VrnNumber,
                request.BillingAddress,
                request.Email,
                request.PhoneNumber,
                request.MaxCreditLimit,
                GetCurrentUserId()
            ));
            return Ok(client);
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
    }

    [HttpPost("{id:guid}/portal-access")]
    [HasPermission(Permissions.InvoicesApprove)]
    [ProducesResponseType(typeof(EnableClientPortalAccessResult), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> EnablePortalAccess(Guid id, [FromBody] EnableClientPortalAccessRequest request)
    {
        try
        {
            var result = await _mediator.Send(new EnableClientPortalAccessCommand(
                id,
                request.Email,
                request.FullName,
                request.Password,
                GetCurrentUserId(),
                request.AdminPin
            ));
            return Ok(result);
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
        catch (Exception ex) when (ex is ArgumentException || ex is InvalidOperationException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }
}

public record EnableClientPortalAccessRequest(
    string Email,
    string FullName,
    string Password,
    string? AdminPin = null
);

public record CreateClientRequest(
    string Name,
    string? TinNumber,
    string? VrnNumber,
    string? BillingAddress,
    string? Email,
    string? PhoneNumber,
    decimal? MaxCreditLimit
);
