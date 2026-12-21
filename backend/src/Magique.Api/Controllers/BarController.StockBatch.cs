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
    public record StockIssueLine(Guid ProductId, int Units);
    public record StockIssueBatch(Guid RequestId, Guid StationId, StockIssueLine[] Lines, string? Pin);
    [HttpPost("stock-issue/batch")]
    [HasPermission(Permissions.BarGrnManage)]
    public async Task<IActionResult> IssueStockBatch([FromBody] StockIssueBatch input, CancellationToken ct)
    {
        if (input.RequestId == Guid.Empty || input.Lines == null || input.Lines.Length is < 1 or > 500 ||
            input.Lines.Any(l => l.Units <= 0) || input.Lines.Select(l => l.ProductId).Distinct().Count() != input.Lines.Length)
            return BadRequest(new { error = "Check selected products and quantities." });
        var station = await _db.BarStations.AsNoTracking().SingleOrDefaultAsync(s => s.Id == input.StationId, ct);
        if (station == null) return NotFound();
        await ScopeAsync(station.BusinessUnitId);
        await using var tx = await ((DbContext)_db).Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable, ct);
        string key = "bar.stock-issue." + input.RequestId;
        var existing = await _db.SystemSettings.AsNoTracking().SingleOrDefaultAsync(s =>
            s.BusinessUnitId == station.BusinessUnitId && s.Key == key, ct);
        if (existing != null) return Ok(new { success = true, reference = input.RequestId });
        var ids = input.Lines.Select(l => l.ProductId).ToArray();
        var unitId = station.BusinessUnitId;
        var products = await _db.BarProducts.Where(p => p.BusinessUnitId == unitId && p.IsActive).ToListAsync(ct);
        products = products.Where(p => ids.Contains(p.Id)).ToList();
        if (products.Count != ids.Length || input.Lines.Any(l => products.Single(p => p.Id == l.ProductId).MainStoreUnits < l.Units))
            return Conflict(new { error = "Insufficient main store stock. Refresh quantities." });
        foreach (var line in input.Lines)
        {
            var product = products.Single(p => p.Id == line.ProductId);
            if (product.Category == BarStockPolicy.SourceCategory || product.TrackingMode == BarProductTrackingMode.PortionOrService)
            {
                if (station.StationType is not (BarStationType.Kitchen or BarStationType.Chipsi))
                    return BadRequest(new { error = "Choose a kitchen destination for kitchen stock." });
                product.DispatchFromMainStore(line.Units);
                _db.KitchenBatches.Add(new KitchenBatch { BusinessUnitId = station.BusinessUnitId,
                    BarProductId = product.Id, InputQuantity = line.Units, InputUnit = product.UnitType,
                    ProducedPortions = line.Units, RemainingPortions = line.Units, CreatedBy = GetCurrentUserId() });
                _db.BarStockMovements.Add(new BarStockMovement { BusinessUnitId = station.BusinessUnitId,
                    BarProductId = product.Id, MovementType = BarStockMovementType.TransferToFrontBar,
                    DeltaMainStoreUnits = -line.Units, BalanceMainStoreAfter = product.MainStoreUnits,
                    PerformedByUserId = GetCurrentUserId(), ReferenceCode = input.RequestId.ToString(),
                    Notes = "Batch issue to " + station.Name });
                continue;
            }
            var transfer = await _mediator.Send(new CreateBarRestockCommand(input.StationId, line.ProductId,
                line.Units, "Batch " + input.RequestId, GetCurrentUserId()), ct);
            await _mediator.Send(new FulfillBarRestockCommand(transfer.Id, line.Units, 0, input.Pin, GetCurrentUserId()), ct);
        }
        _db.SystemSettings.Add(new SystemSetting { BusinessUnitId = station.BusinessUnitId, Category = "BarStockIssue",
            Key = key, Value = JsonSerializer.Serialize(new { input.StationId, input.Lines }), UpdatedByUserId = GetCurrentUserId() });
        await _db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return Ok(new { success = true, reference = input.RequestId });
    }
}
