using Magique.Application.Features.Bar;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Domain.Constants;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    [HttpPost("stock-emergency/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> SetStockEmergency(Guid unit, [FromBody] StockEmergencyRequest request, CancellationToken ct)
    {
        await ConfirmAsync(unit, request.Pin, request.Enabled ? "BAR_STOCK_EMERGENCY_ON" : "BAR_STOCK_EMERGENCY_OFF", unit,
            UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.GroupBarManager,
            UserRole.ManagingDirector, UserRole.ExecutiveOwner, UserRole.SystemAdministrator);
        var setting = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == BarStockPolicy.Key, ct);
        if (setting == null)
        {
            setting = new SystemSetting { BusinessUnitId = unit, Key = BarStockPolicy.Key, Category = "Bar", DataType = "String" };
            _db.SystemSettings.Add(setting);
        }
        DateTime? until = request.Enabled ? DateTime.UtcNow.AddMinutes(30) : null;
        setting.Value = until?.ToString("O") ?? "";
        setting.UpdatedByUserId = GetCurrentUserId();
        setting.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);
        return Ok(new { stockOverrideUntilUtc = until });
    }
}
public record StockEmergencyRequest(bool Enabled, string Pin);
