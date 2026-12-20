using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;
using System.Text.Json;
using System.Collections.Concurrent;

namespace Magique.Application.Features.Bar;

public record FloorPlan(DateTime UntilUtc, Dictionary<string, List<Guid>> Assignments,
    long Revision = 0, Dictionary<Guid, string>? Pending = null)
{
    private static readonly ConcurrentDictionary<Guid, SemaphoreSlim> Gates = new();
    private static readonly ConcurrentDictionary<Guid, (DateTime Expires, Dictionary<Guid, int> Counts)> ActivityCache = new();
    public static FloorPlan Divide(DateTime until, string[] codes, Guid[] tables)
    {
        var map = codes.ToDictionary(c => c, _ => new List<Guid>());
        if (codes.Length == 0) return new(until, map);
        int offset = 0;
        for (int i = 0; i < codes.Length; i++)
        {
            int count = tables.Length / codes.Length + (i < tables.Length % codes.Length ? 1 : 0);
            map[codes[i]].AddRange(tables[offset..(offset + count)]);
            offset += count;
        }
        return new(until, map);
    }

    // Ownership stays with the source until that POS has persisted its release.
    public static FloorPlan Rebalance(FloorPlan state, string[] codes, Guid[] tables, HashSet<Guid> occupied,
        IReadOnlyDictionary<Guid, int>? recentOrders = null)
    {
        var valid = tables.ToHashSet();
        var owners = state.Assignments.ToDictionary(x => x.Key, x => x.Value.Where(valid.Contains).Distinct().ToList());
        foreach (var code in codes) owners.TryAdd(code, []);
        if (codes.Length == 0) return state;
        // Finish an existing handover before planning another one. A table that
        // became occupied while a terminal was offline stays with its owner.
        var ownerOf = owners.SelectMany(o => o.Value.Select(t => (Table: t, Owner: o.Key)))
            .GroupBy(x => x.Table).ToDictionary(g => g.Key, g => g.First().Owner);
        var retained = (state.Pending ?? []).Where(p => !occupied.Contains(p.Key) && codes.Contains(p.Value) &&
            ownerOf.TryGetValue(p.Key, out var owner) && owner != p.Value).ToDictionary(p => p.Key, p => p.Value);
        var pending = retained;
        var existing = owners.Values.SelectMany(x => x).ToHashSet();
        foreach (var id in tables.Where(t => !existing.Contains(t)))
            owners[codes.OrderBy(c => owners[c].Count).ThenBy(c => c).First()].Add(id);
        var counts = owners.ToDictionary(x => x.Key, x => x.Value.Count);
        foreach (var transfer in pending)
        {
            counts[ownerOf[transfer.Key]]--;
            counts[transfer.Value]++;
        }
        foreach (var source in owners.Keys.OrderByDescending(c => counts[c]).ThenBy(c => c).ToArray())
        {
            foreach (var table in owners[source].Where(t => !occupied.Contains(t) && !pending.ContainsKey(t)))
            {
                var target = codes.OrderBy(c => counts[c]).ThenBy(c => c).First();
                if (source == target || (codes.Contains(source) && counts[source] <= counts[target] + 1)) break;
                pending[table] = target;
                counts[source]--;
                counts[target]++;
            }
        }
        // Once counts are balanced, exchange free tables to spread recent
        // activity. Never move an occupied table or disturb an unfinished handover.
        if (pending.Count == 0 && recentOrders != null)
        {
            double Weight(Guid id) => 1 + Math.Sqrt(Math.Max(0, recentOrders.GetValueOrDefault(id)));
            var loads = codes.ToDictionary(c => c, c => owners[c].Sum(Weight));
            for (int step = 0; step < 16; step++)
            {
                (string A, string B, Guid X, Guid Y, double Gain)? best = null;
                var extremes = codes.ToDictionary(c => c, c =>
                {
                    var free = owners[c].Where(t => !occupied.Contains(t) && !pending.ContainsKey(t)).ToArray();
                    return (High: free.OrderByDescending(Weight).ThenBy(t => t).Select(t => (Guid?)t).FirstOrDefault(),
                        Low: free.OrderBy(Weight).ThenBy(t => t).Select(t => (Guid?)t).FirstOrDefault());
                });
                foreach (var a in codes)
                foreach (var b in codes.Where(b => a != b))
                {
                    if (extremes[a].High is not Guid x || extremes[b].Low is not Guid y) continue;
                    var delta = Weight(x) - Weight(y);
                    var gain = 2 * delta * (loads[a] - loads[b] - delta);
                    if (gain > 1 && (best == null || gain > best.Value.Gain)) best = (a, b, x, y, gain);
                }
                if (best == null) break;
                var move = best.Value;
                pending[move.X] = move.B; pending[move.Y] = move.A;
                var change = Weight(move.X) - Weight(move.Y);
                loads[move.A] -= change; loads[move.B] += change;
            }
        }
        return state with { Assignments = owners, Pending = pending };
    }

    public static Task<FloorPlan?> LoadAsync(IMagiqueDbContext db, Guid unit, List<VenueZoneDto> zones, CancellationToken ct) =>
        UpdateAsync(db, unit, zones.SelectMany(z => z.Tables).Select(t => t.Id).ToArray(), null, 0, [], ct);

    public static async Task<FloorPlan?> UpdateAsync(IMagiqueDbContext db, Guid unit, Guid[]? tables,
        string? releaseCode, long revision, Guid[] released, CancellationToken ct)
    {
        var gate = Gates.GetOrAdd(unit, _ => new(1, 1));
        await gate.WaitAsync(ct);
        try
        {
            var context = db as DbContext;
            await using var tx = context?.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL" && context.Database.CurrentTransaction == null
                ? await context.Database.BeginTransactionAsync(ct) : null;
            if (context?.Database.ProviderName == "Npgsql.EntityFrameworkCore.PostgreSQL")
            {
                var key = BitConverter.ToInt64(unit.ToByteArray(), 0);
                await context.Database.ExecuteSqlInterpolatedAsync($"SELECT pg_advisory_xact_lock({key})", ct);
            }
            var codes = await db.PosTerminals.AsNoTracking().Where(t => t.BusinessUnitId == unit && t.IsActive && t.IsPaired)
                .OrderBy(t => t.TerminalCode).Select(t => t.TerminalCode).ToArrayAsync(ct);
            if (codes.Length == 0 || codes.Distinct().Count() != codes.Length) return null;
            tables ??= await db.VenueTables.AsNoTracking().Where(t => t.BusinessUnitId == unit && t.IsActive).OrderBy(t => t.Label).Select(t => t.Id).ToArrayAsync(ct);
            var rows = await db.SystemSettings.Where(s => s.BusinessUnitId == unit && s.Key.StartsWith("floor-live-")).OrderBy(s => s.Key).ToListAsync(ct);
            var state = rows.Count == 0 ? null : JsonSerializer.Deserialize<FloorPlan>(string.Concat(rows.Select(s => s.Value)));
            var now = DateTime.UtcNow;
            var occupied = (await db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit && o.VenueTableId.HasValue &&
                o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid).Select(o => o.VenueTableId!.Value).ToListAsync(ct)).ToHashSet();
            occupied.UnionWith(await db.VenueTables.AsNoTracking().Where(t => t.BusinessUnitId == unit && t.LockedUntilUtc > now).Select(t => t.Id).ToListAsync(ct));
            if (state == null)
            {
                // Import the still-valid legacy ownership before enabling handovers.
                var legacyPrefix = $"floor-{now.AddHours(-3).Date.AddDays(1):yyyyMMdd}-";
                var old = await db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit && s.Key.StartsWith(legacyPrefix)).OrderBy(s => s.Key).Select(s => s.Value).ToListAsync(ct);
                state = old.Count > 0 ? JsonSerializer.Deserialize<FloorPlan>(string.Concat(old)) : null;
                state ??= Divide(DateTime.MaxValue, codes, tables);
                state = state with { UntilUtc = DateTime.MaxValue, Revision = 1 };
            }
            if (releaseCode != null && state.Revision == revision && state.Assignments.TryGetValue(releaseCode, out var owned))
                foreach (var id in released.Distinct().Where(id => !occupied.Contains(id)).ToArray())
                    if (owned.Contains(id) && state.Pending?.TryGetValue(id, out var target) == true && codes.Contains(target))
                    {
                        owned.Remove(id);
                        if (!state.Assignments.ContainsKey(target)) state.Assignments[target] = [];
                        state.Assignments[target].Add(id);
                    }
            if (!ActivityCache.TryGetValue(unit, out var activity) || activity.Expires <= now)
            {
                var since = now.AddDays(-7);
                var counts = await db.BarOrders.AsNoTracking().Where(o => o.BusinessUnitId == unit && o.VenueTableId.HasValue && o.CreatedAt >= since)
                    .GroupBy(o => o.VenueTableId!.Value).Select(g => new { Id = g.Key, Count = g.Count() }).ToDictionaryAsync(x => x.Id, x => x.Count, ct);
                activity = (now.AddMinutes(1), counts);
                ActivityCache[unit] = activity;
            }
            var next = Rebalance(state, codes, tables, occupied, activity.Counts);
            var serializedBefore = rows.Count == 0 ? "" : string.Concat(rows.Select(s => s.Value));
            if (JsonSerializer.Serialize(next) != serializedBefore)
            {
                next = next with { Revision = state.Revision + 1 };
                var parts = JsonSerializer.Serialize(next).Chunk(1800).Select(c => new string(c)).ToArray();
                for (int i = 0; i < Math.Max(parts.Length, rows.Count); i++)
                    if (i >= parts.Length) db.SystemSettings.Remove(rows[i]);
                    else if (i < rows.Count) rows[i].Value = parts[i];
                    else db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarFloor", Key = "floor-live-" + i.ToString("D8"), Value = parts[i] });
                await db.SaveChangesAsync(ct);
            }
            if (tx != null) await tx.CommitAsync(ct);
            return next;
        }
        finally { gate.Release(); }
    }
}
