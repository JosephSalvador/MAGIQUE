using System.Text.Json;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Bar;

// These guards are referenced by order entry and dispensing. Keep optional schedules
// separate from explicit manager duty blocks.
public static class BarProductNameValidator
{
    public static bool IsValidDisplayName(string? value) => !string.IsNullOrWhiteSpace(value) &&
        value.Trim().Length <= 200 && value.Any(char.IsLetter) && !Guid.TryParse(value, out _);
}
public static class BarConcurrencyGuard
{
    private static readonly SemaphoreSlim[] Gates = Enumerable.Range(0, 257).Select(_ => new SemaphoreSlim(1, 1)).ToArray();
    public static async Task<IDisposable> AcquireAsync(string key, CancellationToken ct)
    {
        var gate = Gates[(int)((uint)StringComparer.Ordinal.GetHashCode(key) % Gates.Length)];
        await gate.WaitAsync(ct); return new Lease(gate);
    }
    private sealed class Lease(SemaphoreSlim gate) : IDisposable
    {
        private int disposed;
        public void Dispose() { if (Interlocked.Exchange(ref disposed, 1) == 0) gate.Release(); }
    }
}
public record BarDutyCheck(bool Allowed, DateOnly BusinessDate, string ReportingShiftName, string? Reason = null);
public record BarAcceptedDuty(Guid Id, DateOnly BusinessDate, string ReportingShiftName, Guid FirstOrderId, DateTime StartedAt);
public sealed class DutyEnforcementException(BarDutyCheck check) : InvalidOperationException(check.Reason ?? "Manager has blocked this staff member from duty.")
{
    public string ErrorCode => "MANAGER_DUTY_BLOCK";
    public object? Exposure => null;
    public DateTime? EffectiveCutoffAtUtc => null;
    public Guid? SessionId => null;
}
public static class StaffDutyEngine
{
    public static async Task<BarDutyCheck> ValidateAndEnsureDutyForOrderAsync(IMagiqueDbContext db, Guid unit,
        Guid employeeId, IEnumerable<Guid> stations, DateTime now, CancellationToken ct)
    {
        var local = now.AddHours(3);
        var actor = await db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == employeeId, ct);
        var allowed = actor != null && actor.AccountStatus == AccountStatus.Active && !actor.IsLocked && !actor.IsBarDutyBlocked &&
            (actor.Scope == UserScope.Global || actor.GetAllBusinessUnitIds().Contains(unit));
        return new(allowed, DateOnly.FromDateTime(local), local.Hour < 16 ? "Day" : "Evening", actor?.BarDutyBlockReason);
    }
    public static async Task<BarAcceptedDuty> EnsureOrStartSessionOnAcceptedOrderAsync(IMagiqueDbContext db, Guid unit,
        Guid employeeId, Guid orderId, DateTime now, CancellationToken ct)
    {
        var check = await ValidateAndEnsureDutyForOrderAsync(db, unit, employeeId, [], now, ct);
        if (!check.Allowed) throw new DutyEnforcementException(check);
        var key = $"bar.accepted-duty.{employeeId:N}.{check.BusinessDate:yyyyMMdd}.{check.ReportingShiftName}";
        var setting = await db.SystemSettings.SingleOrDefaultAsync(s => s.BusinessUnitId == unit && s.Key == key, ct);
        if (setting != null) return JsonSerializer.Deserialize<BarAcceptedDuty>(setting.Value)!;
        var session = new BarAcceptedDuty(Guid.NewGuid(), check.BusinessDate, check.ReportingShiftName, orderId, now);
        db.SystemSettings.Add(new SystemSetting { BusinessUnitId = unit, Category = "BarAcceptedDuty", Key = key,
            Value = JsonSerializer.Serialize(session), UpdatedByUserId = employeeId });
        return session;
    }
}
