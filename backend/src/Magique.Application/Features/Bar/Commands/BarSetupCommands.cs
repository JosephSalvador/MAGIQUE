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

        int countToCreate = Math.Clamp(request.TableCount, 0, 50);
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

        int nextNum = zone.Tables.Count + 1;
        string defaultPrefix = zone.Name.Contains("VIP", StringComparison.OrdinalIgnoreCase) ? "VIP" : "T";
        string label = string.IsNullOrWhiteSpace(request.Label)
            ? $"{defaultPrefix}-{nextNum:00}"
            : request.Label.Trim();

        while (zone.Tables.Any(t => t.Label.Equals(label, StringComparison.OrdinalIgnoreCase)))
        {
            nextNum++;
            label = $"{defaultPrefix}-{nextNum:00}";
        }

        var table = new VenueTable
        {
            BusinessUnitId = zone.BusinessUnitId,
            VenueZoneId = zone.Id,
            Label = label,
            Capacity = request.Capacity > 0 ? request.Capacity : 4,
            IsActive = true
        };
        await _db.VenueTables.AddAsync(table, ct);
        await _db.SaveChangesAsync(ct);

        return new VenueTableDto(
            table.Id, table.VenueZoneId, table.Label, table.Capacity, false, null, 0m,
            table.FloorStatus.ToString(), table.SeatedAtUtc, table.LastOrderAtUtc,
            table.WaiterCallRequested, table.BillRequested, table.ServiceRequestedAtUtc, table.QrToken,
            new List<ActiveTabSummaryDto>());
    }
}

public record AddVenueTablesCommand(
    Guid VenueZoneId,
    int Count,
    string? Prefix,
    int Capacity
) : IRequest<List<VenueTableDto>>;

public class AddVenueTablesCommandHandler : IRequestHandler<AddVenueTablesCommand, List<VenueTableDto>>
{
    private readonly IMagiqueDbContext _db;
    public AddVenueTablesCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<List<VenueTableDto>> Handle(AddVenueTablesCommand request, CancellationToken ct)
    {
        if (request.Count is < 1 or > 40)
            throw new InvalidOperationException("Add between 1 and 40 tables at a time.");

        var zone = await _db.VenueZones.AsNoTracking()
            .FirstOrDefaultAsync(z => z.Id == request.VenueZoneId && z.IsActive, ct)
            ?? throw new KeyNotFoundException("Venue zone not found.");
        if (zone.ZoneMode == VenueZoneMode.TableFree)
            throw new InvalidOperationException("This zone is configured for walk-in service, not tables.");

        var prefix = string.IsNullOrWhiteSpace(request.Prefix)
            ? (zone.Name.Contains("VIP", StringComparison.OrdinalIgnoreCase) ? "VIP" : "T")
            : new string(request.Prefix.Trim().Where(char.IsLetterOrDigit).Take(8).ToArray()).ToUpperInvariant();
        if (string.IsNullOrWhiteSpace(prefix))
            throw new InvalidOperationException("Enter a short table prefix, such as T or VIP.");

        var usedLabels = new HashSet<string>(await _db.VenueTables
            .Where(t => t.BusinessUnitId == zone.BusinessUnitId)
            .Select(t => t.Label).ToListAsync(ct), StringComparer.OrdinalIgnoreCase);
        var added = new List<VenueTable>(request.Count);
        var nextNumber = 1;
        while (added.Count < request.Count)
        {
            var label = $"{prefix}-{nextNumber++:00}";
            if (!usedLabels.Add(label)) continue;
            added.Add(new VenueTable
            {
                BusinessUnitId = zone.BusinessUnitId,
                VenueZoneId = zone.Id,
                Label = label,
                Capacity = request.Capacity is >= 1 and <= 30 ? request.Capacity : 4,
                IsActive = true
            });
        }

        _db.VenueTables.AddRange(added);
        await _db.SaveChangesAsync(ct);
        return added.Select(t => new VenueTableDto(
            t.Id, t.VenueZoneId, t.Label, t.Capacity, false, null, 0m,
            t.FloorStatus.ToString(), t.SeatedAtUtc, t.LastOrderAtUtc,
            t.WaiterCallRequested, t.BillRequested, t.ServiceRequestedAtUtc, t.QrToken,
            new List<ActiveTabSummaryDto>())).ToList();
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
                t => t.BusinessUnitId == table.BusinessUnitId && t.Id != table.Id && t.Label.ToLower() == newLabel.ToLower(), ct);
            if (dup) throw new InvalidOperationException($"Table label '{newLabel}' already exists.");
            table.Label = newLabel;
        }
        if (request.Capacity.HasValue && request.Capacity.Value > 0)
            table.Capacity = request.Capacity.Value;
        if (request.IsActive.HasValue)
            table.IsActive = request.IsActive.Value;

        await _db.SaveChangesAsync(ct);

        return new VenueTableDto(
            table.Id, table.VenueZoneId, table.Label, table.Capacity, false, null, 0m,
            table.FloorStatus.ToString(), table.SeatedAtUtc, table.LastOrderAtUtc,
            table.WaiterCallRequested, table.BillRequested, table.ServiceRequestedAtUtc, table.QrToken,
            new List<ActiveTabSummaryDto>());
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
            t.Id, t.TicketNumber, order.Id, order.OrderNumber, order.TableOrTabLabel ?? "",
            order.WaiterName ?? "", order.PaymentMode.ToString(), order.PaymentStatus.ToString(),
            t.BarStationId, t.BarStation?.Name ?? "Counter", t.Status.ToString(),
            t.IssuedByName, t.CreatedAt, t.IssuedAt,
            itemDtos.Where(i => i.BarStationTicketId == t.Id).ToList())).ToList();

        return new BarOrderDto(
            order.Id, order.OrderNumber, order.TableOrTabLabel ?? "", order.WaiterName ?? "",
            order.PaymentMode.ToString(), order.PaymentStatus.ToString(), order.Status.ToString(),
            order.TotalAmountTzs, order.PaidAmountTzs,
            Math.Max(0m, order.TotalAmountTzs - order.DiscountTzs - order.PaidAmountTzs),
            order.CreatedAt, itemDtos, ticketDtos,
            order.VenueTableId, order.BarGuestProfileId, order.AppliedVoucherCode, order.DiscountTzs);
    }
}
