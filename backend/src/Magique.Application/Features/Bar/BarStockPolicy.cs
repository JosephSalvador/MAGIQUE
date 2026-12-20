using System.Globalization;
using System.Text.Json;
using Magique.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Bar;

public static class BarStockPolicy
{
    public static bool CanSell(decimal total, decimal reserved, decimal required, bool emergency) =>
        required > 0 && (total - reserved >= required || (emergency && reserved == 0));

    public const string SourceCategory = "Malighafi";
    public record SourceLink(Guid SourceId, int UnitsPerSale);
    public static bool IsSource(string category) => category.Equals(SourceCategory, StringComparison.OrdinalIgnoreCase);
    public static async Task<bool> ServiceAvailableAsync(IMagiqueDbContext db, Guid unit, Guid product, CancellationToken ct)
    {
        var value = await db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.Key == "bar.service.available." + product)
            .Select(s => s.Value).SingleOrDefaultAsync(ct);
        return value != "false";
    }
    public static async Task<SourceLink?> LinkAsync(IMagiqueDbContext db, Guid unit, Guid product, CancellationToken ct)
    {
        var value = await db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.Key == "bar.kitchen.link." + product)
            .Select(s => s.Value).SingleOrDefaultAsync(ct);
        return value == null ? null : JsonSerializer.Deserialize<SourceLink>(value);
    }
    public const string Key = "bar.stock.emergency.until";
    public static async Task<DateTime?> OverrideUntilAsync(IMagiqueDbContext db, Guid unit, CancellationToken ct)
    {
        var value = await db.SystemSettings.AsNoTracking()
            .Where(s => s.BusinessUnitId == unit && s.Key == Key).Select(s => s.Value).SingleOrDefaultAsync(ct);
        return DateTime.TryParse(value, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out var until)
            && until.Kind == DateTimeKind.Utc && until > DateTime.UtcNow ? until : null;
    }
}
