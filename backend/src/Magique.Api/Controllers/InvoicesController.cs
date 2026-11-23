using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Invoices.Commands;
using Magique.Application.Features.Invoices.Queries;
using Magique.Application.Features.Invoices.DTOs;
using System.Security.Claims;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize] // Handled by Roles and Permissions policies usually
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
    [ProducesResponseType(typeof(List<InvoiceDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetInvoices([FromQuery] Guid? businessUnitId)
    {
        var userId = GetCurrentUserId();
        var invoices = await _mediator.Send(new GetInvoicesByBusinessUnitQuery(userId, businessUnitId));
        return Ok(invoices);
    }

    [HttpPost]
    [ProducesResponseType(typeof(Guid), StatusCodes.Status201Created)]
    public async Task<IActionResult> CreateInvoice([FromBody] CreateInvoiceCommand request)
    {
        // Enforce the actor ID from the JWT token
        var command = request with { ActorUserId = GetCurrentUserId() };
        var id = await _mediator.Send(command);
        return CreatedAtAction(nameof(GetInvoices), new { id }, id);
    }

    [HttpPost("{id:guid}/payments")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    public async Task<IActionResult> RegisterPayment(Guid id, [FromBody] RegisterPaymentRequest request)
    {
        var command = new RegisterPaymentCommand(id, GetCurrentUserId(), request.AmountTzs, request.PaymentMethod, request.ReferenceNote);
        await _mediator.Send(command);
        return Ok(new { message = "Payment registered successfully" });
    }

    [HttpPost("{id:guid}/convert")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    public async Task<IActionResult> ConvertProForma(Guid id)
    {
        var command = new ConvertProFormaToTaxInvoiceCommand(id, GetCurrentUserId());
        var newNumber = await _mediator.Send(command);
        return Ok(new { message = "Converted to Tax Invoice", newInvoiceNumber = newNumber });
    }
}

public class RegisterPaymentRequest
{
    public decimal AmountTzs { get; set; }
    public string PaymentMethod { get; set; } = string.Empty;
    public string? ReferenceNote { get; set; }
}
