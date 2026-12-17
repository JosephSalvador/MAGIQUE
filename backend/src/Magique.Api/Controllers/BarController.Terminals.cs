using System.Security.Claims;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;

public partial class BarController
{
    [HttpGet("terminals")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> GetPosTerminals([FromQuery] Guid businessUnitId, CancellationToken ct)
    {
        var list = await _mediator.Send(new GetPosTerminalsQuery(businessUnitId), ct);
        return Ok(list);
    }

    [HttpPost("terminals/pairing-code")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> CreateTerminalPairingCode([FromBody] CreateTerminalPairingCodeRequest req, CancellationToken ct)
    {
        try
        {
            var actorId = Guid.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub"), out var id) ? id : Guid.Empty;
            var res = await _mediator.Send(new CreatePosTerminalPairingCodeCommand(req.BusinessUnitId, req.Name, req.BarStationId, actorId), ct);
            return Ok(res);
        }
        catch (Exception ex) when (ex is KeyNotFoundException or InvalidOperationException or ArgumentException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    [HttpPost("terminals/pair")]
    [AllowAnonymous]
    public async Task<IActionResult> PairTerminal([FromBody] PairTerminalRequest req, CancellationToken ct)
    {
        try
        {
            var res = await _mediator.Send(new RedeemPosTerminalPairingCodeCommand(req.PairingCode), ct);
            return Ok(res);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Unauthorized(new { message = ex.Message });
        }
        catch (Exception ex) when (ex is InvalidOperationException or ArgumentException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    [HttpPost("terminals/register")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> RegisterTerminalDirect([FromBody] RegisterTerminalDirectRequest req, CancellationToken ct)
    {
        try
        {
            var actorId = Guid.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub"), out var id) ? id : Guid.Empty;
            var res = await _mediator.Send(new RegisterPosTerminalDirectCommand(req.BusinessUnitId, req.Name, req.BarStationId, actorId), ct);
            return Ok(res);
        }
        catch (UnauthorizedAccessException ex)
        {
            return StatusCode(StatusCodes.Status403Forbidden, new { message = ex.Message });
        }
        catch (Exception ex) when (ex is KeyNotFoundException or InvalidOperationException)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    [HttpPost("terminals/{id:guid}/revoke")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> RevokeTerminal(Guid id, CancellationToken ct)
    {
        var actorId = Guid.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub"), out var uid) ? uid : Guid.Empty;
        var ok = await _mediator.Send(new RevokePosTerminalCommand(id, actorId), ct);
        if (!ok) return NotFound(new { message = "Terminal not found." });
        return Ok(new { revoked = true });
    }
}

public record CreateTerminalPairingCodeRequest(Guid BusinessUnitId, string Name, Guid? BarStationId = null);
public record PairTerminalRequest(string PairingCode);
public record RegisterTerminalDirectRequest(Guid BusinessUnitId, string? Name = null, Guid? BarStationId = null);
