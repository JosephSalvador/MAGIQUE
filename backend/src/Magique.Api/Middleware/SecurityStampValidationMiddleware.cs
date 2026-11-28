using System.Security.Claims;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Middleware;

public class SecurityStampValidationMiddleware
{
    private readonly RequestDelegate _next;

    public SecurityStampValidationMiddleware(RequestDelegate next)
    {
        _next = next;
    }

    public async Task InvokeAsync(HttpContext context, IMagiqueDbContext dbContext)
    {
        if (context.User.Identity?.IsAuthenticated == true)
        {
            var subClaim = context.User.FindFirstValue(ClaimTypes.NameIdentifier);
            var stampClaim = context.User.FindFirstValue("security_stamp");

            if (!Guid.TryParse(subClaim, out var userId) || !Guid.TryParse(stampClaim, out var tokenStamp))
            {
                context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                context.Response.ContentType = "application/json";
                await context.Response.WriteAsync("{\"message\":\"Malformed authentication token claims. Please re-authenticate.\"}");
                return;
            }

            var user = await dbContext.Users
                .AsNoTracking()
                .Select(u => new { u.Id, u.SecurityStamp, u.AccountStatus, u.IsLocked })
                .FirstOrDefaultAsync(u => u.Id == userId);

            // Zero-Trust Check: If user does not exist, security stamp changed, locked, or disabled -> REVOKE IMMEDIATELY
            if (user == null ||
                user.SecurityStamp != tokenStamp ||
                user.IsLocked ||
                user.AccountStatus == AccountStatus.Locked ||
                user.AccountStatus == AccountStatus.Deactivated ||
                user.AccountStatus == AccountStatus.Rejected)
            {
                context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                context.Response.ContentType = "application/json";
                await context.Response.WriteAsync("{\"message\":\"Security session revoked or expired. Please re-authenticate.\"}");
                return;
            }
        }

        await _next(context);
    }
}
