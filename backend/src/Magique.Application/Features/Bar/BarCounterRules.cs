using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Features.Bar;

public static class BarCounterRules
{
    public static async Task<decimal> DepositPercentAsync(IMagiqueDbContext db, BarStation station, CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var policies = await db.BarCounterPolicies.AsNoTracking()
            .Where(p => p.FromUtc <= now && (p.UntilUtc == null || p.UntilUtc > now) &&
                (p.StationId == station.Id || p.BusinessUnitId == station.BusinessUnitId ||
                 p.Scope == BarPolicyScope.GroupMandatory))
            .OrderBy(p => p.FromUtc).ToListAsync(ct);
        var selected = policies.LastOrDefault(p => p.Scope == BarPolicyScope.GroupMandatory &&
            (p.BusinessUnitId == null || p.BusinessUnitId == station.BusinessUnitId) &&
            (p.StationId == Guid.Empty || p.StationId == station.Id))
            ?? policies.LastOrDefault(p => p.StationId == station.Id && p.UntilUtc != null && p.Scope != BarPolicyScope.GroupMandatory)
            ?? policies.LastOrDefault(p => p.StationId == station.Id && p.UntilUtc == null && p.Scope != BarPolicyScope.GroupMandatory)
            ?? policies.LastOrDefault(p => p.Scope == BarPolicyScope.VenueDefault && p.BusinessUnitId == station.BusinessUnitId);
        var percent = selected?.DepositMinPercent ?? 50m;
        if (percent <= 0 || percent > 100) throw new InvalidOperationException("Invalid deposit percentage.");
        return percent;
    }
    /// <summary>
    /// Resolves effective payment mode per station following blueprint precedence:
    /// 1. Group-level mandatory restriction (highest priority, overrides all local settings)
    /// 2. Active temporary counter policy
    /// 3. Permanent counter policy
    /// 4. Venue-default policy
    /// 5. Station's own DefaultPaymentMode
    /// </summary>
    public static async Task<Dictionary<Guid, BarPaymentMode>> ModesAsync(
        IMagiqueDbContext db, IEnumerable<BarStation> counters, CancellationToken ct)
    {
        var list = counters.ToList();
        var result = list.ToDictionary(x => x.Id, x => x.DefaultPaymentMode);
        if (list.Count == 0) return result;

        var ids = result.Keys.ToList();
        var buIds = list.Select(x => x.BusinessUnitId).Distinct().ToList();
        var now = DateTime.UtcNow;

        var policies = await db.BarCounterPolicies.AsNoTracking()
            .Where(x => x.FromUtc <= now && (x.UntilUtc == null || x.UntilUtc > now) &&
                        (ids.Contains(x.StationId) ||
                         (x.BusinessUnitId != null && buIds.Contains(x.BusinessUnitId.Value)) ||
                         x.Scope == BarPolicyScope.GroupMandatory))
            .OrderBy(x => x.FromUtc)
            .ToListAsync(ct);

        foreach (var station in list)
        {
            var groupMandatory = policies
                .Where(p => p.Scope == BarPolicyScope.GroupMandatory &&
                            (p.BusinessUnitId == null || p.BusinessUnitId == station.BusinessUnitId) &&
                            (p.StationId == Guid.Empty || p.StationId == station.Id))
                .LastOrDefault();
            if (groupMandatory != null && Enum.TryParse<BarPaymentMode>(groupMandatory.Mode, true, out var gm))
            {
                result[station.Id] = gm;
                continue;
            }

            var tempCounter = policies
                .Where(p => p.StationId == station.Id && p.UntilUtc != null && p.Scope != BarPolicyScope.GroupMandatory)
                .LastOrDefault();
            if (tempCounter != null && Enum.TryParse<BarPaymentMode>(tempCounter.Mode, true, out var tc))
            {
                result[station.Id] = tc;
                continue;
            }

            var permCounter = policies
                .Where(p => p.StationId == station.Id && p.UntilUtc == null && p.Scope != BarPolicyScope.GroupMandatory)
                .LastOrDefault();
            if (permCounter != null && Enum.TryParse<BarPaymentMode>(permCounter.Mode, true, out var pc))
            {
                result[station.Id] = pc;
                continue;
            }

            var venueDefault = policies
                .Where(p => p.Scope == BarPolicyScope.VenueDefault && p.BusinessUnitId == station.BusinessUnitId)
                .LastOrDefault();
            if (venueDefault != null && Enum.TryParse<BarPaymentMode>(venueDefault.Mode, true, out var vd))
            {
                result[station.Id] = vd;
            }
        }

        return result;
    }

    public static async Task<BarRevenueProtectionConfig> GetOrDefaultProtectionConfigAsync(
        IMagiqueDbContext db, Guid businessUnitId, CancellationToken ct)
    {
        return await db.BarRevenueProtectionConfigs.AsNoTracking()
            .FirstOrDefaultAsync(c => c.BusinessUnitId == businessUnitId, ct)
            ?? new BarRevenueProtectionConfig { BusinessUnitId = businessUnitId };
    }

    public static async Task ReceiveAsync(IMagiqueDbContext db, Guid unit, Guid batch, Guid cashier,
        decimal counted, Dictionary<Guid, decimal>? allocations, CancellationToken ct)
    {
        var lines = await db.BarCashCustodies.Where(x => x.BatchId == batch && x.BusinessUnitId == unit).ToListAsync(ct);
        if (lines.Count == 0 || lines.Any(x => x.ReceivedAt != null || x.CollectorId == cashier || x.Status == BarCashCustodyStatus.Reversed))
            throw new InvalidOperationException("This batch is unavailable or already received.");
        var total = lines.Sum(x => x.Amount);
        if (counted < 0 || counted > total || counted != decimal.Round(counted, 2))
            throw new InvalidOperationException("Recount the cash and check the selected bills.");
        if (total != counted && (allocations == null || allocations.Count != lines.Count ||
            allocations.Values.Sum() != counted || lines.Any(l => !allocations.TryGetValue(l.Id, out var value) ||
                value < 0 || value > l.Amount || value != decimal.Round(value, 2))))
            throw new InvalidOperationException("Allocate the counted amount across all bills.");

        var handler = new RecordBarOrderPaymentCommandHandler(db);
        var now = DateTime.UtcNow;
        var totalDiscrepancy = 0m;
        var collectorId = lines.First().CollectorId;

        foreach (var line in lines)
        {
            var bill = await db.BarOrders.SingleAsync(x => x.Id == line.OrderId && x.BusinessUnitId == unit, ct);
            if (bill.CashInTransitTzs < line.Amount || bill.Status == BarOrderStatus.Voided)
                throw new InvalidOperationException("The bill changed. Ask a supervisor to review.");
            line.ReceivedAt = now;
            line.CashierId = cashier;
            line.Received = total == counted ? line.Amount : allocations![line.Id];
            line.DiscrepancyAmount = line.Amount - line.Received;
            totalDiscrepancy += line.DiscrepancyAmount;

            if (line.DiscrepancyAmount > 0m)
            {
                line.Status = line.Received > 0m
                    ? BarCashCustodyStatus.PartiallyConfirmed
                    : BarCashCustodyStatus.Disputed;
            }
            else
            {
                line.Status = BarCashCustodyStatus.Confirmed;
            }

            // Missing cash stays in custody and cannot be collected from the customer twice.
            bill.CashInTransitTzs -= line.Received;
            if (line.Received > 0)
            {
                await handler.ApplyAsync(new(line.OrderId, line.Received, line.PaymentMethod, line.ReferenceCode, cashier), false, ct);
                if (bill.PaymentStatus == BarPaymentStatus.Paid && line.DiscrepancyAmount == 0m)
                {
                    line.Status = BarCashCustodyStatus.Settled;
                }
            }
        }

        if (totalDiscrepancy > 0m)
        {
            var collector = await db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == collectorId, ct);
            db.BarRevenueInvestigations.Add(new BarRevenueInvestigation
            {
                BusinessUnitId = unit,
                CaseCode = $"RPC-{now:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}",
                RuleCode = "PARTIAL_HANDOVER",
                Severity = totalDiscrepancy >= 50_000m ? BarAlertSeverity.Critical : BarAlertSeverity.Warning,
                Status = BarInvestigationStatus.Open,
                Title = "Cash handover discrepancy",
                Description = $"Batch {batch.ToString("N")[..8]} submitted TZS {total:N0} but cashier counted TZS {counted:N0} (shortage TZS {totalDiscrepancy:N0}).",
                AmountImpactTzs = totalDiscrepancy,
                SubjectUserId = collectorId,
                SubjectUserName = collector?.FullName ?? "Staff",
                RelatedEntityType = "BarCashCustodyBatch",
                RelatedEntityId = batch,
                CreatedAtUtc = now
            });

            // Notify supervisors & managers at the venue
            var supervisors = await db.Users.AsNoTracking()
                .Where(u => u.AccountStatus == AccountStatus.Active && !u.IsLocked &&
                            (u.Role == UserRole.BarSupervisor || u.Role == UserRole.BarOperationsManager))
                .ToListAsync(ct);
            foreach (var sup in supervisors.Where(s => s.Scope == UserScope.Global || s.GetAllBusinessUnitIds().Contains(unit)))
            {
                db.Notifications.Add(new Notification
                {
                    RecipientUserId = sup.Id,
                    BusinessUnitId = unit,
                    Type = "BAR_CASH_DISCREPANCY",
                    Severity = NotificationSeverity.Critical,
                    Title = "Tofauti ya makabidhiano ya pesa / Cash handover discrepancy",
                    Message = $"{collector?.FullName ?? "Staff"} submitted TZS {total:N0}, cashier counted TZS {counted:N0}. Shortage: TZS {totalDiscrepancy:N0}.",
                    TargetModule = AppModule.BarInventory,
                    EntityId = batch.ToString(),
                    CreatedAt = now
                });
            }
        }

        await db.SaveChangesAsync(ct);
    }
}
