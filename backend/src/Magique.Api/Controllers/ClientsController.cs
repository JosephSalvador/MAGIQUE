using System.Security.Claims;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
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
}

public record CreateClientRequest(
    string Name,
    string? TinNumber,
    string? VrnNumber,
    string? BillingAddress,
    string? Email,
    string? PhoneNumber,
    decimal? MaxCreditLimit
);
