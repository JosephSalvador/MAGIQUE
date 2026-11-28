using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Notifications;

public record NotificationDto(
    Guid Id,
    Guid RecipientUserId,
    Guid? BusinessUnitId,
    string Type,
    NotificationSeverity Severity,
    string SeverityName,
    string Title,
    string Message,
    AppModule TargetModule,
    string TargetModuleName,
    string? TargetTab,
    string? EntityId,
    bool IsRead,
    DateTime? ReadAt,
    DateTime CreatedAt
);

public record NotificationFeedDto(
    int UnreadCount,
    List<NotificationDto> Items
);

public record RegisterDeviceTokenRequest(
    string Token,
    string Platform = "android",
    string? DeviceName = null
);

// --- Queries ---

public record GetMyNotificationsQuery(
    Guid UserId,
    bool UnreadOnly = false,
    int Limit = 30
) : IRequest<NotificationFeedDto>;

public class GetMyNotificationsQueryHandler : IRequestHandler<GetMyNotificationsQuery, NotificationFeedDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetMyNotificationsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<NotificationFeedDto> Handle(GetMyNotificationsQuery request, CancellationToken cancellationToken)
    {
        var take = Math.Clamp(request.Limit, 1, 100);

        var unreadCount = await _dbContext.Notifications
            .AsNoTracking()
            .CountAsync(n => n.RecipientUserId == request.UserId && !n.IsRead, cancellationToken);

        var query = _dbContext.Notifications
            .AsNoTracking()
            .Where(n => n.RecipientUserId == request.UserId);

        if (request.UnreadOnly)
        {
            query = query.Where(n => !n.IsRead);
        }

        var items = await query
            .OrderByDescending(n => n.CreatedAt)
            .Take(take)
            .Select(n => new NotificationDto(
                n.Id,
                n.RecipientUserId,
                n.BusinessUnitId,
                n.Type,
                n.Severity,
                n.Severity.ToString(),
                n.Title,
                n.Message,
                n.TargetModule,
                n.TargetModule.ToString(),
                n.TargetTab,
                n.EntityId,
                n.IsRead,
                n.ReadAt,
                n.CreatedAt
            ))
            .ToListAsync(cancellationToken);

        return new NotificationFeedDto(unreadCount, items);
    }
}

// --- Commands ---

public record MarkNotificationReadCommand(Guid NotificationId, Guid UserId) : IRequest<bool>;

public class MarkNotificationReadCommandHandler : IRequestHandler<MarkNotificationReadCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;

    public MarkNotificationReadCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> Handle(MarkNotificationReadCommand request, CancellationToken cancellationToken)
    {
        var notification = await _dbContext.Notifications
            .FirstOrDefaultAsync(n => n.Id == request.NotificationId && n.RecipientUserId == request.UserId, cancellationToken);

        if (notification == null)
        {
            return false;
        }

        notification.MarkAsRead();
        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record MarkAllNotificationsReadCommand(Guid UserId) : IRequest<int>;

public class MarkAllNotificationsReadCommandHandler : IRequestHandler<MarkAllNotificationsReadCommand, int>
{
    private readonly IMagiqueDbContext _dbContext;

    public MarkAllNotificationsReadCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<int> Handle(MarkAllNotificationsReadCommand request, CancellationToken cancellationToken)
    {
        var unread = await _dbContext.Notifications
            .Where(n => n.RecipientUserId == request.UserId && !n.IsRead)
            .ToListAsync(cancellationToken);

        if (unread.Count == 0)
        {
            return 0;
        }

        foreach (var item in unread)
        {
            item.MarkAsRead();
        }

        await _dbContext.SaveChangesAsync(cancellationToken);
        return unread.Count;
    }
}

public record RegisterDeviceTokenCommand(
    Guid UserId,
    string Token,
    string Platform,
    string? DeviceName
) : IRequest<bool>;

public class RegisterDeviceTokenCommandHandler : IRequestHandler<RegisterDeviceTokenCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;

    public RegisterDeviceTokenCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> Handle(RegisterDeviceTokenCommand request, CancellationToken cancellationToken)
    {
        var cleanToken = request.Token.Trim();
        if (string.IsNullOrWhiteSpace(cleanToken))
        {
            throw new ArgumentException("Device push token is required.");
        }

        var existing = await _dbContext.UserDeviceTokens
            .FirstOrDefaultAsync(t => t.Token == cleanToken, cancellationToken);

        if (existing != null)
        {
            existing.UserId = request.UserId;
            existing.Platform = request.Platform.Trim().ToLowerInvariant();
            existing.DeviceName = request.DeviceName?.Trim();
            existing.IsActive = true;
            existing.LastSeenAt = DateTime.UtcNow;
        }
        else
        {
            await _dbContext.UserDeviceTokens.AddAsync(new UserDeviceToken
            {
                UserId = request.UserId,
                Token = cleanToken,
                Platform = request.Platform.Trim().ToLowerInvariant(),
                DeviceName = request.DeviceName?.Trim(),
                IsActive = true,
                LastSeenAt = DateTime.UtcNow
            }, cancellationToken);
        }

        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}

public record UnregisterDeviceTokenCommand(Guid UserId, string Token) : IRequest<bool>;

public class UnregisterDeviceTokenCommandHandler : IRequestHandler<UnregisterDeviceTokenCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;

    public UnregisterDeviceTokenCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> Handle(UnregisterDeviceTokenCommand request, CancellationToken cancellationToken)
    {
        var cleanToken = request.Token.Trim();
        var existing = await _dbContext.UserDeviceTokens
            .FirstOrDefaultAsync(t => t.UserId == request.UserId && t.Token == cleanToken, cancellationToken);

        if (existing == null)
        {
            return false;
        }

        existing.IsActive = false;
        existing.LastSeenAt = DateTime.UtcNow;
        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}
