using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Bar;

public record CreateBarStationCommand(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string StationType,
    string DefaultPaymentMode,
    bool IsIndependentSettlement,
    string? OperatorOrVendorName,
    bool TracksStock,
    Guid ActorUserId
) : IRequest<BarStationDto>;

public class CreateBarStationCommandHandler : IRequestHandler<CreateBarStationCommand, BarStationDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly ISecurityAuditService _audit;

    public CreateBarStationCommandHandler(IMagiqueDbContext db, ISecurityAuditService audit)
    {
        _db = db;
        _audit = audit;
    }

    public async Task<BarStationDto> Handle(CreateBarStationCommand request, CancellationToken ct)
    {
        var bu = await _db.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, ct)
            ?? throw new KeyNotFoundException("Business Unit not found.");

        var cleanCode = request.Code.Trim().ToUpperInvariant();
        if (string.IsNullOrWhiteSpace(cleanCode))
        {
            throw new ArgumentException("Station code is required.");
        }

        bool duplicate = await _db.BarStations.AnyAsync(
            s => s.BusinessUnitId == request.BusinessUnitId && s.Code.ToUpper() == cleanCode, ct);
        if (duplicate)
        {
            throw new InvalidOperationException($"Station code '{cleanCode}' already exists.");
        }

        if (!Enum.TryParse<BarStationType>(request.StationType, true, out var stationType))
        {
            stationType = BarStationType.LocalBeerAndSoda;
        }
        if (!Enum.TryParse<BarPaymentMode>(request.DefaultPaymentMode, true, out var payMode))
        {
            payMode = BarPaymentMode.OpenTab;
        }

        var station = new BarStation
        {
            BusinessUnitId = bu.Id,
            Code = cleanCode,
            Name = request.Name.Trim(),
            StationType = stationType,
            DefaultPaymentMode = payMode,
            IsIndependentSettlement = request.IsIndependentSettlement,
            OperatorOrVendorName = string.IsNullOrWhiteSpace(request.OperatorOrVendorName) ? null : request.OperatorOrVendorName.Trim(),
            TracksStock = request.TracksStock,
            IsActive = true
        };

        await _db.BarStations.AddAsync(station, ct);
        await _db.SaveChangesAsync(ct);

        var actor = await _db.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        await _audit.LogAsync(
            action: "BAR_STATION_CREATED",
            category: "BAR_INVENTORY",
            resource: "BarStation",
            resourceId: station.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: bu.Id,
            businessUnitName: bu.Name,
            isSuccess: true,
            cancellationToken: ct);

        return new BarStationDto(
            station.Id,
            station.BusinessUnitId,
            station.Code,
            station.Name,
            station.StationType.ToString(),
            station.DefaultPaymentMode.ToString(),
            station.IsIndependentSettlement,
            station.OperatorOrVendorName,
            station.TracksStock,
            0);
    }
}

public record CreateVenueZoneCommand(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string PaymentMode,
    decimal? MaxTabLimitTzs,
    int TableCount,
    string? TablePrefix,
    Guid ActorUserId,
    string ZoneMode = "TableTracked",
    bool AllowGuestSelfOrder = false
) : IRequest<VenueZoneDto>;

public class CreateVenueZoneCommandHandler : IRequestHandler<CreateVenueZoneCommand, VenueZoneDto>
{
    private readonly IMagiqueDbContext _db;
    private readonly ISecurityAuditService _audit;

    public CreateVenueZoneCommandHandler(IMagiqueDbContext db, ISecurityAuditService audit)
    {
        _db = db;
        _audit = audit;
    }

    public async Task<VenueZoneDto> Handle(CreateVenueZoneCommand request, CancellationToken ct)
    {
        var bu = await _db.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, ct)
            ?? throw new KeyNotFoundException("Business Unit not found.");

        var cleanCode = request.Code.Trim().ToUpperInvariant();
        if (string.IsNullOrWhiteSpace(cleanCode))
        {
            throw new ArgumentException("Zone code is required.");
        }

        if (!Enum.TryParse<BarPaymentMode>(request.PaymentMode, true, out var payMode))
        {
            payMode = BarPaymentMode.OpenTab;
        }
        if (!Enum.TryParse<VenueZoneMode>(request.ZoneMode, true, out var zoneMode))
        {
            zoneMode = VenueZoneMode.TableTracked;
        }

        var existingZone = await _db.VenueZones
            .Include(z => z.Tables)
            .FirstOrDefaultAsync(z => z.BusinessUnitId == request.BusinessUnitId && z.Code.ToUpper() == cleanCode, ct);

        var zone = existingZone ?? new VenueZone
        {
            BusinessUnitId = bu.Id,
            Code = cleanCode,
            Name = request.Name.Trim(),
            PaymentMode = payMode,
            ZoneMode = zoneMode,
            AllowGuestSelfOrder = request.AllowGuestSelfOrder,
            MaxTabLimitTzs = request.MaxTabLimitTzs,
            IsActive = true
        };

        if (existingZone == null)
        {
            await _db.VenueZones.AddAsync(zone, ct);
        }

        string prefix = string.IsNullOrWhiteSpace(request.TablePrefix)
            ? (zone.Name.Length >= 3 ? zone.Name.Substring(0, 3).ToUpperInvariant() : "TBL")
            : request.TablePrefix.Trim().ToUpperInvariant();

        var existingLabels = new HashSet<string>(
            await _db.VenueTables
                .Where(t => t.BusinessUnitId == bu.Id)
                .Select(t => t.Label)
                .ToListAsync(ct),
            StringComparer.OrdinalIgnoreCase);

        int countToCreate = zone.ZoneMode == VenueZoneMode.TableFree ? 0 : Math.Clamp(request.TableCount, 1, 50);
        int nextNum = 1;
        for (int i = 0; i < countToCreate; i++)
        {
            string label;
            do
            {
                label = $"{prefix}-{nextNum:00}";
                nextNum++;
            } while (!existingLabels.Add(label));

            var tbl = new VenueTable
            {
                BusinessUnitId = bu.Id,
                VenueZoneId = zone.Id,
                Label = label,
                Capacity = 4,
                IsActive = true
            };
            zone.Tables.Add(tbl);
            await _db.VenueTables.AddAsync(tbl, ct);
        }

        await _db.SaveChangesAsync(ct);

        var actor = await _db.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        await _audit.LogAsync(
            action: "BAR_ZONE_SAVED",
            category: "BAR_INVENTORY",
            resource: "VenueZone",
            resourceId: zone.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: bu.Id,
            businessUnitName: bu.Name,
            isSuccess: true,
            cancellationToken: ct);

        return new VenueZoneDto(
            zone.Id,
            zone.Code,
            zone.Name,
            zone.PaymentMode.ToString(),
            zone.MaxTabLimitTzs,
            zone.Tables.Where(t => t.IsActive).OrderBy(t => t.Label)
                .Select(t => new VenueTableDto(
                    t.Id, t.VenueZoneId, t.Label, t.Capacity, false, null, 0m,
                    t.FloorStatus.ToString(), t.SeatedAtUtc, t.LastOrderAtUtc,
                    t.WaiterCallRequested, t.BillRequested, t.ServiceRequestedAtUtc, t.QrToken,
                    new List<ActiveTabSummaryDto>()))
                .ToList(),
            zone.ZoneMode.ToString(),
            zone.AllowGuestSelfOrder);
    }
}

public static class VenueTableLabelHelper
{
    public static (string Prefix, int Number, string Raw) NaturalSortKey(string? label)
    {
        var raw = (label ?? string.Empty).Trim();
        int idx = raw.Length - 1;
        while (idx >= 0 && char.IsDigit(raw[idx])) idx--;
        if (idx < raw.Length - 1 && int.TryParse(raw[(idx + 1)..], out var num))
        {
            return (raw[..(idx + 1)].ToUpperInvariant(), num, raw.ToUpperInvariant());
        }
        return (raw.ToUpperInvariant(), int.MaxValue, raw.ToUpperInvariant());
    }

    public static string InferPrefix(VenueZone zone, string? requestedPrefix = null)
    {
        if (!string.IsNullOrWhiteSpace(requestedPrefix))
            return requestedPrefix.Trim().TrimEnd('-').ToUpperInvariant();

        var existing = zone.Tables
            .Where(t => t.IsActive && !string.IsNullOrWhiteSpace(t.Label))
            .OrderBy(t => NaturalSortKey(t.Label))
            .Select(t => t.Label.Split('-')[0].Trim())
            .FirstOrDefault(p => !string.IsNullOrWhiteSpace(p));
        if (!string.IsNullOrWhiteSpace(existing))
            return existing.ToUpperInvariant();

        if (zone.Name.Contains("VIP", StringComparison.OrdinalIgnoreCase))
            return "VIP";

        var letters = new string(zone.Name.Where(char.IsLetterOrDigit).Take(3).ToArray()).ToUpperInvariant();
        return string.IsNullOrWhiteSpace(letters) ? "T" : letters;
    }

    public static VenueTableDto ToDto(VenueTable table) => new(
        table.Id, table.VenueZoneId, table.Label, table.Capacity, false, null, 0m,
        table.FloorStatus.ToString(), table.SeatedAtUtc, table.LastOrderAtUtc,
        table.WaiterCallRequested, table.BillRequested, table.ServiceRequestedAtUtc, table.QrToken,
        new List<ActiveTabSummaryDto>());
}

public record AddSingleVenueTableCommand(
    Guid VenueZoneId,
    string? Label,
    int Capacity,
    Guid ActorUserId
) : IRequest<VenueTableDto>;

public class AddSingleVenueTableCommandHandler : IRequestHandler<AddSingleVenueTableCommand, VenueTableDto>
{
    private readonly IMagiqueDbContext _db;
    public AddSingleVenueTableCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<VenueTableDto> Handle(AddSingleVenueTableCommand request, CancellationToken ct)
    {
        var zone = await _db.VenueZones.Include(z => z.Tables)
            .FirstOrDefaultAsync(z => z.Id == request.VenueZoneId, ct)
            ?? throw new KeyNotFoundException("Venue zone not found.");

        if (zone.ZoneMode == VenueZoneMode.TableFree)
            throw new InvalidOperationException("Cannot add numbered tables to a Walk-In (table-free) zone.");

        var buTables = await _db.VenueTables
            .Where(t => t.BusinessUnitId == zone.BusinessUnitId)
            .ToListAsync(ct);

        int capacity = request.Capacity > 0 ? request.Capacity : 4;
        string defaultPrefix = VenueTableLabelHelper.InferPrefix(zone);

        if (!string.IsNullOrWhiteSpace(request.Label))
        {
            var requestedLabel = request.Label.Trim();
            var existing = buTables.FirstOrDefault(t => t.Label.Equals(requestedLabel, StringComparison.OrdinalIgnoreCase));
            if (existing != null)
            {
                if (!existing.IsActive && existing.VenueZoneId == zone.Id)
                {
                    existing.IsActive = true;
                    existing.Capacity = capacity;
                    existing.FloorStatus = VenueTableFloorStatus.Free;
                    existing.SeatedAtUtc = null;
                    existing.LastOrderAtUtc = null;
                    existing.WaiterCallRequested = false;
                    existing.BillRequested = false;
                    existing.LockedByUserId = null;
                    existing.LockedByName = null;
                    existing.LockedUntilUtc = null;
                    await _db.SaveChangesAsync(ct);
                    return VenueTableLabelHelper.ToDto(existing);
                }
                throw new InvalidOperationException($"Table label '{requestedLabel}' already exists.");
            }

            var custom = new VenueTable
            {
                BusinessUnitId = zone.BusinessUnitId,
                VenueZoneId = zone.Id,
                Label = requestedLabel,
                Capacity = capacity,
                IsActive = true
            };
            await _db.VenueTables.AddAsync(custom, ct);
            await _db.SaveChangesAsync(ct);
            return VenueTableLabelHelper.ToDto(custom);
        }

        int nextNum = 1;
        VenueTable? reactivated = null;
        string label;
        while (true)
        {
            label = $"{defaultPrefix}-{nextNum:00}";
            var conflict = buTables.FirstOrDefault(t => t.Label.Equals(label, StringComparison.OrdinalIgnoreCase));
            if (conflict == null)
            {
                break;
            }
            if (!conflict.IsActive && conflict.VenueZoneId == zone.Id)
            {
                reactivated = conflict;
                break;
            }
            nextNum++;
        }

        if (reactivated != null)
        {
            reactivated.IsActive = true;
            reactivated.Capacity = capacity;
            reactivated.FloorStatus = VenueTableFloorStatus.Free;
            reactivated.SeatedAtUtc = null;
            reactivated.LastOrderAtUtc = null;
            reactivated.WaiterCallRequested = false;
            reactivated.BillRequested = false;
            reactivated.LockedByUserId = null;
            reactivated.LockedByName = null;
            reactivated.LockedUntilUtc = null;
            await _db.SaveChangesAsync(ct);
            return VenueTableLabelHelper.ToDto(reactivated);
        }

        var table = new VenueTable
        {
            BusinessUnitId = zone.BusinessUnitId,
            VenueZoneId = zone.Id,
            Label = label,
            Capacity = capacity,
            IsActive = true
        };
        await _db.VenueTables.AddAsync(table, ct);
        await _db.SaveChangesAsync(ct);

        return VenueTableLabelHelper.ToDto(table);
    }
}

public record AddBatchVenueTablesCommand(
    Guid VenueZoneId,
    int Count,
    string? Prefix,
    int Capacity,
    Guid ActorUserId
) : IRequest<List<VenueTableDto>>;

public class AddBatchVenueTablesCommandHandler : IRequestHandler<AddBatchVenueTablesCommand, List<VenueTableDto>>
{
    private readonly IMagiqueDbContext _db;
    private readonly ISecurityAuditService _audit;

    public AddBatchVenueTablesCommandHandler(IMagiqueDbContext db, ISecurityAuditService audit)
    {
        _db = db;
        _audit = audit;
    }

    public async Task<List<VenueTableDto>> Handle(AddBatchVenueTablesCommand request, CancellationToken ct)
    {
        if (request.Count < 1 || request.Count > 250)
            throw new ArgumentException("Please add between 1 and 250 tables per batch.");

        var zone = await _db.VenueZones.Include(z => z.Tables)
            .FirstOrDefaultAsync(z => z.Id == request.VenueZoneId && z.IsActive, ct)
            ?? throw new KeyNotFoundException("Venue zone not found.");

        if (zone.ZoneMode == VenueZoneMode.TableFree)
            throw new InvalidOperationException("Cannot add numbered tables to a Walk-In (table-free) zone.");

        var buTables = await _db.VenueTables
            .Where(t => t.BusinessUnitId == zone.BusinessUnitId)
            .ToListAsync(ct);
        var byLabel = buTables.GroupBy(t => t.Label, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(g => g.Key, g => g.First(), StringComparer.OrdinalIgnoreCase);

        string prefix = VenueTableLabelHelper.InferPrefix(zone, request.Prefix);
        int capacity = request.Capacity > 0 ? request.Capacity : 4;
        var created = new List<VenueTable>();
        int nextNum = 1;

        for (int i = 0; i < request.Count; i++)
        {
            while (true)
            {
                var candidate = $"{prefix}-{nextNum:00}";
                nextNum++;
                byLabel.TryGetValue(candidate, out var conflict);
                if (conflict == null)
                {
                    var tbl = new VenueTable
                    {
                        BusinessUnitId = zone.BusinessUnitId,
                        VenueZoneId = zone.Id,
                        Label = candidate,
                        Capacity = capacity,
                        IsActive = true
                    };
                    await _db.VenueTables.AddAsync(tbl, ct);
                    buTables.Add(tbl);
                    byLabel.Add(candidate, tbl);
                    created.Add(tbl);
                    break;
                }
                if (!conflict.IsActive && conflict.VenueZoneId == zone.Id)
                {
                    conflict.IsActive = true;
                    conflict.Capacity = capacity;
                    conflict.FloorStatus = VenueTableFloorStatus.Free;
                    conflict.SeatedAtUtc = null;
                    conflict.LastOrderAtUtc = null;
                    conflict.WaiterCallRequested = false;
                    conflict.BillRequested = false;
                    conflict.LockedByUserId = null;
                    conflict.LockedByName = null;
                    conflict.LockedUntilUtc = null;
                    created.Add(conflict);
                    break;
                }
            }
        }

        await _db.SaveChangesAsync(ct);

        var actor = await _db.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        var bu = await _db.BusinessUnits.AsNoTracking().FirstOrDefaultAsync(b => b.Id == zone.BusinessUnitId, ct);
        await _audit.LogAsync(
            action: "BAR_TABLES_ADDED",
            category: "BAR_INVENTORY",
            resource: "VenueZone",
            resourceId: zone.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: zone.BusinessUnitId,
            businessUnitName: bu?.Name,
            isSuccess: true,
            cancellationToken: ct);

        return created.OrderBy(t => VenueTableLabelHelper.NaturalSortKey(t.Label))
            .Select(VenueTableLabelHelper.ToDto)
            .ToList();
    }
}

public record ReduceVenueTablesResult(
    Guid VenueZoneId,
    int RemovedCount,
    int RemainingCount,
    List<string> RemovedLabels
);

public record ReduceVenueTablesCommand(
    Guid VenueZoneId,
    int? RemoveCount,
    List<Guid>? TableIds,
    Guid ActorUserId
) : IRequest<ReduceVenueTablesResult>;

public class ReduceVenueTablesCommandHandler : IRequestHandler<ReduceVenueTablesCommand, ReduceVenueTablesResult>
{
    private readonly IMagiqueDbContext _db;
    private readonly ISecurityAuditService _audit;

    public ReduceVenueTablesCommandHandler(IMagiqueDbContext db, ISecurityAuditService audit)
    {
        _db = db;
        _audit = audit;
    }

    public async Task<ReduceVenueTablesResult> Handle(ReduceVenueTablesCommand request, CancellationToken ct)
    {
        var zone = await _db.VenueZones.Include(z => z.Tables)
            .FirstOrDefaultAsync(z => z.Id == request.VenueZoneId && z.IsActive, ct)
            ?? throw new KeyNotFoundException("Venue zone not found.");

        var activeTables = zone.Tables.Where(t => t.IsActive).ToList();
        if (activeTables.Count == 0)
            throw new InvalidOperationException("This zone has no active tables to remove.");

        var activeTableIds = activeTables.Select(t => t.Id).ToList();
        var occupiedTableIds = new HashSet<Guid>(
            await _db.BarOrders.AsNoTracking()
                .Where(o => o.VenueTableId.HasValue &&
                            activeTableIds.Contains(o.VenueTableId.Value) &&
                            o.Status == BarOrderStatus.Open &&
                            o.PaymentStatus != BarPaymentStatus.Paid)
                .Select(o => o.VenueTableId!.Value)
                .Distinct()
                .ToListAsync(ct));

        List<VenueTable> targets;
        if (request.TableIds != null && request.TableIds.Count > 0)
        {
            var idSet = request.TableIds.ToHashSet();
            targets = activeTables.Where(t => idSet.Contains(t.Id)).ToList();
            if (targets.Count == 0)
                throw new ArgumentException("No matching active tables were found to remove.");

            var busyTargets = targets.Where(t => occupiedTableIds.Contains(t.Id)).Select(t => t.Label).ToList();
            if (busyTargets.Count > 0)
            {
                throw new InvalidOperationException(
                    $"Cannot remove table(s) with open unpaid tabs: {string.Join(", ", busyTargets)}. Close or move their bills first.");
            }
        }
        else
        {
            int count = request.RemoveCount ?? 0;
            if (count < 1)
                throw new ArgumentException("Specify how many tables to remove (at least 1).");

            var removable = activeTables
                .Where(t => !occupiedTableIds.Contains(t.Id))
                .OrderByDescending(t => VenueTableLabelHelper.NaturalSortKey(t.Label))
                .ToList();

            if (removable.Count < count)
            {
                throw new InvalidOperationException(
                    $"Only {removable.Count} idle table(s) can be removed right now ({occupiedTableIds.Count} table(s) have active open tabs).");
            }

            targets = removable.Take(count).ToList();
        }

        foreach (var table in targets)
        {
            table.IsActive = false;
            table.FloorStatus = VenueTableFloorStatus.Free;
            table.SeatedAtUtc = null;
            table.LastOrderAtUtc = null;
            table.WaiterCallRequested = false;
            table.BillRequested = false;
            table.ServiceRequestedAtUtc = null;
            table.LockedByUserId = null;
            table.LockedByName = null;
            table.LockedUntilUtc = null;
        }

        await _db.SaveChangesAsync(ct);

        var actor = await _db.Users.FirstOrDefaultAsync(u => u.Id == request.ActorUserId, ct);
        var bu = await _db.BusinessUnits.AsNoTracking().FirstOrDefaultAsync(b => b.Id == zone.BusinessUnitId, ct);
        await _audit.LogAsync(
            action: "BAR_TABLES_REDUCED",
            category: "BAR_INVENTORY",
            resource: "VenueZone",
            resourceId: zone.Code,
            actorUserId: actor?.Id,
            actorEmployeeCode: actor?.EmployeeCode,
            actorName: actor?.FullName,
            businessUnitId: zone.BusinessUnitId,
            businessUnitName: bu?.Name,
            isSuccess: true,
            cancellationToken: ct);

        return new ReduceVenueTablesResult(
            zone.Id,
            targets.Count,
            activeTables.Count - targets.Count,
            targets.OrderBy(t => VenueTableLabelHelper.NaturalSortKey(t.Label)).Select(t => t.Label).ToList());
    }
}

public record UpdateVenueZoneCommand(
    Guid ZoneId,
    bool? AllowGuestSelfOrder
) : IRequest<VenueZoneDto>;

public class UpdateVenueZoneCommandHandler : IRequestHandler<UpdateVenueZoneCommand, VenueZoneDto>
{
    private readonly IMagiqueDbContext _db;
    public UpdateVenueZoneCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<VenueZoneDto> Handle(UpdateVenueZoneCommand request, CancellationToken ct)
    {
        var zone = await _db.VenueZones.FirstOrDefaultAsync(z => z.Id == request.ZoneId, ct)
            ?? throw new KeyNotFoundException("Zone not found.");

        if (request.AllowGuestSelfOrder.HasValue)
            zone.AllowGuestSelfOrder = request.AllowGuestSelfOrder.Value;

        await _db.SaveChangesAsync(ct);

        return new VenueZoneDto(
            zone.Id, zone.Code, zone.Name, zone.PaymentMode.ToString(), zone.MaxTabLimitTzs,
            new List<VenueTableDto>(), zone.ZoneMode.ToString(), zone.AllowGuestSelfOrder);
    }
}

public record UpdateVenueTableCommand(
    Guid TableId,
    string? Label,
    int? Capacity,
    bool? IsActive
) : IRequest<VenueTableDto>;

public class UpdateVenueTableCommandHandler : IRequestHandler<UpdateVenueTableCommand, VenueTableDto>
{
    private readonly IMagiqueDbContext _db;
    public UpdateVenueTableCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<VenueTableDto> Handle(UpdateVenueTableCommand request, CancellationToken ct)
    {
        var table = await _db.VenueTables.FirstOrDefaultAsync(t => t.Id == request.TableId, ct)
            ?? throw new KeyNotFoundException("Table not found.");

        if (!string.IsNullOrWhiteSpace(request.Label))
        {
            var newLabel = request.Label.Trim();
            bool dup = await _db.VenueTables.AnyAsync(
                t => t.BusinessUnitId == table.BusinessUnitId && t.Id != table.Id && t.IsActive && t.Label.ToLower() == newLabel.ToLower(), ct);
            if (dup) throw new InvalidOperationException($"Table label '{newLabel}' already exists.");
            table.Label = newLabel;
        }
        if (request.Capacity.HasValue && request.Capacity.Value > 0)
            table.Capacity = request.Capacity.Value;
        if (request.IsActive.HasValue)
        {
            if (!request.IsActive.Value)
            {
                bool hasOpenTab = await _db.BarOrders.AsNoTracking().AnyAsync(
                    o => o.VenueTableId == table.Id &&
                         o.Status == BarOrderStatus.Open &&
                         o.PaymentStatus != BarPaymentStatus.Paid, ct);
                if (hasOpenTab)
                    throw new InvalidOperationException($"Cannot deactivate table '{table.Label}' while it has an open unpaid tab.");
                table.FloorStatus = VenueTableFloorStatus.Free;
                table.SeatedAtUtc = null;
                table.LastOrderAtUtc = null;
                table.WaiterCallRequested = false;
                table.BillRequested = false;
                table.LockedByUserId = null;
                table.LockedByName = null;
                table.LockedUntilUtc = null;
            }
            table.IsActive = request.IsActive.Value;
        }

        await _db.SaveChangesAsync(ct);

        return VenueTableLabelHelper.ToDto(table);
    }
}

public record UpdateTableFloorStateCommand(
    Guid TableId,
    string Action // MarkClean | AcknowledgeCalls | SetOccupied | SetFree
) : IRequest<VenueTableDto>;

public class UpdateTableFloorStateCommandHandler : IRequestHandler<UpdateTableFloorStateCommand, VenueTableDto>
{
    private readonly IMagiqueDbContext _db;
    public UpdateTableFloorStateCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<VenueTableDto> Handle(UpdateTableFloorStateCommand request, CancellationToken ct)
    {
        var table = await _db.VenueTables.FirstOrDefaultAsync(t => t.Id == request.TableId, ct)
            ?? throw new KeyNotFoundException("Table not found.");

        switch (request.Action.Trim().ToLowerInvariant())
        {
            case "markclean":
            case "setfree":
                table.FloorStatus = VenueTableFloorStatus.Free;
                table.SeatedAtUtc = null;
                table.LastOrderAtUtc = null;
                table.WaiterCallRequested = false;
                table.BillRequested = false;
                table.ServiceRequestedAtUtc = null;
                break;
            case "acknowledgecalls":
                table.WaiterCallRequested = false;
                table.BillRequested = false;
                table.ServiceRequestedAtUtc = null;
                break;
            case "setoccupied":
                table.FloorStatus = VenueTableFloorStatus.Occupied;
                table.SeatedAtUtc ??= DateTime.UtcNow;
                break;
        }

        await _db.SaveChangesAsync(ct);

        return new VenueTableDto(
            table.Id, table.VenueZoneId, table.Label, table.Capacity,
            table.FloorStatus == VenueTableFloorStatus.Occupied, null, 0m,
            table.FloorStatus.ToString(), table.SeatedAtUtc, table.LastOrderAtUtc,
            table.WaiterCallRequested, table.BillRequested, table.ServiceRequestedAtUtc, table.QrToken,
            new List<ActiveTabSummaryDto>());
    }
}

public record RaiseTableServicePingCommand(
    Guid TableId,
    string PingType // CallWaiter | RequestBill
) : IRequest<VenueTableDto>;

public class RaiseTableServicePingCommandHandler : IRequestHandler<RaiseTableServicePingCommand, VenueTableDto>
{
    private readonly IMagiqueDbContext _db;
    public RaiseTableServicePingCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<VenueTableDto> Handle(RaiseTableServicePingCommand request, CancellationToken ct)
    {
        var table = await _db.VenueTables.FirstOrDefaultAsync(t => t.Id == request.TableId, ct)
            ?? throw new KeyNotFoundException("Table not found.");

        if (request.PingType.Equals("RequestBill", StringComparison.OrdinalIgnoreCase))
            table.BillRequested = true;
        else
            table.WaiterCallRequested = true;

        table.ServiceRequestedAtUtc = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);

        return new VenueTableDto(
            table.Id, table.VenueZoneId, table.Label, table.Capacity,
            table.FloorStatus == VenueTableFloorStatus.Occupied, null, 0m,
            table.FloorStatus.ToString(), table.SeatedAtUtc, table.LastOrderAtUtc,
            table.WaiterCallRequested, table.BillRequested, table.ServiceRequestedAtUtc, table.QrToken,
            new List<ActiveTabSummaryDto>());
    }
}

public record MoveBarOrderTableCommand(
    Guid BarOrderId,
    Guid? TargetVenueTableId,
    string? TargetTabLabel,
    Guid ActorUserId
) : IRequest<BarOrderDto>;

public class MoveBarOrderTableCommandHandler : IRequestHandler<MoveBarOrderTableCommand, BarOrderDto>
{
    private readonly IMagiqueDbContext _db;
    public MoveBarOrderTableCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<BarOrderDto> Handle(MoveBarOrderTableCommand request, CancellationToken ct)
    {
        var order = await _db.BarOrders
            .Include(o => o.Items)
            .Include(o => o.Tickets).ThenInclude(t => t.BarStation)
            .FirstOrDefaultAsync(o => o.Id == request.BarOrderId, ct)
            ?? throw new KeyNotFoundException("Bar order not found.");

        if (order.Status == BarOrderStatus.Voided)
            throw new InvalidOperationException("Cannot move a voided order.");

        Guid? oldTableId = order.VenueTableId;

        VenueTable? targetTable = null;
        if (request.TargetVenueTableId.HasValue)
        {
            targetTable = await _db.VenueTables.FirstOrDefaultAsync(t => t.Id == request.TargetVenueTableId.Value, ct)
                ?? throw new KeyNotFoundException("Target table not found.");
        }

        order.VenueTableId = targetTable?.Id;
        if (!string.IsNullOrWhiteSpace(request.TargetTabLabel))
            order.TableOrTabLabel = request.TargetTabLabel.Trim();
        else if (targetTable != null)
            order.TableOrTabLabel = targetTable.Label;
        else
            order.TableOrTabLabel = "Walk-In Tab";

        order.UpdatedAt = DateTime.UtcNow;

        if (targetTable != null)
        {
            targetTable.FloorStatus = VenueTableFloorStatus.Occupied;
            targetTable.SeatedAtUtc ??= DateTime.UtcNow;
            targetTable.LastOrderAtUtc = DateTime.UtcNow;
        }

        if (oldTableId.HasValue && oldTableId != targetTable?.Id)
        {
            bool otherOpenOnOld = await _db.BarOrders.AnyAsync(
                o => o.Id != order.Id && o.VenueTableId == oldTableId.Value &&
                     o.Status == BarOrderStatus.Open && o.PaymentStatus != BarPaymentStatus.Paid, ct);
            if (!otherOpenOnOld)
            {
                var oldTable = await _db.VenueTables.FirstOrDefaultAsync(t => t.Id == oldTableId.Value, ct);
                if (oldTable != null)
                {
                    oldTable.FloorStatus = VenueTableFloorStatus.Free;
                    oldTable.SeatedAtUtc = null;
                    oldTable.LastOrderAtUtc = null;
                    oldTable.WaiterCallRequested = false;
                    oldTable.BillRequested = false;
                }
            }
        }

        await _db.SaveChangesAsync(ct);

        var itemDtos = order.Items.Select(i => new BarOrderItemDto(
            i.Id, i.BarStationId,
            order.Tickets.FirstOrDefault(t => t.Id == i.BarStationTicketId)?.BarStation?.Name ?? "Counter",
            i.BarStationTicketId, i.SaleMode.ToString(), i.ItemName, i.Quantity,
            i.UnitPriceTzs, i.LineTotalTzs, i.IsVoided)).ToList();

        var ticketDtos = order.Tickets.Select(t => new BarStationTicketDto(
            t.Id, t.TicketNumber, order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "",
            order.WaiterName ?? "", order.PaymentMode.ToString(), order.PaymentStatus.ToString(),
            t.BarStationId, t.BarStation?.Name ?? "Counter", t.Status.ToString(),
            t.IssuedByName, t.CreatedAt, t.IssuedAt,
            itemDtos.Where(i => i.BarStationTicketId == t.Id).ToList())).ToList();

        return new BarOrderDto(
            order.Id, order.ReceiptNumber ?? order.OrderNumber, order.TableOrTabLabel ?? "", order.WaiterName ?? "",
            order.PaymentMode.ToString(), order.PaymentStatus.ToString(), order.Status.ToString(),
            order.TotalAmountTzs, order.PaidAmountTzs,
            Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs),
            order.CreatedAt, itemDtos, ticketDtos,
            order.VenueTableId, order.BarGuestProfileId, order.AppliedVoucherCode, order.DiscountTzs);
    }
}
