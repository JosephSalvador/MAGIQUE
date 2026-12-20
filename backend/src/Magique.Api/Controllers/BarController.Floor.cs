using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;
public partial class BarController
{
    public record FloorRelease(string TerminalCode, long Revision, Guid[] TableIds);
    [HttpPost("floor/{unit:guid}/release")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> ReleaseTerminalTables(Guid unit, FloorRelease request, CancellationToken ct)
    {
        await ScopeAsync(unit);
        if (request.TableIds.Length > 10000) return BadRequest();
        var plan = await FloorPlan.UpdateAsync(_db, unit, null, request.TerminalCode, request.Revision, request.TableIds, ct);
        return Ok(plan);
    }
}
