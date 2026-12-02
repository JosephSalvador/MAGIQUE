using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Infrastructure.Security.Authorization;
using Magique.Application.Features.Auth.Commands;
using Magique.Application.Features.Auth.DTOs;
using Magique.Application.Features.Users.Queries;
using Magique.Domain.Constants;
using Magique.Domain.Enums;
using System.Security.Claims;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/users")]
[Authorize]
public class UsersController : ControllerBase
{
    private readonly IMediator _mediator;

    public UsersController(IMediator mediator)
    {
        _mediator = mediator;
    }

    private Guid GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return Guid.TryParse(sub, out var id) ? id : Guid.Empty;
    }

    /// <summary>
    /// Lists all registered employee personas across departments with their current lockout and PIN status.
    /// Supports optional filtering by AccountStatus (e.g. ?status=PendingActivation).
    /// </summary>
    [HttpGet]
    [HasPermission(Permissions.UsersRead)]
    [ProducesResponseType(typeof(List<UserPersonaDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetUsers([FromQuery] AccountStatus? status)
    {
        var users = await _mediator.Send(new GetUsersQuery(status));
        return Ok(users);
    }

    /// <summary>
    /// Lists staff accounts currently awaiting administrative activation ("holding queue").
    /// </summary>
    [HttpGet("pending")]
    [HasPermission(Permissions.UsersActivate)]
    [ProducesResponseType(typeof(List<UserPersonaDto>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetPendingActivations()
    {
        var users = await _mediator.Send(new GetUsersQuery(AccountStatus.PendingActivation));
        return Ok(users);
    }

    /// <summary>
    /// Directly invites and provisions an active staff member (Managing Director / Admin only).
    /// Bypasses the holding queue because identity and authorization are verified upfront by the administrator.
    /// The invited user can immediately sign in via Google SSO.
    /// </summary>
    [HttpPost("invite")]
    [HasPermission(Permissions.UsersActivate)]
    [ProducesResponseType(typeof(UserPersonaDto), StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> InviteStaff([FromBody] InviteStaffRequest request)
    {
        try
        {
            var adminId = GetCurrentUserId();
            var user = await _mediator.Send(new InviteStaffCommand(
                adminId,
                request.FullName,
                request.Email,
                request.Department,
                request.BusinessUnitId,
                request.Role,
                request.Password,
                request.InitialPin
            ));
            return StatusCode(StatusCodes.Status201Created, user);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
        catch (Exception ex) when (ex is ArgumentException || ex is InvalidOperationException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Activates a self-registered staff member, assigning their official Employee Code (e.g. EMP-025), Role, and Department.
    /// Unlocks access to authorized modules.
    /// </summary>
    [HttpPost("{id:guid}/activate")]
    [HasPermission(Permissions.UsersActivate)]
    [ProducesResponseType(typeof(UserPersonaDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> ActivateStaff(Guid id, [FromBody] ActivateStaffRequest request)
    {
        try
        {
            var adminId = GetCurrentUserId();
            var activatedUser = await _mediator.Send(new ActivateStaffCommand(
                id,
                adminId,
                request.OfficialEmployeeCode,
                request.AssignedRole,
                request.Department,
                request.BusinessUnitId,
                request.Scope,
                request.OfficeLocation,
                request.AdminPin,
                request.DepartmentId,
                request.UserType
            ));

            return Ok(activatedUser);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
        catch (Exception ex) when (ex is ArgumentException || ex is InvalidOperationException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Rejects a staff self-registration application with a formal reason. Account remains with zero access.
    /// </summary>
    [HttpPost("{id:guid}/reject")]
    [HasPermission(Permissions.UsersReject)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> RejectStaff(Guid id, [FromBody] RejectStaffRequest request)
    {
        try
        {
            var adminId = GetCurrentUserId();
            var success = await _mediator.Send(new RejectStaffCommand(id, adminId, request.Reason, request.AdminPin));
            if (!success)
            {
                return BadRequest(new { message = "User not found or cannot be rejected." });
            }

            return Ok(new { message = "Registration application rejected." });
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Deactivates an existing staff member (e.g. employment termination). Instantly revokes all active sessions.
    /// </summary>
    [HttpPost("{id:guid}/deactivate")]
    [HasPermission(Permissions.UsersDeactivate)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> DeactivateStaff(Guid id, [FromBody] DeactivateStaffRequest request)
    {
        try
        {
            var adminId = GetCurrentUserId();
            var success = await _mediator.Send(new DeactivateStaffCommand(id, adminId, request.AdminPin));
            if (!success)
            {
                return BadRequest(new { message = "User not found or already deactivated." });
            }

            return Ok(new { message = "Staff member successfully deactivated. All sessions revoked." });
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Unlocks a locked employee account (Reserved for System Administrators & Managing Directors).
    /// </summary>
    [HttpPost("{id:guid}/unlock")]
    [HasPermission(Permissions.UsersUnlock)]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> UnlockUser(Guid id, [FromBody] UnlockUserRequest request)
    {
        try
        {
            var adminId = GetCurrentUserId();
            var success = await _mediator.Send(new UnlockUserCommand(id, adminId, request.AdminPin));
            if (!success)
            {
                return NotFound(new { message = "User not found or already unlocked." });
            }

            return Ok(new { message = "User account successfully unlocked." });
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }

    /// <summary>
    /// Updates staff member profile, assigned role, department, or office location (Managing Director / Admin).
    /// </summary>
    [HttpPut("{id:guid}")]
    [HasPermission(Permissions.UsersActivate)]
    [ProducesResponseType(typeof(UserPersonaDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> UpdateStaff(Guid id, [FromBody] UpdateStaffRequest request)
    {
        try
        {
            var adminId = GetCurrentUserId();
            var user = await _mediator.Send(new UpdateStaffCommand(
                id,
                adminId,
                request.FullName,
                request.PhoneNumber,
                request.Department,
                request.Role,
                request.Scope,
                request.BusinessUnitId,
                request.OfficeLocation
            ));

            return Ok(user);
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { message = ex.Message });
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
    }
}
