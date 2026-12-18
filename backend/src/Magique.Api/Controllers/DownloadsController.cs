using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Releases;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Magique.Api.Controllers;

/// <summary>
/// Enterprise direct mobile app distribution endpoints (non-Play-Store sideload channel).
/// Serves environment-scoped APK release catalogs and binary streams from Cloudflare R2 or local release storage.
/// </summary>
[ApiController]
[Route("api/v1/downloads")]
[AllowAnonymous]
public class DownloadsController : ControllerBase
{
    private readonly IAppReleaseStorageService _releaseStorage;
    private readonly IHostEnvironment _environment;
    private readonly IConfiguration _configuration;

    private sealed record PosRelease(FileInfo File, string Version, string Hash, int MinSdk);

    private PosRelease? LocalPos()
    {
        if (!_environment.IsProduction()) return null;
        var dir = Path.Combine(_environment.ContentRootPath, "wwwroot", "uploads", "android-pos");
        var pointer = Path.Combine(dir, "current.txt");
        if (!System.IO.File.Exists(pointer)) return null;
        var fields = System.IO.File.ReadAllText(pointer).Trim().Split(' ');
        if (fields.Length != 3 || !System.Text.RegularExpressions.Regex.IsMatch(fields[0], "^[a-f0-9]{64}$")
            || !int.TryParse(fields[2], out var sdk)) return null;
        var file = new FileInfo(Path.Combine(dir, fields[0] + ".apk"));
        return file.Exists ? new PosRelease(file, fields[1], fields[0], sdk) : null;
    }

    public DownloadsController(
        IAppReleaseStorageService releaseStorage,
        IHostEnvironment environment,
        IConfiguration configuration)
    {
        _releaseStorage = releaseStorage;
        _environment = environment;
        _configuration = configuration;
    }

    /// <summary>
    /// Returns the downloadable mobile apps catalog for the active deployment environment (Staging vs Production).
    /// </summary>
    [HttpGet("apps")]
    [ProducesResponseType(typeof(AppReleasesCatalogDto), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetAppsCatalog(CancellationToken cancellationToken)
    {
        var channel = AppReleaseCatalog.ResolveChannel(_environment.EnvironmentName);
        var manifest = await _releaseStorage.TryGetManifestAsync(channel, cancellationToken);
        var apiBaseUrl = $"{Request.Scheme}://{Request.Host}";
        var publicMediaBaseUrl = _configuration["Storage:R2:PublicBaseUrl"];

        var catalog = AppReleaseCatalog.BuildCatalog(
            environmentName: _environment.EnvironmentName,
            apiBaseUrl: apiBaseUrl,
            manifest: manifest,
            publicMediaBaseUrl: publicMediaBaseUrl);

        if (LocalPos() is { } release)
        {
            var apps = catalog.Apps.Select(a => a.AppId == "magique-pos" ? a with
            {
                Version = release.Version, Available = true, SizeBytes = release.File.Length,
                Sha256 = release.Hash, UpdatedAtUtc = release.File.LastWriteTimeUtc,
                MinAndroidSdk = release.MinSdk,
                DownloadUrl = "https://api.magiquegroup.com/api/v1/downloads/apk/magique-pos",
                WebUrl = "https://app.magiquegroup.com"
            } : a).ToList();
            catalog = catalog with { Apps = apps, UpdatedAtUtc = release.File.LastWriteTimeUtc };
        }
        Response.Headers.CacheControl = "no-store";
        return Ok(catalog);
    }

    /// <summary>
    /// Streams the signed Android APK binary directly from R2 object storage with Android package MIME headers.
    /// </summary>
    [HttpGet("apk/{appId}")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> DownloadApk(string appId, CancellationToken cancellationToken)
    {
        if (!AppReleaseCatalog.IsSupportedAppId(appId, out var normalizedAppId))
        {
            return BadRequest(new
            {
                message = "Unsupported application identifier.",
                supportedAppIds = new[] { "magique-pos", "magique-ops", "magique-client" }
            });
        }

        var channel = AppReleaseCatalog.ResolveChannel(_environment.EnvironmentName);
        if (normalizedAppId == "magique-pos" && LocalPos() is { } release)
        {
            Response.Headers.CacheControl = "no-store";
            return PhysicalFile(release.File.FullName, "application/vnd.android.package-archive",
                "Magique-POS.apk", enableRangeProcessing: true);
        }
        var binary = await _releaseStorage.TryOpenApkStreamAsync(channel, normalizedAppId, cancellationToken);
        if (binary is null)
        {
            return NotFound(new
            {
                message = $"APK binary for '{normalizedAppId}' has not been published to the '{channel}' release channel yet.",
                appId = normalizedAppId,
                channel
            });
        }

        Response.RegisterForDisposeAsync(binary);
        if (binary.ContentLength.HasValue && binary.ContentLength.Value > 0)
        {
            Response.ContentLength = binary.ContentLength.Value;
        }
        Response.Headers.CacheControl = "no-store, max-age=0";

        return File(binary.Content, binary.ContentType, binary.FileName);
    }
}
