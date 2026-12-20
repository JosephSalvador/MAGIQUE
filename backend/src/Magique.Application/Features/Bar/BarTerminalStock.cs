using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Bar;

public static class BarTerminalStock
{
    public static async Task ConsumeAsync(IMagiqueDbContext db, Guid unit, string device,
        BarOrderItem item, string orderNumber, Guid actor, CancellationToken ct)
    {
        if (item.OfflineStockDeducted) return;
        var needs = await NeedsAsync(db, item, ct);
        foreach (var need in needs.GroupBy(n => n.Product).Select(g => (Product: g.Key, Units: g.Sum(n => n.Units))))
        {
            var allocations = await db.BarTerminalStockAllocations.Where(a => a.BusinessUnitId == unit &&
                a.DeviceId == device && a.BarProductId == need.Product && a.RemainingUnits > 0)
                .OrderBy(a => a.Id).ToListAsync(ct);
            decimal eligible = 0;
            foreach (var allocation in allocations)
            {
                if (allocation.StationStockBalanceId.HasValue)
                {
                    var balance = await db.StationStockBalances.SingleAsync(b => b.Id == allocation.StationStockBalanceId, ct);
                    if (balance.BarStationId == item.BarStationId) eligible += allocation.RemainingUnits;
                }
                else if (allocation.KitchenBatchId.HasValue) eligible += allocation.RemainingUnits;
            }
            if (eligible < need.Units)
                throw new InvalidOperationException("Stock ya POS hii haitoshi. Unganisha POS na ongeza mgawanyo wa stock.");
            decimal remaining = need.Units;
            foreach (var allocation in allocations)
            {
                if (remaining == 0) break;
                if (allocation.StationStockBalanceId.HasValue)
                {
                    var balance = await db.StationStockBalances.SingleAsync(b => b.Id == allocation.StationStockBalanceId, ct);
                    if (balance.BarStationId != item.BarStationId) continue;
                    var take = Math.Min(remaining, allocation.RemainingUnits);
                    balance.ReservedUnits -= take;
                    allocation.RemainingUnits -= take;
                    remaining -= take;
                }
                else if (allocation.KitchenBatchId.HasValue)
                {
                    var batch = await db.KitchenBatches.SingleAsync(b => b.Id == allocation.KitchenBatchId, ct);
                    var take = (int)Math.Min(remaining, allocation.RemainingUnits);
                    batch.ReservedPortions -= take;
                    allocation.RemainingUnits -= take;
                    remaining -= take;
                }
                allocation.UpdatedAt = DateTime.UtcNow;
            }
            // The station debits the full sale once, guarding remaining reservations.
        }
        await BarStationStockHelper.DeductOrderItemAsync(db, item.BarStationId!.Value, item,
            orderNumber, item.BarOrderId, actor, ct);
        item.OfflineStockDeducted = true;
    }

    public static async Task<List<(Guid Product, decimal Units)>> NeedsAsync(IMagiqueDbContext db, BarOrderItem item, CancellationToken ct)
    {
        var needs = new List<(Guid Product, decimal Units)>();
        if (item.DrinkRecipeId.HasValue)
        {
            var ingredients = await db.DrinkRecipeIngredients.Include(i => i.BarProduct)
                .Where(i => i.DrinkRecipeId == item.DrinkRecipeId).ToListAsync(ct);
            foreach (var ingredient in ingredients)
            {
                var p = ingredient.BarProduct ?? throw new InvalidOperationException("Recipe product missing.");
                var units = ingredient.TotUnits > 0
                    ? Math.Round(ingredient.TotUnits * item.Quantity / Math.Max(1, p.TotsPerBottle), 4, MidpointRounding.AwayFromZero)
                    : ingredient.ServingsCount * item.Quantity;
                needs.Add((p.Id, units));
            }
        }
        else if (item.BarProductId.HasValue)
        {
            var p = await db.BarProducts.SingleAsync(p => p.Id == item.BarProductId, ct);
            if (BarStockPolicy.IsSource(p.Category)) throw new InvalidOperationException("Stock material cannot be sold directly.");
            if (await BarStockPolicy.LinkAsync(db, p.BusinessUnitId, p.Id, ct) is { } link)
            {
                needs.Add((link.SourceId, checked(item.Quantity * link.UnitsPerSale)));
                return needs;
            }
            if (p.TrackingMode == BarProductTrackingMode.PortionOrService &&
                p.UnitType.Equals("SERVICE", StringComparison.OrdinalIgnoreCase)) return needs;
            var tots = item.SaleMode == BarOrderItemSaleMode.SingleTot ? 1 : item.SaleMode == BarOrderItemSaleMode.DoubleTot ? 2 : 0;
            needs.Add((p.Id, tots == 0 ? item.Quantity :
                Math.Round((decimal)tots * item.Quantity / Math.Max(1, p.TotsPerBottle), 4, MidpointRounding.AwayFromZero)));
        }
        return needs;
    }
}
