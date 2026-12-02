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
            payMode = BarPaymentMode.PayFirst;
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
    Guid ActorUserId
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
            payMode = BarPaymentMode.PayFirst;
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
            MaxTabLimitTzs = request.MaxTabLimitTzs,
            IsActive = true
        };

        if (existingZone == null)
        {
            await _db.VenueZones.AddAsync(zone, ct);
        }

        int startIdx = zone.Tables.Count + 1;
        string prefix = string.IsNullOrWhiteSpace(request.TablePrefix)
            ? (zone.Name.Length >= 3 ? zone.Name.Substring(0, 3).ToUpperInvariant() : "TBL")
            : request.TablePrefix.Trim().ToUpperInvariant();

        int countToCreate = Math.Clamp(request.TableCount, 0, 50);
        for (int i = 0; i < countToCreate; i++)
        {
            var tbl = new VenueTable
            {
                BusinessUnitId = bu.Id,
                VenueZoneId = zone.Id,
                Label = $"{prefix}-{startIdx + i:00}",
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
                .Select(t => new VenueTableDto(t.Id, t.VenueZoneId, t.Label, t.Capacity, false, null, 0m))
                .ToList());
    }
}
