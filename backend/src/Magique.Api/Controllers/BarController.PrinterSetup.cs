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
            UserRole.ExecutiveOwner, UserRole.GroupBarManager);
        if (input.StationId.HasValue && !await _db.BarStations.AnyAsync(s => s.Id == input.StationId && s.BusinessUnitId == unit, ct))
            return BadRequest(new { error = "Counter does not belong to this venue." });
        return Ok(new { success = true });
    }
}

public record PrinterSetupRequest(string Pin, Guid? StationId);
