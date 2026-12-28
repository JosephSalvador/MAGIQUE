using System.Text.Json;
using Magique.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Bar;

public record BarDebtorCredit(Guid OrderId, string Name, decimal Original, decimal Remaining, DateTime CreatedAt,
    Guid? AccountId = null, decimal WrittenOff = 0);
public static class BarDebtorCredits
{
    public static async Task<Dictionary<Guid, BarDebtorCredit>> LoadAsync(IMagiqueDbContext db, Guid unit, CancellationToken ct)
    {
        var rows = await db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.Category == "BarDebtorCredit")
            .Select(s => new { s.Key, s.Value }).ToListAsync(ct);
        var result = new Dictionary<Guid, BarDebtorCredit>();
        foreach (var row in rows)
            if (Guid.TryParse(row.Key, out var id) && JsonSerializer.Deserialize<BarDebtorCredit>(row.Value) is { } credit)
                result[id] = credit;
        return result;
    }
}
