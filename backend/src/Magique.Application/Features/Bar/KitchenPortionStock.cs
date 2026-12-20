using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Bar;

internal static class KitchenPortionStock
{
    public static async Task DeductAsync(IMagiqueDbContext db, BarProduct product, BarOrderItem item, CancellationToken ct, int? stockUnits = null)
    {
        int quantity = stockUnits ?? item.Quantity;
        var batches = await db.KitchenBatches.Where(b => b.BusinessUnitId == product.BusinessUnitId && b.BarProductId == product.Id)
            .OrderBy(b => b.CreatedAt).ThenBy(b => b.Id).ToListAsync(ct);
        // Emergency sales must still leave a balance for reconciliation.
        if (batches.Count == 0)
        {
            if (product.UnitType.Equals("SERVICE", StringComparison.OrdinalIgnoreCase)) return;
            var deficit = new KitchenBatch { BusinessUnitId = product.BusinessUnitId, BarProductId = product.Id,
                InputUnit = "portion", CreatedBy = Guid.Empty, RemainingPortions = -quantity };
            db.KitchenBatches.Add(deficit);
            db.KitchenPortionAllocations.Add(new KitchenPortionAllocation
                { KitchenBatchId = deficit.Id, OrderItemId = item.Id, Portions = quantity });
            return;
        }
        var remaining = quantity;
        foreach (var batch in batches.Where(b => b.RemainingPortions > b.ReservedPortions))
        {
            if (remaining == 0) break;
            var take = Math.Min(remaining, batch.RemainingPortions - batch.ReservedPortions);
            batch.RemainingPortions -= take;
            db.KitchenPortionAllocations.Add(new KitchenPortionAllocation
            {
                KitchenBatchId = batch.Id, OrderItemId = item.Id, Portions = take
            });
            remaining -= take;
        }
        if (remaining > 0)
        {
            var deficitBatch = batches[^1];
            deficitBatch.RemainingPortions -= remaining;
            db.KitchenPortionAllocations.Add(new KitchenPortionAllocation
            {
                KitchenBatchId = deficitBatch.Id, OrderItemId = item.Id, Portions = remaining
            });
        }
    }

    public static async Task RestoreAsync(IMagiqueDbContext db, Guid itemId, CancellationToken ct)
    {
        var allocations = await db.KitchenPortionAllocations.Where(a => a.OrderItemId == itemId && !a.Restored).ToListAsync(ct);
        foreach (var allocation in allocations)
        {
            var batch = await db.KitchenBatches.SingleAsync(b => b.Id == allocation.KitchenBatchId, ct);
            batch.RemainingPortions += allocation.Portions;
            allocation.Restored = true;
        }
    }
}
