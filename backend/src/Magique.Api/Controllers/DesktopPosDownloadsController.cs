using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Magique.Api.Controllers;

// Only public application releases are served here. Proof files use separate authenticated routes.
[ApiController]
[AllowAnonymous]
[Route("api/v1/desktop/pos")]
public sealed class DesktopPosDownloadsController(IWebHostEnvironment environment) : ControllerBase
{
    private string Root => Path.Combine(environment.WebRootPath ?? Path.Combine(AppContext.BaseDirectory, "wwwroot"),
        "uploads", "desktop-pos");

    [HttpGet("status")]
    public IActionResult Status() => Ok(new { product = "Magique Bar POS", channel = "production" });

    [HttpGet("manifest")]
    public IActionResult Manifest() => Send("manifest.json", "application/json", false);

    [HttpGet("bundle/{sha256}")]
    public IActionResult Bundle(string sha256)
    {
        if (!Regex.IsMatch(sha256, "^[a-f0-9]{64}$")) return NotFound();
        return Send(sha256 + ".zip", "application/zip", true);
    }

    [HttpGet("starter")]
    public IActionResult Starter() => Send("starter.zip", "application/zip", false, "Magique-Bar-Windows.zip");

    [HttpGet("setup")]
    public IActionResult Setup() => Send("setup.exe", "application/octet-stream", false, "Magique-Bar-Setup.exe");

    private IActionResult Send(string name, string contentType, bool immutable, string? downloadName = null)
    {
        var path = Path.Combine(Root, name);
        if (!System.IO.File.Exists(path)) return NotFound();
        Response.Headers.CacheControl = immutable ? "public, max-age=31536000, immutable" : "no-store";
        Response.Headers["X-Content-Type-Options"] = "nosniff";
        return PhysicalFile(path, contentType, downloadName, enableRangeProcessing: true);
    }
}
