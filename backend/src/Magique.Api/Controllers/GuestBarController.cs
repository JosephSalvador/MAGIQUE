using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Magique.Application.Features.Bar;

namespace Magique.Api.Controllers;

/// <summary>
/// Public, token-scoped Guest QR / NFC Table Hub endpoints (zero staff auth, zero Invoice coupling).
/// </summary>
[ApiController]
[Route("api/v1/bar/guest/{qrToken}")]
[AllowAnonymous]
[EnableRateLimiting("GuestQrRateLimit")]
public class GuestBarController : ControllerBase
{
    private readonly IMediator _mediator;

    public GuestBarController(IMediator mediator)
    {
        _mediator = mediator;
    }

    [HttpGet("hub")]
    [ProducesResponseType(typeof(GuestHubResponseDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetHub(string qrToken)
    {
        var hub = await _mediator.Send(new GetGuestHubQuery(qrToken));
        return Ok(hub);
    }

    [HttpGet("bill/lookup")]
    [ProducesResponseType(typeof(List<GuestBillDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> LookupBill(string qrToken, [FromQuery] string query)
    {
        var bills = await _mediator.Send(new LookupGuestBillQuery(qrToken, query));
        return Ok(bills);
    }

    [HttpPost("ping")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    public async Task<IActionResult> PingService(string qrToken, [FromBody] GuestPingRequest request)
    {
        await _mediator.Send(new SubmitGuestServicePingCommand(qrToken, request.PingType, request.OrderId));
        return Ok(new { ok = true });
    }

    [HttpPost("feedback")]
    [ProducesResponseType(typeof(BarGuestFeedbackDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> SubmitFeedback(string qrToken, [FromBody] GuestFeedbackRequest request)
    {
        var fb = await _mediator.Send(new SubmitGuestFeedbackCommand(qrToken, request.Rating, request.Comment, request.OrderNumber));
        return StatusCode(StatusCodes.Status201Created, fb);
    }

    [HttpPost("loyalty")]
    [ProducesResponseType(typeof(GuestLoyaltyResultDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> JoinOrCheckLoyalty(string qrToken, [FromBody] GuestLoyaltyRequest request)
    {
        var result = await _mediator.Send(new JoinOrCheckGuestLoyaltyCommand(
            qrToken, request.FullName, request.PhoneNumber, request.Email,
            request.BirthdayMonth, request.BirthdayDay, request.MarketingOptIn));
        return Ok(result);
    }

    [HttpPost("orders")]
    [ProducesResponseType(typeof(GuestBillDto), StatusCodes.Status201Created)]
    public async Task<IActionResult> SubmitOrder(string qrToken, [FromBody] GuestOrderRequest request)
    {
        var bill = await _mediator.Send(new SubmitGuestOrderCommand(
            qrToken, request.ActiveOrderId, request.GuestTabLabel, request.Items));
        return StatusCode(StatusCodes.Status201Created, bill);
    }
}

public record GuestPingRequest(string PingType = "CallWaiter", Guid? OrderId = null);
public record GuestFeedbackRequest(int Rating = 3, string? Comment = null, string? OrderNumber = null);
public record GuestLoyaltyRequest(
    string FullName,
    string PhoneNumber,
    string? Email = null,
    int? BirthdayMonth = null,
    int? BirthdayDay = null,
    bool MarketingOptIn = true
);
public record GuestOrderRequest(
    Guid? ActiveOrderId,
    string? GuestTabLabel,
    List<CreateBarOrderItemInput> Items
);
