using System.Security.Claims;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/v1/printer-tests")]
public class PrinterTestsController(IMagiqueDbContext db) : ControllerBase
{
    private Guid ActorId() => Guid.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier)
        ?? User.FindFirstValue("sub"), out var id) ? id : Guid.Empty;

    private async Task<bool> CanAccess(Guid businessUnitId)
    {
        var actor = await db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == ActorId());
        return actor != null && (actor.Scope == UserScope.Global ||
            actor.Role is UserRole.SystemAdministrator or UserRole.ManagingDirector ||
            actor.GetAllBusinessUnitIds().Contains(businessUnitId));
    }

    [HttpPost("devices/{deviceId:guid}")]
    [HasPermission(Permissions.HardwareRegistryManage)]
    public async Task<IActionResult> RequestTest(Guid deviceId)
    {
        var device = await db.HardwareDevices.AsNoTracking().SingleOrDefaultAsync(d => d.Id == deviceId && !d.IsDeleted && d.IsActive);
        if (device == null) return NotFound();
        if (!await CanAccess(device.BusinessUnitId)) return Forbid();
        if (device.DeviceType is not (HardwareDeviceType.ReceiptPrinter or HardwareDeviceType.LabelPrinter))
            return BadRequest(new { message = "Select a receipt or label printer." });
        var job = new SystemSetting {
            BusinessUnitId = device.BusinessUnitId, Category = "PrinterTest",
            Key = Guid.NewGuid().ToString(), Value = device.Id.ToString(),
            DataType = "Pending", UpdatedByUserId = ActorId(), UpdatedAt = DateTime.UtcNow
        };
        db.SystemSettings.Add(job);
        await db.SaveChangesAsync();
        return Ok(new { id = job.Key, status = job.DataType });
    }

    [HttpGet("{id:guid}")]
    [HasPermission(Permissions.HardwareRegistryManage)]
    public async Task<IActionResult> Status(Guid id)
    {
        var job = await db.SystemSettings.AsNoTracking().SingleOrDefaultAsync(s =>
            s.Category == "PrinterTest" && s.Key == id.ToString());
        if (job?.BusinessUnitId == null) return NotFound();
        if (!await CanAccess(job.BusinessUnitId.Value)) return Forbid();
        var status = job.DataType;
        if ((status == "Pending" || status == "Printing") && job.UpdatedAt < DateTime.UtcNow.AddSeconds(-60))
            status = "TimedOut";
        return Ok(new { id, status });
    }

    [HttpPost("devices/{deviceId:guid}/claim")]
    [HasPermission(Permissions.HardwareBindLocal)]
    public async Task<IActionResult> Claim(Guid deviceId)
    {
        var device = await db.HardwareDevices.AsNoTracking().SingleOrDefaultAsync(d => d.Id == deviceId && !d.IsDeleted && d.IsActive);
        if (device == null) return NotFound();
        if (!await CanAccess(device.BusinessUnitId)) return Forbid();
        var cutoff = DateTime.UtcNow.AddSeconds(-60);
        var job = await db.SystemSettings.AsNoTracking().Where(s => s.Category == "PrinterTest" &&
            s.BusinessUnitId == device.BusinessUnitId && s.Value == deviceId.ToString() &&
            s.DataType == "Pending" && s.UpdatedAt >= cutoff).OrderBy(s => s.UpdatedAt).FirstOrDefaultAsync();
        if (job == null) return NoContent();
        var claimed = await db.SystemSettings.Where(s => s.Id == job.Id && s.DataType == "Pending")
            .ExecuteUpdateAsync(set => set.SetProperty(s => s.DataType, "Printing")
                .SetProperty(s => s.UpdatedByUserId, ActorId()).SetProperty(s => s.UpdatedAt, DateTime.UtcNow));
        if (claimed == 0) return NoContent();
        return Ok(new { id = job.Key, device.DeviceType, device.ConnectionType, device.ConnectionTarget, device.Port,
            device.Protocol, device.PaperWidthMm, device.AutoCut, device.Name });
    }

    [HttpGet("devices/{deviceId:guid}/configuration")]
    [HasPermission(Permissions.HardwareBindLocal)]
    public async Task<IActionResult> Configuration(Guid deviceId)
    {
        var device = await db.HardwareDevices.AsNoTracking().SingleOrDefaultAsync(d =>
            d.Id == deviceId && !d.IsDeleted && d.IsActive);
        if (device == null) return NotFound();
        if (!await CanAccess(device.BusinessUnitId)) return Forbid();
        return Ok(new { device.DeviceType, device.ConnectionType, device.ConnectionTarget, device.Port,
            device.Protocol, device.PaperWidthMm, device.LabelHeightMm, device.AutoCut,
            device.OpenCashDrawerOnCash });
    }

    [HttpPost("{id:guid}/result")]
    [HasPermission(Permissions.HardwareBindLocal)]
    public async Task<IActionResult> Result(Guid id, [FromBody] PrinterTestResult request)
    {
        var job = await db.SystemSettings.SingleOrDefaultAsync(s => s.Category == "PrinterTest" &&
            s.Key == id.ToString() && s.DataType == "Printing" && s.UpdatedByUserId == ActorId());
        if (job?.BusinessUnitId == null) return NotFound();
        if (!await CanAccess(job.BusinessUnitId.Value)) return Forbid();
        job.DataType = request.Success ? "Succeeded" : "Failed";
        job.UpdatedAt = DateTime.UtcNow;
        if (Guid.TryParse(job.Value, out var deviceId))
        {
            var device = await db.HardwareDevices.SingleOrDefaultAsync(d => d.Id == deviceId && !d.IsDeleted);
            if (device != null)
            {
                device.LastTestedAt = DateTime.UtcNow;
                var message = (request.Message ?? "Print test").Trim();
                device.LastTestStatus = (request.Success ? "OK: " : "FAIL: ") + message[..Math.Min(message.Length, 290)];
            }
        }
        await db.SaveChangesAsync();
        return Ok(new { status = job.DataType });
    }
}

public record PrinterTestResult(bool Success, string? Message);
