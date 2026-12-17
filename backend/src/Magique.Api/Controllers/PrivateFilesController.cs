using System.Security.Claims;
using Magique.Api.Security;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Enums;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;

namespace Magique.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/v1/private-files")]
public sealed class PrivateFilesController(PrivateFileStore store, IMagiqueDbContext db) : ControllerBase
{
    [HttpGet("{reference}")]
    [HasPermission(Permissions.AssetsRead)]
    public async Task<IActionResult> Download(string reference, CancellationToken ct)
    {
        if (!store.TryVerify(reference, out var unit, out var key)) return NotFound();
        if (!Guid.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var userId)) return Unauthorized();
        var user = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId, ct);
        if (user == null || user.IsLocked || user.AccountStatus != AccountStatus.Active ||
            (user.Scope != UserScope.Global && !user.GetAllBusinessUnitIds().Contains(unit))) return Forbid();
        var bytes = await store.ReadAsync(key, ct);
        if (bytes == null) return NotFound();
        Response.Headers.CacheControl = "private, no-store";
        Response.Headers["X-Content-Type-Options"] = "nosniff";
        Response.Headers["Content-Security-Policy"] = "default-src 'none'; sandbox";
        return File(bytes, PrivateFileStore.ContentType(Path.GetExtension(key)));
    }
}
