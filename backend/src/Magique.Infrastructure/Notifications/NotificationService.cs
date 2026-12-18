using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Notifications;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace Magique.Infrastructure.Notifications;

public class NotificationService : INotificationService
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly INotificationBroadcaster _broadcaster;
    private readonly IExternalNotificationDispatcher _externalDispatcher;
    private readonly ILogger<NotificationService> _logger;

    public NotificationService(
        IMagiqueDbContext dbContext,
        INotificationBroadcaster broadcaster,
        IExternalNotificationDispatcher externalDispatcher,
        ILogger<NotificationService> logger)
    {
        _dbContext = dbContext;
        _broadcaster = broadcaster;
        _externalDispatcher = externalDispatcher;
        _logger = logger;
    }

    public async Task<int> NotifyRolesAsync(
        IReadOnlyCollection<UserRole> roles,
        Guid? businessUnitId,
        string type,
        NotificationSeverity severity,
        string title,
        string message,
        AppModule targetModule,
        string? targetTab = null,
        string? entityId = null,
        string? dedupeKey = null,
        CancellationToken cancellationToken = default,
        Guid? excludeActorUserId = null)
    {
        if (roles.Count == 0) return 0;

        string? targetCategory = null;
        if (businessUnitId.HasValue)
        {
            targetCategory = await _dbContext.BusinessUnits
                .AsNoTracking()
                .Where(b => b.Id == businessUnitId.Value)
                .Select(b => b.Category)
                .FirstOrDefaultAsync(cancellationToken);
        }

        var activeUsers = await _dbContext.Users
            .AsNoTracking()
            .Where(u => u.AccountStatus == AccountStatus.Active && !u.IsLocked)
            .ToListAsync(cancellationToken);

        var roleSet = roles.ToHashSet();
        var recipients = activeUsers
            .Where(u =>
            {
                if (excludeActorUserId.HasValue && u.Id == excludeActorUserId.Value) return false;
                if (!u.GetAllAssignedRoles().Any(r => roleSet.Contains(r))) return false;
                if (!businessUnitId.HasValue) return true;

                if (u.Scope == UserScope.Global) return true;
                if (u.Scope == UserScope.Category &&
                    !string.IsNullOrWhiteSpace(targetCategory) &&
                    string.Equals(u.AssignedCategory, targetCategory, StringComparison.OrdinalIgnoreCase))
                {
                    return true;
                }
                return u.GetAllBusinessUnitIds().Contains(businessUnitId.Value);
            })
            .Select(u => new { u.Id, u.Email })
            .ToList();

        if (recipients.Count == 0) return 0;

        var recipientIds = recipients.Select(r => r.Id).ToList();

        HashSet<Guid> alreadyNotifiedIds = new();
        if (!string.IsNullOrWhiteSpace(dedupeKey))
        {
            var existingIds = await _dbContext.Notifications
                .AsNoTracking()
                .Where(n => recipientIds.Contains(n.RecipientUserId) && n.DedupeKey == dedupeKey)
                .Select(n => n.RecipientUserId)
                .ToListAsync(cancellationToken);
            alreadyNotifiedIds = existingIds.ToHashSet();
        }

        var rawDeviceTokens = await _dbContext.UserDeviceTokens
            .AsNoTracking()
            .Where(t => recipientIds.Contains(t.UserId) && t.IsActive)
            .Select(t => new { t.UserId, t.Token })
            .ToListAsync(cancellationToken);

        var deviceTokensByUser = rawDeviceTokens
            .GroupBy(t => t.UserId)
            .ToDictionary(g => g.Key, g => g.Select(x => x.Token).ToList());

        var createdNotifications = new List<(Notification Entity, string? Email)>();

        foreach (var recipient in recipients)
        {
            if (alreadyNotifiedIds.Contains(recipient.Id)) continue;

            var entity = new Notification
            {
                RecipientUserId = recipient.Id,
                BusinessUnitId = businessUnitId,
                Type = type,
                Severity = severity,
                Title = title,
                Message = message,
                TargetModule = targetModule,
                TargetTab = targetTab,
                EntityId = entityId,
                DedupeKey = dedupeKey,
                CreatedAt = DateTime.UtcNow
            };

            await _dbContext.Notifications.AddAsync(entity, cancellationToken);
            createdNotifications.Add((entity, recipient.Email));
        }

        if (createdNotifications.Count == 0) return 0;

        await _dbContext.SaveChangesAsync(cancellationToken);

        foreach (var (entity, email) in createdNotifications)
        {
            var dto = ToDto(entity);
            _broadcaster.Publish(entity.RecipientUserId, dto);

            var tokens = deviceTokensByUser.TryGetValue(entity.RecipientUserId, out var list)
                ? (IReadOnlyList<string>)list
                : Array.Empty<string>();

            FireExternalDispatch(dto, email, tokens);
        }

        return createdNotifications.Count;
    }

    public async Task<NotificationDto?> NotifyUserAsync(
        Guid recipientUserId,
        Guid? businessUnitId,
        string type,
        NotificationSeverity severity,
        string title,
        string message,
        AppModule targetModule,
        string? targetTab = null,
        string? entityId = null,
        string? dedupeKey = null,
        CancellationToken cancellationToken = default)
    {
        if (!string.IsNullOrWhiteSpace(dedupeKey))
        {
            bool exists = await _dbContext.Notifications
                .AsNoTracking()
                .AnyAsync(n => n.RecipientUserId == recipientUserId && n.DedupeKey == dedupeKey, cancellationToken);
            if (exists) return null;
        }

        var entity = new Notification
        {
            RecipientUserId = recipientUserId,
            BusinessUnitId = businessUnitId,
            Type = type,
            Severity = severity,
            Title = title,
            Message = message,
            TargetModule = targetModule,
            TargetTab = targetTab,
            EntityId = entityId,
            DedupeKey = dedupeKey,
            CreatedAt = DateTime.UtcNow
        };

        await _dbContext.Notifications.AddAsync(entity, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        var dto = ToDto(entity);
        _broadcaster.Publish(recipientUserId, dto);

        var recipientEmail = await _dbContext.Users
            .AsNoTracking()
            .Where(u => u.Id == recipientUserId)
            .Select(u => u.Email)
            .FirstOrDefaultAsync(cancellationToken);

        var tokens = await _dbContext.UserDeviceTokens
            .AsNoTracking()
            .Where(t => t.UserId == recipientUserId && t.IsActive)
            .Select(t => t.Token)
            .ToListAsync(cancellationToken);

        FireExternalDispatch(dto, recipientEmail, tokens);

        return dto;
    }

    private void FireExternalDispatch(NotificationDto dto, string? email, IReadOnlyList<string> tokens)
    {
        _ = Task.Run(async () =>
        {
            try
            {
                await _externalDispatcher.DispatchAsync(dto, email, tokens, CancellationToken.None);
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Background external notification dispatch failed for {Type}", dto.Type);
            }
        });
    }

    private static NotificationDto ToDto(Notification n) => new(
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
    );
}
