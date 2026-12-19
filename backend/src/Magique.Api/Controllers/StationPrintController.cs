using System.Security.Claims;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

[ApiController, Authorize]
[Route("api/v1/station-print")]
public class StationPrintController(IMagiqueDbContext db) : ControllerBase
{
    [HttpPost("{ticketId:guid}/claim")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> Claim(Guid ticketId)
    {
        if (!Guid.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub"), out var actorId))
            return Forbid();
        var actor = await db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == actorId);
        var ticket = await db.BarStationTickets.AsNoTracking().SingleOrDefaultAsync(t => t.Id == ticketId);
        if (actor == null || ticket == null) return NotFound();
        if (actor.Scope != UserScope.Global && actor.Role is not (UserRole.SystemAdministrator or UserRole.ManagingDirector)
            && !actor.GetAllBusinessUnitIds().Contains(ticket.BusinessUnitId)) return Forbid();
        if (ticket.Status != BarTicketStatus.Queued) return Ok(new { claimed = false });
        var key = "station-print-" + ticketId;
        if (await db.SystemSettings.AnyAsync(s => s.BusinessUnitId == ticket.BusinessUnitId && s.Key == key))
            return Ok(new { claimed = false });
        db.SystemSettings.Add(new SystemSetting {
            BusinessUnitId = ticket.BusinessUnitId, Category = "StationPrint",
            Key = key, Value = ticketId.ToString(), DataType = "Claimed", UpdatedByUserId = actorId
        });
        try { await db.SaveChangesAsync(); }
        catch (DbUpdateException)
        {
            if (await db.SystemSettings.AsNoTracking().AnyAsync(s => s.BusinessUnitId == ticket.BusinessUnitId && s.Key == key))
                return Ok(new { claimed = false });
            throw;
        }
        return Ok(new { claimed = true });
    }
}
