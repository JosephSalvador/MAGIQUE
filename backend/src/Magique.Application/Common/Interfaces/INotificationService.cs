using System.Threading.Channels;
using Magique.Application.Features.Notifications;
using Magique.Domain.Enums;

namespace Magique.Application.Common.Interfaces;

public interface INotificationService
{
    Task<int> NotifyRolesAsync(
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
        Guid? excludeActorUserId = null);

    Task<NotificationDto?> NotifyUserAsync(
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
        CancellationToken cancellationToken = default);
}

public interface INotificationBroadcaster
{
    (Guid ConnectionId, ChannelReader<NotificationDto> Reader) Subscribe(Guid userId);
    void Unsubscribe(Guid userId, Guid connectionId);
    void Publish(Guid userId, NotificationDto notification);
    void PublishToAll(NotificationDto notification);
}

public interface IExternalNotificationDispatcher
{
    Task DispatchAsync(
        NotificationDto notification,
        string? recipientEmail,
        IReadOnlyList<string> deviceTokens,
        CancellationToken cancellationToken = default);
}
