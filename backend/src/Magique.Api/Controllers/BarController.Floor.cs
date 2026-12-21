using Microsoft.AspNetCore.Mvc;
using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;
using Magique.Domain.Entities;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using System.Security.Cryptography;
using System.Text;

namespace Magique.Api.Controllers;
public partial class BarController
{
    public record FloorRelease(string TerminalCode, long Revision, Guid[] TableIds);
    public record FloorDeviceBinding(string DeviceId, string VerifierKey, string TerminalCode);
    public record FloorDeviceRelease(string DeviceId, string VerifierKey, long Revision, Guid[] TableIds);

    private async Task<bool> PreparedFloorDevice(Guid unit, string device, string verifier, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(device) || device.Length > 80 || string.IsNullOrWhiteSpace(verifier)) return false;
        byte[] key;
        try { key = Convert.FromBase64String(verifier); } catch (FormatException) { return false; }
        if (key.Length != 32) return false;
        var fingerprint = Convert.ToHexString(SHA256.HashData(key));
        CryptographicOperations.ZeroMemory(key);
        var stored = await _db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.Key == "offline-terminal-" + device)
            .Select(s => s.Value).SingleOrDefaultAsync(ct);
        return stored != null && CryptographicOperations.FixedTimeEquals(Encoding.UTF8.GetBytes(stored), Encoding.UTF8.GetBytes(fingerprint));
    }

    [HttpPost("floor/{unit:guid}/bind-device")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> BindFloorDevice(Guid unit, FloorDeviceBinding input, CancellationToken ct)
    {
        await ScopeAsync(unit);
        if (!await PreparedFloorDevice(unit, input.DeviceId, input.VerifierKey, ct)) return Unauthorized();
        if (!await _db.PosTerminals.AnyAsync(t => t.BusinessUnitId == unit && t.TerminalCode == input.TerminalCode && t.IsActive && t.IsPaired, ct)) return NotFound();
        var settingKey = "bar.floor.device." + input.DeviceId;
        var setting = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == settingKey, ct);
        if (setting == null) { setting = new SystemSetting { BusinessUnitId = unit, Key = settingKey, Category = "BarFloorDevice" }; _db.SystemSettings.Add(setting); }
        setting.Value = input.TerminalCode;
        setting.UpdatedByUserId = GetCurrentUserId();
        await _db.SaveChangesAsync(ct);
        return Ok(new { success = true });
    }

    // A prepared device can finish its own durable handover while its staff login screen is open.
    [HttpPost("floor/{unit:guid}/device-release")]
    [AllowAnonymous]
    [EnableRateLimiting("OfflineJournalRateLimit")]
    public async Task<IActionResult> ReleaseFloorDevice(Guid unit, FloorDeviceRelease input, CancellationToken ct)
    {
        if (input.TableIds == null || input.TableIds.Length is < 1 or > 10000) return BadRequest();
        if (!await PreparedFloorDevice(unit, input.DeviceId, input.VerifierKey, ct)) return Unauthorized();
        var code = await _db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.Key == "bar.floor.device." + input.DeviceId)
            .Select(s => s.Value).SingleOrDefaultAsync(ct);
        if (code == null || !await _db.PosTerminals.AnyAsync(t => t.BusinessUnitId == unit && t.TerminalCode == code && t.IsActive && t.IsPaired, ct)) return Unauthorized();
        var plan = await FloorPlan.UpdateAsync(_db, unit, null, code, input.Revision, input.TableIds, ct);
        return Ok(plan);
    }
    [HttpPost("floor/{unit:guid}/release")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> ReleaseTerminalTables(Guid unit, FloorRelease request, CancellationToken ct)
    {
        await ScopeAsync(unit);
        if (request.TableIds.Length > 10000) return BadRequest();
        var plan = await FloorPlan.UpdateAsync(_db, unit, null, request.TerminalCode, request.Revision, request.TableIds, ct);
        return Ok(plan);
    }
}
