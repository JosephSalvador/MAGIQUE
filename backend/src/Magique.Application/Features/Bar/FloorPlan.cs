using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using System.Text.Json;

namespace Magique.Application.Features.Bar;

public record FloorPlan(DateTime UntilUtc, Dictionary<string, List<Guid>> Assignments)
{
    public static FloorPlan Divide(DateTime until, string[] codes, Guid[] tables)
    {
        var map = new Dictionary<string,List<Guid>>();
        int offset = 0;
        for (int i=0; i<codes.Length; i++)
        {
            int count = tables.Length/codes.Length + (i < tables.Length%codes.Length ? 1 : 0);
            map.Add(codes[i], tables[offset..(offset+count)].ToList());
            offset += count;
        }
        return new(until,map);
    }

    public static async Task<FloorPlan?> LoadAsync(IMagiqueDbContext db, Guid unit, List<VenueZoneDto> zones, CancellationToken ct)
    {
        // Freeze assignments until 06:00 East Africa time, including during roster changes.
        var until = DateTime.UtcNow.AddHours(-3).Date.AddDays(1).AddHours(3);
        var prefix = $"floor-{until:yyyyMMdd}-";
        var codes = await db.PosTerminals.AsNoTracking()
            .Where(t=>t.BusinessUnitId==unit && t.IsActive && t.IsPaired)
            .OrderBy(t=>t.TerminalCode).Select(t=>t.TerminalCode).ToArrayAsync(ct);
        if (codes.Length==0 || codes.Distinct().Count()!=codes.Length) return null;
        var query = db.SystemSettings.AsNoTracking().Where(s=>s.BusinessUnitId==unit && s.Key.StartsWith(prefix))
            .OrderBy(s=>s.Key).Select(s=>s.Value);
        var parts = await query.ToListAsync(ct);
        FloorPlan? plan;
        if (parts.Count==0)
        {
            var ids = zones.OrderBy(z=>z.Code).SelectMany(z=>z.Tables.OrderBy(t=>t.Label).ThenBy(t=>t.Id))
                .Select(t=>t.Id).Distinct().ToArray();
            if (ids.Length==0) return null;
            plan = Divide(until,codes,ids);
            var chunks = JsonSerializer.Serialize(plan).Chunk(1800).Select((part,i)=>new SystemSetting {
                BusinessUnitId=unit, Category="BarFloor", Key=prefix+i.ToString("D8"), Value=new string(part)
            }).ToList();
            db.SystemSettings.AddRange(chunks);
            try { await db.SaveChangesAsync(ct); }
            catch (DbUpdateException)
            {
                foreach(var row in chunks) db.SystemSettings.Entry(row).State=EntityState.Detached;
                parts=await query.ToListAsync(ct);
                if(parts.Count==0) throw;
            }
        }
        else plan=null;
        if(parts.Count>0) plan=JsonSerializer.Deserialize<FloorPlan>(string.Concat(parts));
        if(plan==null || plan.UntilUtc!=until) return null;
        return new(until,plan.Assignments.Where(k=>codes.Contains(k.Key)).ToDictionary(k=>k.Key,k=>k.Value));
    }
}
