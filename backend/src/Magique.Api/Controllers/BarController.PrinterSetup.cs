using Magique.Domain.Constants;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    [HttpPost("terminal-printer/{unit:guid}/verify")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> VerifyTerminalPrinter(Guid unit, PrinterSetupRequest input, CancellationToken ct)
    {
        await ConfirmAsync(unit, input.Pin, "TERMINAL_PRINTER_SETUP", input.StationId ?? unit,
            UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.ManagingDirector,
            UserRole.ExecutiveOwner, UserRole.GroupBarManager, UserRole.SystemAdministrator);
        if (input.StationId.HasValue && !await _db.BarStations.AnyAsync(s => s.Id == input.StationId && s.BusinessUnitId == unit, ct))
            return BadRequest(new { error = "Counter does not belong to this venue." });
        return Ok(new { success = true });
    }

    [HttpPost("terminal-printer/verify")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> VerifyLocalTerminalPrinter(PrinterSetupRequest input)
    {
        var actor = await _db.Users.AsNoTracking().SingleAsync(u => u.Id == GetCurrentUserId());
        if (actor.AccountStatus != AccountStatus.Active || actor.IsLocked ||
            !actor.GetAllAssignedRoles().Any(r => r is UserRole.BarOperationsManager or UserRole.BarSupervisor
                or UserRole.ManagingDirector or UserRole.ExecutiveOwner or UserRole.GroupBarManager
                or UserRole.SystemAdministrator))
            return Forbid();
        if (string.IsNullOrWhiteSpace(input.Pin)) return BadRequest(new { error = "Enter your personal PIN." });
        await _pins.VerifyAndAuditAsync(actor.Id, input.Pin, "TERMINAL_PRINTER_SETUP", "BAR", "Bar",
            actor.Id.ToString(), cancellationToken: HttpContext.RequestAborted);
        return Ok(new { success = true });
    }
}

public record PrinterSetupRequest(string Pin, Guid? StationId);
