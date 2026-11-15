using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Auth.DTOs;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/auth")]
[EnableRateLimiting("AuthRateLimit")]
public class AuthController : ControllerBase
{
    private readonly IMediator _mediator;

    public AuthController(IMediator mediator)
    {
        _mediator = mediator;
    }

    /// <summary>
    /// Authenticates an employee by email and password, returning a JWT token with authorized role claims.
    /// </summary>
    [HttpPost("login")]
    [AllowAnonymous]
    [ProducesResponseType(typeof(LoginResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> Login([FromBody] LoginRequest request)
    {
        try
        {
            var response = await _mediator.Send(new LoginCommand(request.Email, request.Password));
            return Ok(response);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Self-registration endpoint for new staff.
    /// Creates a provisional account in 'PendingActivation' status.
    /// Staff receives 0 module permissions until explicitly activated by an Administrator or Managing Director.
    /// </summary>
    [HttpPost("register")]
    [AllowAnonymous]
    [ProducesResponseType(typeof(UserPersonaDto), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> Register([FromBody] RegisterStaffRequest request)
    {
        try
        {
            var user = await _mediator.Send(new RegisterStaffCommand(
                request.FullName,
                request.Email,
                request.PhoneNumber,
                request.DesiredDepartment,
                request.DesiredBusinessUnitId,
                request.Password,
                request.Pin
            ));

            return StatusCode(StatusCodes.Status201Created, user);
        }
        catch (Exception ex) when (ex is InvalidOperationException || ex is ArgumentException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Verifies an employee's 4-digit PIN for Digital Handshake asset checkout, stock count sign-off, or privileged approvals.
    /// Locks account on 3 consecutive failures.
    /// </summary>
    [HttpPost("verify-pin")]
    [AllowAnonymous]
    [ProducesResponseType(typeof(VerifyPinResponse), StatusCodes.Status200OK)]
    public async Task<IActionResult> VerifyPin([FromBody] VerifyPinRequest request)
    {
        var response = await _mediator.Send(new VerifyPinCommand(request.UserId, request.Pin));
        return Ok(response);
    }

    /// <summary>
    /// Allows an authenticated employee to update their secret 4-digit PIN.
    /// </summary>
    [HttpPost("change-pin")]
    [Authorize]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> ChangePin([FromBody] ChangePinRequest request)
    {
        try
        {
            var success = await _mediator.Send(new ChangePinCommand(request.UserId, request.OldPin, request.NewPin));
            if (!success)
            {
                return BadRequest(new { message = "Failed to update PIN. Verify your old PIN and try again." });
            }

            return Ok(new { message = "PIN updated successfully." });
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Refreshes an expired short-lived JWT using a valid Refresh Token.
    /// Implements single-use Refresh Token Rotation (RTR) and automated reuse breach detection.
    /// </summary>
    [HttpPost("refresh")]
    [AllowAnonymous]
    [ProducesResponseType(typeof(RefreshTokenResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> RefreshToken([FromBody] RefreshTokenRequest request)
    {
        try
        {
            var response = await _mediator.Send(new RefreshTokenCommand(request.RefreshToken));
            return Ok(response);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Explicitly revokes a Refresh Token upon client logout.
    /// </summary>
    [HttpPost("revoke")]
    [Authorize]
    [ProducesResponseType(StatusCodes.Status200OK)]
    public async Task<IActionResult> RevokeToken([FromBody] RevokeTokenRequest request)
    {
        await _mediator.Send(new RevokeTokenCommand(request.RefreshToken));
        return Ok(new { message = "Token successfully revoked." });
    }
}
