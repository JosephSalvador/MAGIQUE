using Magique.Domain.Constants;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Magique.Infrastructure.Security.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Magique.Api.Controllers;

public partial class BarController
{
    [HttpGet("kitchen-batches/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> KitchenBatches(Guid unit, CancellationToken ct)
    {
        await Staff(unit);
        var batches = await _db.KitchenBatches.AsNoTracking().Where(b => b.BusinessUnitId == unit)
            .OrderByDescending(b => b.CreatedAt).Take(200).ToListAsync(ct);
        var balances = await _db.KitchenBatches.AsNoTracking().Where(b => b.BusinessUnitId == unit)
            .GroupBy(b => b.BarProductId).Select(g => new { productId = g.Key, remaining = g.Sum(b => b.RemainingPortions) }).ToListAsync(ct);
        return Ok(new { batches, balances });
    }

    [HttpPost("kitchen-batches/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> CreateKitchenBatch(Guid unit, [FromBody] KitchenBatchRequest input, CancellationToken ct)
    {
        await ConfirmAsync(unit, input.Pin, "KITCHEN_BATCH_CREATED", input.ProductId,
            UserRole.KitchenChef, UserRole.MainStoreManager, UserRole.BarOperationsManager,
            UserRole.BarSupervisor, UserRole.ManagingDirector, UserRole.ExecutiveOwner,
            UserRole.DirectorOfOperations, UserRole.GroupBarManager);
        if (input.InputQuantity <= 0 || input.Portions <= 0 || string.IsNullOrWhiteSpace(input.Unit) || input.Unit.Trim().Length > 32)
            return BadRequest(new { error = "Enter a positive input quantity, unit and portion count." });
        var product = await _db.BarProducts.AsNoTracking().SingleOrDefaultAsync(p => p.Id == input.ProductId && p.BusinessUnitId == unit && p.IsActive, ct);
        if (product == null || !(product.UnitType.Equals("PLATE", StringComparison.OrdinalIgnoreCase) || product.Category.Equals("Food", StringComparison.OrdinalIgnoreCase) ||
            product.Category.Equals("Chipsi", StringComparison.OrdinalIgnoreCase) || product.Category.Equals("Kitchen", StringComparison.OrdinalIgnoreCase)))
            return BadRequest(new { error = "Select an active kitchen menu product in this venue." });
        var batch = new KitchenBatch { BusinessUnitId = unit, BarProductId = product.Id, InputQuantity = input.InputQuantity,
            InputUnit = input.Unit.Trim(), ProducedPortions = input.Portions, RemainingPortions = input.Portions, CreatedBy = GetCurrentUserId() };
        _db.KitchenBatches.Add(batch);
        await _db.SaveChangesAsync(ct);
        return Ok(batch);
    }
}

public record KitchenBatchRequest(Guid ProductId, decimal InputQuantity, string Unit, int Portions, string Pin);
