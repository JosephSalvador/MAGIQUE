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

    private sealed record OfficePosManifest(
        string Version,
        string FileName,
        string Sha256,
        string? ReleaseNotes,
        DateTime? UpdatedAtUtc);

    private (FileInfo File, OfficePosManifest Manifest)? LoadVerifiedOfficePosRelease()
    {
        var dir = Path.Combine(_environment.ContentRootPath, "wwwroot", "uploads", "office-pos");
        var manifestPath = Path.Combine(dir, "latest.json");
        if (!System.IO.File.Exists(manifestPath)) return null;

        OfficePosManifest? manifest;
        try
        {
            var json = System.IO.File.ReadAllText(manifestPath);
            manifest = System.Text.Json.JsonSerializer.Deserialize<OfficePosManifest>(
                json,
                new System.Text.Json.JsonSerializerOptions { PropertyNameCaseInsensitive = true });
        }
        catch
        {
            return null;
        }

        if (manifest is null ||
            string.IsNullOrWhiteSpace(manifest.Version) ||
            string.IsNullOrWhiteSpace(manifest.FileName) ||
            string.IsNullOrWhiteSpace(manifest.Sha256))
        {
            return null;
        }

        // Strict path-traversal protection: single basename ending in .exe only.
        var fileName = manifest.FileName.Trim();
        if (fileName.Contains('/') || fileName.Contains('\\') || fileName.Contains("..") ||
            !fileName.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) ||
            !string.Equals(Path.GetFileName(fileName), fileName, StringComparison.Ordinal))
        {
            return null;
        }

        if (!System.Text.RegularExpressions.Regex.IsMatch(manifest.Sha256.Trim(), "^[a-fA-F0-9]{64}$"))
        {
            return null;
        }

        var fullDir = Path.GetFullPath(dir);
        var fullPath = Path.GetFullPath(Path.Combine(fullDir, fileName));
        if (!fullPath.StartsWith(fullDir + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }

        var file = new FileInfo(fullPath);
        if (!file.Exists || file.Length <= 0) return null;

        return (file, manifest with { FileName = fileName, Sha256 = manifest.Sha256.Trim().ToLowerInvariant() });
    }

    /// <summary>
    /// Returns the latest Windows Office POS installer staged on this server for zero-internet LAN auto-updates.
    /// </summary>
    [HttpGet("office-pos/latest")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    public IActionResult GetOfficePosLatest()
    {
        Response.Headers.CacheControl = "no-store";
        if (LoadVerifiedOfficePosRelease() is not { } release)
        {
            return Ok(new
            {
                available = false,
                appId = "magique-pos-office"
            });
        }

        return Ok(new
        {
            available = true,
            appId = "magique-pos-office",
            version = release.Manifest.Version.Trim(),
            fileName = release.Manifest.FileName,
            sizeBytes = release.File.Length,
            sha256 = release.Manifest.Sha256,
            downloadUrl = "/api/v1/downloads/office-pos/installer",
            releaseNotes = release.Manifest.ReleaseNotes,
            updatedAtUtc = release.Manifest.UpdatedAtUtc ?? release.File.LastWriteTimeUtc
        });
    }

    /// <summary>
    /// Streams the staged Windows Office POS setup executable over the local LAN with range support.
    /// </summary>
    [HttpGet("office-pos/installer")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public IActionResult DownloadOfficePosInstaller()
    {
        if (LoadVerifiedOfficePosRelease() is not { } release)
        {
            return NotFound(new { error = "No Windows Office POS installer is staged on this server yet." });
        }

        Response.Headers.CacheControl = "no-store";
        return PhysicalFile(
            release.File.FullName,
            "application/octet-stream",
            release.Manifest.FileName,
            enableRangeProcessing: true);
    }
}
