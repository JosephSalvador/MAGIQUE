using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record LogAssetMaintenanceCommand(
    Guid AssetId,
    string TaskDescription,
    string TechnicianName,
    decimal CostTzs,
    DateTime? NextServiceDueDate = null,
    string? InvoiceRef = null,
    Guid? ActorUserId = null,
    string? ActorName = null
) : IRequest<AssetItemDto>;

public class LogAssetMaintenanceCommandHandler : IRequestHandler<LogAssetMaintenanceCommand, AssetItemDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public LogAssetMaintenanceCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<AssetItemDto> Handle(LogAssetMaintenanceCommand request, CancellationToken cancellationToken)
    {
        var asset = await _dbContext.Assets
            .FirstOrDefaultAsync(a => a.Id == request.AssetId && !a.IsDeleted, cancellationToken);

        if (asset == null)
        {
            throw new KeyNotFoundException($"Asset with ID '{request.AssetId}' not found.");
        }

        asset.LastRepairCostTzs = request.CostTzs;
        asset.LastRepairInvoiceRef = request.InvoiceRef?.Trim();
        asset.UpdatedAt = DateTime.UtcNow;

        if (request.CostTzs > 0)
        {
            // Record lifetime repair maintenance
            asset.DamagePendingAssessment = false;
        }

        var count = await _dbContext.AssetMaintenanceIncidents.CountAsync(cancellationToken);
        var incident = new AssetMaintenanceIncident
        {
            IncidentCode = $"MNT-{DateTime.UtcNow.Year}-{(count + 1):D4}",
            BusinessUnitId = asset.BusinessUnitId,
            AssetItemId = asset.Id,
            Status = MaintenanceIncidentStatus.Repaired,
            DamageDescription = request.TaskDescription.Trim(),
            ActualRepairCostTzs = request.CostTzs,
            RepairInvoiceRef = request.InvoiceRef?.Trim(),
            ResolutionNotes = $"Completed by {request.TechnicianName.Trim()}",
            ReportedAt = DateTime.UtcNow,
            SettledAt = DateTime.UtcNow,
            ReportedByUserId = request.ActorUserId,
            SettledByUserId = request.ActorUserId,
        };
        _dbContext.AssetMaintenanceIncidents.Add(incident);

        if (request.NextServiceDueDate.HasValue)
        {
            var schedule = await _dbContext.PreventiveMaintenanceSchedules
                .FirstOrDefaultAsync(s => s.AssetItemId == asset.Id && s.IsActive, cancellationToken);

            if (schedule == null)
            {
                schedule = new PreventiveMaintenanceSchedule
                {
                    AssetItemId = asset.Id,
                    TaskTitle = request.TaskDescription.Trim(),
                    LastCompletedDate = DateTime.UtcNow,
                    NextDueDate = request.NextServiceDueDate.Value,
                    EstimatedCostTzs = request.CostTzs,
                    AssignedFundiName = request.TechnicianName.Trim(),
                    IsActive = true
                };
                _dbContext.PreventiveMaintenanceSchedules.Add(schedule);
            }
            else
            {
                schedule.LastCompletedDate = DateTime.UtcNow;
                schedule.NextDueDate = request.NextServiceDueDate.Value;
                schedule.AssignedFundiName = request.TechnicianName.Trim();
                schedule.EstimatedCostTzs = request.CostTzs;
            }
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "ASSET_MAINTENANCE_LOGGED",
            category: "ASSETS",
            resource: "AssetItem",
            resourceId: asset.Id.ToString(),
            actorUserId: request.ActorUserId,
            actorName: request.ActorName ?? "Technician",
            businessUnitId: asset.BusinessUnitId,
            businessUnitName: asset.BusinessUnitName,
            metadataJson: $"{{\"task\":\"{request.TaskDescription}\",\"tech\":\"{request.TechnicianName}\",\"cost\":{request.CostTzs}}}",
            cancellationToken: cancellationToken);

        return asset.ToDto();
    }
}
