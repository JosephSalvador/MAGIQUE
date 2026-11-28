using System.Security.Claims;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Invoices.Commands;
using Magique.Application.Features.Invoices.DTOs;
using Magique.Application.Features.Invoices.Queries;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/invoices")]
[Authorize]
public class InvoicesController : ControllerBase
{
    private readonly IMediator _mediator;

    public InvoicesController(IMediator mediator)
    {
        _mediator = mediator;
    }

    private Guid GetCurrentUserId()
    {
        var idClaim = User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return Guid.TryParse(idClaim, out var id) ? id : Guid.Empty;
    }

    [HttpGet]
    [HasPermission(Permissions.InvoicesRead)]
    [ProducesResponseType(typeof(List<InvoiceDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetInvoices([FromQuery] Guid? businessUnitId)
    {
        var userId = GetCurrentUserId();
        var invoices = await _mediator.Send(new GetInvoicesByBusinessUnitQuery(userId, businessUnitId));
        return Ok(invoices);
    }

    [HttpGet("clients/{clientId:guid}/statement")]
    [HasPermission(Permissions.InvoicesRead)]
    [ProducesResponseType(typeof(ClientStatementDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetClientStatement(
        Guid clientId,
        [FromQuery] DateTime? startDate,
        [FromQuery] DateTime? endDate)
    {
        var end = endDate ?? DateTime.UtcNow;
        var start = startDate ?? end.AddDays(-90);
        var statement = await _mediator.Send(new GetClientStatementQuery(clientId, start, end, GetCurrentUserId()));
        return Ok(statement);
    }

    [HttpPost]
    [HasPermission(Permissions.InvoicesCreate)]
    [ProducesResponseType(typeof(Guid), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> CreateInvoice([FromBody] CreateInvoiceCommand request)
    {
        // Enforce the actor ID strictly from the JWT token
        var command = request with { ActorUserId = GetCurrentUserId() };
        var id = await _mediator.Send(command);
        return CreatedAtAction(nameof(GetInvoices), new { id }, new { id });
    }

    [HttpPost("{id:guid}/payments")]
    [HasPermission(Permissions.InvoicesCreate)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> RegisterPayment(Guid id, [FromBody] RegisterPaymentRequest request)
    {
        var command = new RegisterPaymentCommand(id, GetCurrentUserId(), request.AmountTzs, request.PaymentMethod, request.ReferenceNote, request.Pin);
        await _mediator.Send(command);
        return Ok(new { message = "Payment registered successfully" });
    }

    [HttpPost("{id:guid}/convert")]
    [HasPermission(Permissions.InvoicesApprove)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> ConvertProForma(Guid id, [FromBody] ConvertProFormaRequest? request = null)
    {
        var command = new ConvertProFormaToTaxInvoiceCommand(id, GetCurrentUserId(), request?.Pin);
        var newNumber = await _mediator.Send(command);
        return Ok(new { message = "Converted to Tax Invoice", newInvoiceNumber = newNumber });
    }
}

public class RegisterPaymentRequest
{
    public decimal AmountTzs { get; set; }
    public string PaymentMethod { get; set; } = string.Empty;
    public string? ReferenceNote { get; set; }
    public string? Pin { get; set; }
}

public record ConvertProFormaRequest(string? Pin = null);
