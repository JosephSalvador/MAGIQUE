using System.Text.Json;
using Magique.Application.Features.Bar;
using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    [HttpPost("measured-stock/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> MeasuredStock(Guid unit, [FromBody] MeasuredStockRequest input, CancellationToken ct)
    {
        var actor = await Staff(unit);
        var roles = actor.GetAllAssignedRoles();
        if (!roles.Any(r => r is UserRole.MainStoreManager or UserRole.BarOperationsManager or UserRole.BarSupervisor
            or UserRole.KitchenChef or UserRole.BarCashier or UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator))
            return Forbid();
        if (input.Action == "service")
        {
            var menu = await _db.BarProducts.SingleOrDefaultAsync(p => p.Id == input.MenuId && p.BusinessUnitId == unit &&
                p.IsActive && p.TrackingMode == BarProductTrackingMode.PortionOrService, ct);
            if (menu == null) return BadRequest(new { error = "Select a portion or service item." });
            if (menu.UnitType != "SERVICE")
            {
                await ConfirmAsync(unit, input.Pin, "BAR_SERVICE_CONFIG", menu.Id,
                    UserRole.MainStoreManager, UserRole.BarOperationsManager, UserRole.BarSupervisor,
                    UserRole.ExecutiveOwner, UserRole.ManagingDirector, UserRole.SystemAdministrator);
                if (await _db.KitchenBatches.AnyAsync(b => b.BusinessUnitId == unit && b.BarProductId == menu.Id, ct))
                    return BadRequest(new { error = "Items with tracked stock cannot be converted to services." });
                if (await BarStockPolicy.LinkAsync(_db, unit, menu.Id, ct) != null)
                    return BadRequest(new { error = "Linked stock items cannot be converted to services." });
                menu.UnitType = "SERVICE";
            }
            var key = "bar.service.available." + menu.Id;
            var setting = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == key, ct);
            if (setting == null) { setting = new SystemSetting { BusinessUnitId = unit, Key = key, Category = "Bar" }; _db.SystemSettings.Add(setting); }
            setting.Value = input.Quantity > 0 ? "true" : "false";
            setting.UpdatedByUserId = actor.Id;
            setting.UpdatedAt = DateTime.UtcNow;
            await _db.SaveChangesAsync(ct);
            return Ok();
        }
        if (input.Action == "create" || input.Action == "link")
        {
            await ConfirmAsync(unit, input.Pin, "BAR_MEASURED_STOCK_CONFIG", unit,
                UserRole.MainStoreManager, UserRole.BarOperationsManager, UserRole.BarSupervisor,
                UserRole.ExecutiveOwner, UserRole.ManagingDirector, UserRole.SystemAdministrator);
        }
        if (input.Action == "create")
        {
            var measure = input.Measure?.ToUpperInvariant();
            if (measure is not ("KG" or "L" or "PCS" or "QUARTER") || string.IsNullOrWhiteSpace(input.Name) || input.Name.Trim().Length > 180)
                return BadRequest(new { error = "Enter a name and valid measure." });
            var product = new BarProduct { BusinessUnitId = unit, Name = input.Name.Trim(),
                Code = "RAW-" + Guid.NewGuid().ToString("N"), Category = BarStockPolicy.SourceCategory,
                UnitType = measure == "KG" ? "G" : measure == "L" ? "ML" : measure == "QUARTER" ? "QTR" : "PCS",
                UnitsPerCrate = measure == "PCS" ? 1 : measure == "QUARTER" ? 4 : 1000, TrackingMode = BarProductTrackingMode.CrateAndUnit,
                AllowWholeBottleSale = false, RequiresEmptyBottleReturn = false };
            _db.BarProducts.Add(product);
            await _db.SaveChangesAsync(ct);
            return Ok(new { product.Id });
        }
        var source = await _db.BarProducts.SingleOrDefaultAsync(p => p.Id == input.SourceId &&
            p.BusinessUnitId == unit && p.IsActive && p.Category == BarStockPolicy.SourceCategory, ct);
        if (source == null) return BadRequest(new { error = "Select a stock material." });
        if (input.Action == "link")
        {
            var menu = await _db.BarProducts.SingleOrDefaultAsync(p => p.Id == input.MenuId && p.BusinessUnitId == unit && p.IsActive, ct);
            if (menu == null || menu.Id == source.Id || menu.TrackingMode != BarProductTrackingMode.PortionOrService ||
                input.UnitsPerSale <= 0) return BadRequest(new { error = "Select a portion menu item and a positive base quantity." });
            var key = "bar.kitchen.link." + menu.Id;
            var setting = await _db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == key, ct);
            if (setting == null) { setting = new SystemSetting { BusinessUnitId = unit, Key = key, Category = "Bar" }; _db.SystemSettings.Add(setting); }
            setting.Value = JsonSerializer.Serialize(new BarStockPolicy.SourceLink(source.Id, input.UnitsPerSale));
            setting.UpdatedAt = DateTime.UtcNow;
            setting.UpdatedByUserId = actor.Id;
            await _db.SaveChangesAsync(ct);
            return Ok();
        }
        if (input.Action is not ("receive" or "issue")) return BadRequest();
        decimal units = input.Quantity * source.UnitsPerCrate;
        if (units <= 0 || units != decimal.Truncate(units) || units > int.MaxValue)
            return BadRequest(new { error = "Quantity must be positive and use at most three decimals." });
        int count = (int)units;
        if (input.Action == "receive")
        {
            if (!roles.Any(r => r is UserRole.MainStoreManager or UserRole.BarOperationsManager or UserRole.BarSupervisor
                or UserRole.ExecutiveOwner or UserRole.ManagingDirector or UserRole.SystemAdministrator)) return Forbid();
            if (input.Cost <= 0) return BadRequest(new { error = "Enter purchase cost for the received quantity." });
            source.ReceiveStockToMainStore(count);
            source.CostPriceTzs = Math.Round(input.Cost / count, 4);
        }
        else
        {
            source.DispatchFromMainStore(count);
            _db.KitchenBatches.Add(new KitchenBatch { BusinessUnitId = unit, BarProductId = source.Id,
                InputQuantity = input.Quantity, InputUnit = source.UnitType == "G" ? "kg" : source.UnitType == "ML" ? "L" : "pcs",
                ProducedPortions = count, RemainingPortions = count, CreatedBy = actor.Id });
        }
        _db.BarStockMovements.Add(new BarStockMovement { BusinessUnitId = unit, BarProductId = source.Id,
            MovementType = input.Action == "receive" ? BarStockMovementType.PurchaseReceive : BarStockMovementType.TransferToFrontBar,
            DeltaMainStoreUnits = input.Action == "receive" ? count : -count,
            BalanceMainStoreAfter = source.MainStoreUnits, UnitCostTzs = source.CostPriceTzs,
            PerformedByUserId = actor.Id, Notes = input.Action == "receive" ? "Measured stock received" : "Measured stock issued to kitchen" });
        await _db.SaveChangesAsync(ct);
        return Ok();
    }
}
public record MeasuredStockRequest(string Action, Guid? SourceId = null, Guid? MenuId = null,
    string? Name = null, string? Measure = null, decimal Quantity = 0, decimal Cost = 0,
    int UnitsPerSale = 0, string? Pin = null);
