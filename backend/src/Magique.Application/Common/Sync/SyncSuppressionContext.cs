namespace Magique.Application.Common.Sync;

/// <summary>
/// Prevents sync loops by suppressing outbox emission on the current async flow
/// whenever changes are being applied from a remote sync peer.
/// </summary>
public static class SyncSuppressionContext
{
    private static readonly AsyncLocal<string?> CurrentSourceNode = new();

    public static bool IsApplyingRemoteEvent => CurrentSourceNode.Value != null;
    public static string? SourceNodeId => CurrentSourceNode.Value;

    public static IDisposable Enter(string sourceNodeId)
    {
        var previous = CurrentSourceNode.Value;
        CurrentSourceNode.Value = string.IsNullOrWhiteSpace(sourceNodeId) ? "remote" : sourceNodeId;
        return new Scope(previous);
    }

    private sealed class Scope(string? previous) : IDisposable
    {
        private bool _disposed;

        public void Dispose()
        {
            if (_disposed) return;
            _disposed = true;
            CurrentSourceNode.Value = previous;
        }
    }
}
