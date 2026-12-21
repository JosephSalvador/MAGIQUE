using System.Collections.Concurrent;
using System.Threading.Channels;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Notifications;

namespace Magique.Infrastructure.Notifications;

/// <summary>
/// Thread-safe real-time in-process notification fan-out hub using System.Threading.Channels.
/// Powers Server-Sent Events (SSE) streams per authenticated user across multiple active tabs/devices.
/// </summary>
public class NotificationBroadcaster : INotificationBroadcaster
{
    private readonly ConcurrentDictionary<Guid, ConcurrentDictionary<Guid, Channel<NotificationDto>>> _subscribers = new();

    public (Guid ConnectionId, ChannelReader<NotificationDto> Reader) Subscribe(Guid userId)
    {
        var connectionId = Guid.NewGuid();
        var channel = Channel.CreateBounded<NotificationDto>(new BoundedChannelOptions(100)
        {
            FullMode = BoundedChannelFullMode.DropOldest,
            SingleReader = true,
            SingleWriter = false
        });

        var userConnections = _subscribers.GetOrAdd(userId, _ => new ConcurrentDictionary<Guid, Channel<NotificationDto>>());
        userConnections[connectionId] = channel;

        return (connectionId, channel.Reader);
    }

    public void Unsubscribe(Guid userId, Guid connectionId)
    {
        if (_subscribers.TryGetValue(userId, out var userConnections))
        {
            if (userConnections.TryRemove(connectionId, out var channel))
            {
                channel.Writer.TryComplete();
            }

            if (userConnections.IsEmpty)
            {
                _subscribers.TryRemove(userId, out _);
            }
        }
    }

    public void Publish(Guid userId, NotificationDto notification)
    {
        if (_subscribers.TryGetValue(userId, out var userConnections))
        {
            foreach (var channel in userConnections.Values)
            {
                channel.Writer.TryWrite(notification);
            }
        }
    }

    public void PublishToAll(NotificationDto notification)
    {
        foreach (var userConnections in _subscribers.Values)
        {
            foreach (var channel in userConnections.Values)
            {
                channel.Writer.TryWrite(notification);
            }
        }
    }
}
