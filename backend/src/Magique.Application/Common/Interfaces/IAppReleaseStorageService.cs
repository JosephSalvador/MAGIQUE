namespace Magique.Application.Common.Interfaces;

/// <summary>
/// Metadata entry describing a downloadable mobile binary from release storage.
/// </summary>
public sealed record AppReleaseManifestItem(
    string AppId,
    string Name,
    string PackageId,
    string Version,
    long? SizeBytes,
    string? Sha256,
    DateTime? UpdatedAtUtc,
    string[]? Roles,
    int? MinAndroidSdk,
    string? WebUrl);

/// <summary>
/// Environment-scoped release manifest document stored in R2 or local releases folder.
/// </summary>
public sealed record AppReleaseManifestDocument(
    string Environment,
    string Channel,
    DateTime? UpdatedAtUtc,
    IReadOnlyList<AppReleaseManifestItem> Apps);

/// <summary>
/// Opened stream wrapper for streaming a release APK to an HTTP client.
/// </summary>
public sealed class AppBinaryStreamResult : IDisposable, IAsyncDisposable
{
    public AppBinaryStreamResult(
        Stream content,
        long? contentLength,
        string fileName,
        string contentType = "application/vnd.android.package-archive",
        IDisposable? ownerResource = null)
    {
        Content = content;
        ContentLength = contentLength;
        FileName = fileName;
        ContentType = contentType;
        _ownerResource = ownerResource;
    }

    private readonly IDisposable? _ownerResource;

    public Stream Content { get; }
    public long? ContentLength { get; }
    public string FileName { get; }
    public string ContentType { get; }

    public void Dispose()
    {
        Content.Dispose();
        _ownerResource?.Dispose();
    }

    public async ValueTask DisposeAsync()
    {
        await Content.DisposeAsync();
        if (_ownerResource is IAsyncDisposable asyncOwner)
        {
            await asyncOwner.DisposeAsync();
        }
        else
        {
            _ownerResource?.Dispose();
        }
    }
}

/// <summary>
/// Reads environment-scoped mobile release manifests and APK binaries from object or local storage.
/// </summary>
public interface IAppReleaseStorageService
{
    Task<AppReleaseManifestDocument?> TryGetManifestAsync(
        string channel,
        CancellationToken cancellationToken = default);

    Task<AppBinaryStreamResult?> TryOpenApkStreamAsync(
        string channel,
        string appId,
        CancellationToken cancellationToken = default);
}
