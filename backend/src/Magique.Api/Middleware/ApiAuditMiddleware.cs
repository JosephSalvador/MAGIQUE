using System.Diagnostics;
using System.Security.Claims;
using Magique.Application.Common.Interfaces;

namespace Magique.Api.Middleware;

/// <summary>
/// Layer 1 Universal Audit Middleware: logs every mutating HTTP request (POST/PUT/PATCH/DELETE)
/// and unauthorized/forbidden access attempt (401/403) into the tamper-evident SecurityAuditLog.
/// </summary>
public class ApiAuditMiddleware
{
    private readonly RequestDelegate _next;

    private static readonly HashSet<string> MutatingMethods = new(StringComparer.OrdinalIgnoreCase)
    {
        "POST", "PUT", "PATCH", "DELETE"
    };

    public ApiAuditMiddleware(RequestDelegate next)
    {
        _next = next;
    }

    public async Task InvokeAsync(HttpContext context, ISecurityAuditService auditService)
    {
        var path = context.Request.Path.Value ?? string.Empty;
        var method = context.Request.Method;

        if (!path.StartsWith("/api/", StringComparison.OrdinalIgnoreCase) ||
            path.StartsWith("/api/v1/auth/login", StringComparison.OrdinalIgnoreCase) ||
            path.StartsWith("/api/v1/auth/refresh", StringComparison.OrdinalIgnoreCase) ||
            path.StartsWith("/api/v1/notifications/stream", StringComparison.OrdinalIgnoreCase))
        {
            await _next(context);
            return;
        }

        var sw = Stopwatch.StartNew();
        await _next(context);
        sw.Stop();

        var statusCode = context.Response.StatusCode;
        var isMutating = MutatingMethods.Contains(method);
        var isAuthFailure = statusCode == StatusCodes.Status401Unauthorized || statusCode == StatusCodes.Status403Forbidden;

        if (!isMutating && !isAuthFailure)
            return;

        var user = context.User;
        Guid? actorId = Guid.TryParse(user.FindFirst(ClaimTypes.NameIdentifier)?.Value, out var uid) ? uid : null;
        var actorCode = user.FindFirst("employeeCode")?.Value ?? user.FindFirst(ClaimTypes.Name)?.Value ?? "ANONYMOUS";
        var actorName = user.FindFirst("fullName")?.Value ?? user.FindFirst(ClaimTypes.Email)?.Value ?? "Anonymous";
        Guid? buId = Guid.TryParse(user.FindFirst("businessUnitId")?.Value, out var b) ? b : null;

        var isSuccess = statusCode is >= 200 and < 400;
        var action = isAuthFailure
            ? (statusCode == 401 ? "API_UNAUTHORIZED" : "API_FORBIDDEN")
            : $"API_{method.ToUpperInvariant()}";

        var category = InferCategory(path);

        try
        {
            await auditService.LogAsync(
                action: action,
                category: category,
                resource: path.Length > 64 ? path[..64] : path,
                resourceId: context.TraceIdentifier,
                actorUserId: actorId,
                actorEmployeeCode: actorCode,
                actorName: actorName,
                businessUnitId: buId,
                businessUnitName: null,
                isSuccess: isSuccess,
                failureReason: isSuccess ? null : $"HTTP {statusCode}",
                metadataJson: System.Text.Json.JsonSerializer.Serialize(new { Method = method, Path = path,
                    StatusCode = statusCode, DurationMs = sw.ElapsedMilliseconds, TraceId = context.TraceIdentifier }));
        }
        catch
        {
            // Never fail the user's business response if secondary audit telemetry fails
        }
    }

    private static string InferCategory(string path)
    {
        var p = path.ToLowerInvariant();
        if (p.Contains("/finance")) return "FINANCE";
        if (p.Contains("/invoices")) return "BILLING";
        if (p.Contains("/bar")) return "BAR";
        if (p.Contains("/assets")) return "ASSETS";
        if (p.Contains("/users") || p.Contains("/auth")) return "IAM";
        if (p.Contains("/settings")) return "SETTINGS";
        return "SYSTEM";
    }
}
