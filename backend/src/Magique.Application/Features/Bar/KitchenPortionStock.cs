using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Bar;

internal static class KitchenPortionStock
{
    public static async Task DeductAsync(IMagiqueDbContext db, BarProduct product, BarOrderItem item, CancellationToken ct)
    {
        var batches = await db.KitchenBatches.Where(b => b.BusinessUnitId == product.BusinessUnitId && b.BarProductId == product.Id)
            .OrderBy(b => b.CreatedAt).ThenBy(b => b.Id).ToListAsync(ct);
        // Existing menu items remain untracked until the kitchen registers its first batch.
        if (batches.Count == 0) return;
        var remaining = item.Quantity;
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
