using System.Security.Claims;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Auth.DTOs;
using Magique.Domain.Constants;
using Magique.Domain.Enums;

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

    private Guid GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return Guid.TryParse(sub, out var id) ? id : Guid.Empty;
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
    /// Intelligent Federated Single Sign-On (Google SSO).
    /// Enforces closed-door Zero-Trust whitelist: only pre-registered staff can sign in.
    /// Performs intelligent anomaly detection on client IP and device.
    /// </summary>
    [HttpPost("google-sso")]
    [AllowAnonymous]
    [ProducesResponseType(typeof(GoogleSsoResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> GoogleSso([FromBody] GoogleSsoRequest request)
    {
        try
        {
            var clientIp = HttpContext.Connection.RemoteIpAddress?.ToString() ?? request.ClientIp;
            var response = await _mediator.Send(new GoogleSsoCommand(
                request.Email,
                request.IdToken,
                request.GoogleSubjectId,
                request.DeviceName,
                clientIp,
                request.RequestAccessIfUnregistered,
                request.PhoneOrNote,
                request.FullName
            ));
            return Ok(response);
        }
        catch (UnauthorizedAccessException ex)
        {
            if (ex.Data["canRequestAccess"] is true)
            {
                return Unauthorized(new
                {
                    message = ex.Message,
                    canRequestAccess = true,
                    googleEmail = ex.Data["googleEmail"]?.ToString(),
                    googleName = ex.Data["googleName"]?.ToString()
                });
            }
            return Unauthorized(new { message = ex.Message });
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Intelligent Workstation & Bar/Stoo Terminal PIN Quick-Login.
    /// Used for shared POS tablets and warehouse stations.
    /// Enforces strict 3-strikes lockout defense and fires instant security alerts.
    /// </summary>
    [HttpPost("terminal-pin-login")]
    [AllowAnonymous]
    [ProducesResponseType(typeof(LoginResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> TerminalPinLogin([FromBody] TerminalPinLoginRequest request)
    {
        try
        {
            var clientIp = HttpContext.Connection.RemoteIpAddress?.ToString() ?? request.ClientIp;
            var response = await _mediator.Send(new TerminalPinLoginCommand(
                request.EmployeeCodeOrEmail,
                request.Pin,
                request.TerminalCode,
                clientIp,
                request.SelectedRole,
                request.TerminalBusinessUnitId,
                request.TerminalDeviceToken
            ));
            return Ok(response);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// 1-Step Quick PIN Login for POS terminals (no need to tap name first when PINs are unique at the venue).
    /// Returns HTTP 409 Conflict if two or more active staff share the same PIN.
    /// </summary>
    [HttpPost("terminal-quick-pin-login")]
    [AllowAnonymous]
    [ProducesResponseType(typeof(LoginResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<IActionResult> TerminalQuickPinLogin([FromBody] TerminalQuickPinLoginRequest request)
    {
        try
        {
            var clientIp = HttpContext.Connection.RemoteIpAddress?.ToString() ?? request.ClientIp;
            var response = await _mediator.Send(new TerminalQuickPinLoginCommand(
                request.Pin,
                request.TerminalCode,
                clientIp,
                request.SelectedRole,
                request.TerminalBusinessUnitId,
                request.TerminalDeviceToken
            ));
            return Ok(response);
        }
        catch (AmbiguousPinException ex)
        {
            return Conflict(new { code = "AMBIGUOUS_PIN", message = ex.Message });
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Enrolls initial 4-digit Security PIN for staff onboarding via Google SSO.
    /// Requires active authentication.
    /// </summary>
    [HttpPost("set-initial-pin")]
    [Authorize]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> SetInitialPin([FromBody] SetInitialPinRequest request)
    {
        try
        {
            var currentUserId = GetCurrentUserId();
            var success = await _mediator.Send(new SetInitialPinCommand(currentUserId, request.Pin));
            return Ok(new { success, message = "Security PIN successfully enrolled." });
        }
        catch (Exception ex) when (ex is ArgumentException || ex is KeyNotFoundException)
        {
            return BadRequest(new { message = ex.Message });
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
    /// Requires authentication. Callers may verify their own PIN, or Store Keepers / Admins may verify another staff member's PIN during a handshake.
    /// Locks account on 3 consecutive failures.
    /// </summary>
    [HttpPost("verify-pin")]
    [Authorize]
    [ProducesResponseType(typeof(VerifyPinResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    public async Task<IActionResult> VerifyPin([FromBody] VerifyPinRequest request)
    {
        var currentUserId = GetCurrentUserId();
        var targetUserId = request.UserId == Guid.Empty ? currentUserId : request.UserId;

        if (targetUserId != currentUserId)
        {
            var role = User.FindFirstValue(ClaimTypes.Role);
            bool canVerifyOthers =
                role == UserRole.ManagingDirector.ToString() ||
                role == UserRole.SystemAdministrator.ToString() ||
                User.HasClaim("permission", Permissions.AssetsCheckout) ||
                User.HasClaim("permission", Permissions.UsersActivate) ||
                User.HasClaim("permission", Permissions.UsersUnlock);

            if (!canVerifyOthers)
            {
                return Forbid();
            }
        }

        var response = await _mediator.Send(new VerifyPinCommand(targetUserId, request.Pin));
        return Ok(response);
    }

    /// <summary>
    /// Allows an authenticated employee to update their own secret 4-digit PIN.
    /// Actor identity is strictly derived from the authenticated JWT subject claim (prevents IDOR).
    /// </summary>
    [HttpPost("change-pin")]
    [Authorize]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> ChangePin([FromBody] ChangePinRequest request)
    {
        var currentUserId = GetCurrentUserId();
        if (currentUserId == Guid.Empty)
        {
            return Unauthorized(new { message = "Invalid authentication context." });
        }

        try
        {
            var success = await _mediator.Send(new ChangePinCommand(currentUserId, request.OldPin, request.NewPin));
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
    /// Allows an authenticated employee to change their password (clears MustChangePassword & initial credential).
    /// </summary>
    [HttpPost("change-password")]
    [Authorize]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> ChangePassword([FromBody] ChangePasswordRequest request)
    {
        var currentUserId = GetCurrentUserId();
        if (currentUserId == Guid.Empty)
        {
            return Unauthorized(new { message = "Invalid authentication context." });
        }

        try
        {
            var success = await _mediator.Send(new ChangePasswordCommand(currentUserId, request.OldPassword, request.NewPassword));
            if (!success)
            {
                return BadRequest(new { message = "Failed to update password. Verify your current password and try again." });
            }

            return Ok(new { message = "Password updated successfully." });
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
