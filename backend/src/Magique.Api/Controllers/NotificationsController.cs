using System.Security.Claims;
using System.Text.Json;
using System.Text.Json.Serialization;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Notifications;
using Magique.Domain.Enums;

namespace Magique.Api.Controllers;

[ApiController]
[Route("api/v1/notifications")]
[Authorize]
public class NotificationsController : ControllerBase
{
    private static readonly JsonSerializerOptions SseJsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        Converters = { new JsonStringEnumConverter() }
    };

    private readonly IMediator _mediator;
    private readonly INotificationBroadcaster _broadcaster;

    public NotificationsController(IMediator mediator, INotificationBroadcaster broadcaster)
    {
        _mediator = mediator;
        _broadcaster = broadcaster;
    }

    public record BroadcastRequest(string Title, string Message, NotificationSeverity Severity = NotificationSeverity.Info);

    /// <summary>Send an in-app announcement to all active, unlocked accounts.</summary>
    [HttpPost("broadcast")]
    [Authorize(Roles = "SystemAdministrator,ManagingDirector")]
    public async Task<IActionResult> Broadcast([FromBody] BroadcastRequest request,
        [FromServices] INotificationService notifications, CancellationToken cancellationToken)
    {
        if (GetCurrentUserId() == Guid.Empty || User.FindFirstValue("scope") != nameof(UserScope.Global))
            return Forbid();
        if (string.IsNullOrWhiteSpace(request.Title) || request.Title.Trim().Length > 150 ||
            string.IsNullOrWhiteSpace(request.Message) || request.Message.Trim().Length > 2000 ||
            !Enum.IsDefined(request.Severity))
            return BadRequest(new { message = "Provide a title (up to 150 characters), message (up to 2000 characters) and valid severity." });

        var count = await notifications.NotifyRolesAsync(Enum.GetValues<UserRole>(), null,
            "SYSTEM_ANNOUNCEMENT", request.Severity, request.Title.Trim(), request.Message.Trim(),
            AppModule.SystemHub, cancellationToken: cancellationToken);
        return Ok(new { recipientCount = count });
    }

    private Guid GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub");
        return Guid.TryParse(sub, out var id) ? id : Guid.Empty;
    }

    /// <summary>
    /// Returns the authenticated user's persisted notifications and unread count from PostgreSQL.
    /// </summary>
    [HttpGet]
    [ProducesResponseType(typeof(NotificationFeedDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetMyNotifications(
        [FromQuery] bool unreadOnly = false,
        [FromQuery] int limit = 30,
        CancellationToken cancellationToken = default)
    {
        var userId = GetCurrentUserId();
        if (userId == Guid.Empty) return Unauthorized();

        var feed = await _mediator.Send(new GetMyNotificationsQuery(userId, unreadOnly, limit), cancellationToken);
        return Ok(feed);
    }

    /// <summary>
    /// Marks a single notification as read for the authenticated user.
    /// </summary>
    [HttpPost("{id:guid}/read")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> MarkRead(Guid id, CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();
        if (userId == Guid.Empty) return Unauthorized();

        var updated = await _mediator.Send(new MarkNotificationReadCommand(id, userId), cancellationToken);
        if (!updated) return NotFound(new { message = "Notification not found." });
        return Ok(new { isSuccess = true });
    }

    /// <summary>
    /// Marks all unread notifications as read for the authenticated user.
    /// </summary>
    [HttpPost("read-all")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    public async Task<IActionResult> MarkAllRead(CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();
        if (userId == Guid.Empty) return Unauthorized();

        var count = await _mediator.Send(new MarkAllNotificationsReadCommand(userId), cancellationToken);
        return Ok(new { isSuccess = true, markedCount = count });
    }

    /// <summary>
    /// Phase 2 Real-Time Push Stream (Server-Sent Events / text/event-stream).
    /// Streams live PostgreSQL notifications immediately upon creation with 25-second heartbeats.
    /// </summary>
    [HttpGet("stream")]
    public async Task Stream(CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();
        if (userId == Guid.Empty)
        {
            Response.StatusCode = StatusCodes.Status401Unauthorized;
            return;
        }

        Response.Headers["Content-Type"] = "text/event-stream";
        Response.Headers["Cache-Control"] = "no-cache";
        Response.Headers["Connection"] = "keep-alive";
        Response.Headers["X-Accel-Buffering"] = "no"; // Disable Nginx/Cloudflare buffering

        var (connectionId, reader) = _broadcaster.Subscribe(userId);
        try
        {
            var lastEventId = Request.Headers["Last-Event-ID"].FirstOrDefault() ?? Request.Query["lastEventId"].FirstOrDefault();
            var connectedPayload = JsonSerializer.Serialize(new { status = "live", resumedFrom = lastEventId, serverTimeUtc = DateTime.UtcNow });
            await Response.WriteAsync($"event: connected\ndata: {connectedPayload}\n\n", cancellationToken);
            await Response.Body.FlushAsync(cancellationToken);

            while (!cancellationToken.IsCancellationRequested)
            {
                using var heartbeatCts = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
                heartbeatCts.CancelAfter(TimeSpan.FromSeconds(25));

                try
                {
                    if (await reader.WaitToReadAsync(heartbeatCts.Token))
                    {
                        while (reader.TryRead(out var notification))
                        {
                            var json = JsonSerializer.Serialize(notification, SseJsonOptions);
                            await Response.WriteAsync($"event: notification\ndata: {json}\n\n", cancellationToken);
                            await Response.Body.FlushAsync(cancellationToken);
                        }
                    }
                    else
                    {
                        break;
                    }
                }
                catch (OperationCanceledException) when (!cancellationToken.IsCancellationRequested)
                {
                    // Send SSE comment heartbeat to keep proxies & mobile connections alive
                    await Response.WriteAsync(": ping\n\n", cancellationToken);
                    await Response.Body.FlushAsync(cancellationToken);
                }
            }
        }
        catch (OperationCanceledException)
        {
            // Normal client disconnect
        }
        finally
        {
            _broadcaster.Unsubscribe(userId, connectionId);
        }
    }

    /// <summary>
    /// Phase 3 Device Push Token Registration (FCM / APNs / Web Push).
    /// </summary>
    [HttpPost("devices")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    public async Task<IActionResult> RegisterDevice(
        [FromBody] RegisterDeviceTokenRequest request,
        CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();
        if (userId == Guid.Empty) return Unauthorized();

        await _mediator.Send(new RegisterDeviceTokenCommand(userId, request.Token, request.Platform, request.DeviceName), cancellationToken);
        return Ok(new { isSuccess = true });
    }

    /// <summary>
    /// Phase 3 Device Push Token Removal (on logout).
    /// </summary>
    [HttpDelete("devices/{token}")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    public async Task<IActionResult> UnregisterDevice(string token, CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();
        if (userId == Guid.Empty) return Unauthorized();

        await _mediator.Send(new UnregisterDeviceTokenCommand(userId, Uri.UnescapeDataString(token)), cancellationToken);
        return Ok(new { isSuccess = true });
    }
}
