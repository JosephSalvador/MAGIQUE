using System.Data;
using System.Security.Cryptography;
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
    [HttpGet("offline-stock/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> OfflineStockSources(Guid unit, CancellationToken ct)
    {
        await Staff(unit);
        var counters = await _db.StationStockBalances.AsNoTracking().Where(b => b.BusinessUnitId == unit)
            .Select(b => new { sourceId = b.Id, productId = b.BarProductId, stationId = (Guid?)b.BarStationId,
                name = b.BarProduct!.Name, stationName = b.BarStation!.Name, kind = "counter",
                available = Math.Max(0m, b.SealedUnits + b.OpenFraction - b.ReservedUnits) }).ToListAsync(ct);
        var kitchen = await _db.KitchenBatches.AsNoTracking().Where(b => b.BusinessUnitId == unit)
            .Join(_db.BarProducts, b => b.BarProductId, p => p.Id, (b, p) => new {
                sourceId = b.Id, productId = b.BarProductId, stationId = (Guid?)null,
                name = p.Name, stationName = "Kitchen", kind = "kitchen",
                available = (decimal)(b.RemainingPortions - b.ReservedPortions) }).ToListAsync(ct);
        var terminals = await _db.SystemSettings.AsNoTracking().Where(s => s.BusinessUnitId == unit &&
            s.Key.StartsWith("offline-terminal-") && s.Value != "disabled").Select(s => s.Key).ToListAsync(ct);
        return Ok(new { sources = counters.Concat(kitchen), terminals = terminals.Select(k => k.Substring("offline-terminal-".Length)) });
    }

    private async Task<object> TerminalStockSnapshot(Guid unit, string device, CancellationToken ct)
    {
        var database = ((DbContext)_db).Database;
        await using var snapshotTransaction = database.CurrentTransaction == null
            ? await database.BeginTransactionAsync(IsolationLevel.RepeatableRead, ct) : null;
        var allocations = await _db.BarTerminalStockAllocations.AsNoTracking()
            .Where(a => a.BusinessUnitId == unit && a.DeviceId == device && a.RemainingUnits > 0).ToListAsync(ct);
        var balances = await _db.StationStockBalances.AsNoTracking().Where(b => b.BusinessUnitId == unit)
            .ToDictionaryAsync(b => b.Id, ct);
        var applied = await _db.BarOfflineSyncRecords.AsNoTracking().Where(r => r.BusinessUnitId == unit &&
            r.DeviceId == device && (r.OperationType == "CashOrder" || r.OperationType == "TabOrder"))
            .Select(r => r.ClientTransactionId).ToListAsync(ct);
        var result = new { allocations = allocations.Select(a => new { id = a.Id, productId = a.BarProductId,
            stationId = a.StationStockBalanceId.HasValue ? (Guid?)balances[a.StationStockBalanceId.Value].BarStationId : null,
            units = a.RemainingUnits }).ToList(), appliedOrderIds = applied };
        if (snapshotTransaction != null) await snapshotTransaction.CommitAsync(ct);
        return result;
    }

    [HttpPost("offline-stock/{unit:guid}")]
    [HasPermission(Permissions.BarRead)]
    public async Task<IActionResult> AllocateTerminalStock(Guid unit, TerminalStockRequest request, CancellationToken ct)
    {
        await ConfirmAsync(unit, request.Pin, "BAR_OFFLINE_STOCK", unit,
            UserRole.BarOperationsManager, UserRole.BarSupervisor, UserRole.MainStoreManager,
            UserRole.SystemAdministrator, UserRole.ManagingDirector, UserRole.GroupBarManager);
        if (string.IsNullOrWhiteSpace(request.DeviceId) || request.DeviceId.Length > 80 ||
            !Guid.TryParseExact(request.RequestId, "N", out _) || request.Items.Count > 1000 ||
            request.Items.Any(i => i.Units <= 0 || i.Units != decimal.Truncate(i.Units))) return BadRequest();
        var terminal = await _db.SystemSettings.AsNoTracking().SingleOrDefaultAsync(s => s.BusinessUnitId == unit &&
            s.Key == "offline-terminal-" + request.DeviceId, ct);
        byte[] deviceKey;
        try { deviceKey = Convert.FromBase64String(request.VerifierKey); }
        catch (FormatException) { return Forbid(); }
        if (deviceKey.Length != 32 || terminal == null || terminal.Value != Convert.ToHexString(SHA256.HashData(deviceKey))) return Forbid();
        await using var transaction = await ((DbContext)_db).Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var prior = await _db.BarOfflineSyncRecords.SingleOrDefaultAsync(r => r.ClientTransactionId == request.RequestId, ct);
        if (prior != null)
        {
            if (prior.BusinessUnitId != unit || prior.DeviceId != request.DeviceId || prior.OperationType != "StockAllocation") return Conflict();
            return Ok(await TerminalStockSnapshot(unit, request.DeviceId, ct));
        }
        if (request.Release)
        {
            var allocations = await _db.BarTerminalStockAllocations.Where(a => a.BusinessUnitId == unit && a.DeviceId == request.DeviceId).ToListAsync(ct);
            foreach (var allocation in allocations)
            {
                if (allocation.StationStockBalanceId.HasValue)
                    (await _db.StationStockBalances.SingleAsync(b => b.Id == allocation.StationStockBalanceId, ct)).ReservedUnits -= allocation.RemainingUnits;
                else if (allocation.KitchenBatchId.HasValue)
                    (await _db.KitchenBatches.SingleAsync(b => b.Id == allocation.KitchenBatchId, ct)).ReservedPortions -= (int)allocation.RemainingUnits;
                allocation.RemainingUnits = 0;
            }
        }
        else
        {
            // Preserve stock promised to existing tickets before offering offline allocations.
            var pending = await _db.BarOrderItems.Where(i => !i.IsVoided && !i.OfflineStockDeducted &&
                _db.BarStationTickets.Any(t => t.Id == i.BarStationTicketId && t.BusinessUnitId == unit &&
                    (t.Status == BarTicketStatus.Queued || t.Status == BarTicketStatus.AwaitingPayment))).ToListAsync(ct);
            var committed = new Dictionary<(Guid, Guid?), decimal>();
            foreach (var item in pending)
                foreach (var need in await BarTerminalStock.NeedsAsync(_db, item, ct))
                    committed[(need.Product, item.BarStationId)] = committed.GetValueOrDefault((need.Product, item.BarStationId)) + need.Units;
            foreach (var line in request.Items)
            {
                var balance = await _db.StationStockBalances.SingleOrDefaultAsync(b => b.Id == line.SourceId && b.BusinessUnitId == unit, ct);
                var batch = balance == null ? await _db.KitchenBatches.SingleOrDefaultAsync(b => b.Id == line.SourceId && b.BusinessUnitId == unit, ct) : null;
                if (balance == null && batch == null) return BadRequest(new { error = "Stock source unavailable." });
                var product = balance?.BarProductId ?? batch!.BarProductId;
                var reservedForOrders = balance != null ? committed.GetValueOrDefault((product, balance.BarStationId))
                    : committed.Where(x => x.Key.Item1 == product).Sum(x => x.Value);
                var available = balance != null ? Math.Min(balance.SealedUnits, balance.AvailableUnits) : batch!.RemainingPortions - batch.ReservedPortions;
                if (line.Units > available - reservedForOrders) return Conflict(new { error = "Stock is already allocated or committed to orders. Refresh available stock." });
                if (balance != null) balance.ReservedUnits += line.Units;
                else batch!.ReservedPortions += (int)line.Units;
                _db.BarTerminalStockAllocations.Add(new BarTerminalStockAllocation { BusinessUnitId = unit,
                    DeviceId = request.DeviceId, BarProductId = product, StationStockBalanceId = balance?.Id,
                    KitchenBatchId = batch?.Id, RemainingUnits = line.Units });
            }
        }
        _db.BarOfflineSyncRecords.Add(new BarOfflineSyncRecord { BusinessUnitId = unit, DeviceId = request.DeviceId,
            StationId = Guid.Empty, ClientTransactionId = request.RequestId, OperationType = "StockAllocation", ClientTimestampUtc = DateTime.UtcNow });
        await _db.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return Ok(await TerminalStockSnapshot(unit, request.DeviceId, ct));
    }
}

public record TerminalStockLine(Guid SourceId, decimal Units);
public record TerminalStockRequest(string DeviceId, string RequestId, string Pin, List<TerminalStockLine> Items, string VerifierKey, bool Release = false);
