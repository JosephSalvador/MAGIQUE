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
