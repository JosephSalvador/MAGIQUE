using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record UpdateAssetCommand(
    Guid AssetId,
    string Name,
    string? SerialNumber,
    string Category,
    decimal ValueTzs,
    string? StorageLocationNote = null,
    AssetTrackingType? TrackingType = null,
    AssetClass? AssetClass = null,
    string? ClassAttributesJson = null,
    int? TotalQuantity = null,
    decimal? SalvageValueTzs = null,
    int? UsefulLifeMonths = null,
    Guid? UpdatedByUserId = null,
    string? UpdatedByName = null
) : IRequest<AssetItemDto>;

public class UpdateAssetCommandHandler : IRequestHandler<UpdateAssetCommand, AssetItemDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public UpdateAssetCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<AssetItemDto> Handle(UpdateAssetCommand request, CancellationToken cancellationToken)
    {
        var asset = await _dbContext.Assets
            .FirstOrDefaultAsync(a => a.Id == request.AssetId && !a.IsDeleted, cancellationToken);

        if (asset == null)
        {
            throw new KeyNotFoundException($"Asset with ID '{request.AssetId}' not found.");
        }

        asset.Name = request.Name.Trim();
        if (request.SerialNumber != null)
        {
            asset.SerialNumber = string.IsNullOrWhiteSpace(request.SerialNumber) ? "N/A" : request.SerialNumber.Trim();
        }
        asset.Category = request.Category.Trim();
        asset.ValueTzs = request.ValueTzs;
        if (request.StorageLocationNote != null)
        {
            asset.StorageLocationNote = request.StorageLocationNote.Trim();
        }
        if (request.TrackingType.HasValue)
        {
            asset.TrackingType = request.TrackingType.Value;
        }
        if (request.AssetClass.HasValue)
        {
            asset.AssetClass = request.AssetClass.Value;
        }
        if (request.ClassAttributesJson != null)
        {
            asset.ClassAttributesJson = request.ClassAttributesJson;
        }
        if (request.TotalQuantity.HasValue && request.TotalQuantity.Value >= 1)
        {
            int oldTotal = asset.TotalQuantity;
            int newTotal = request.TotalQuantity.Value;
            asset.TotalQuantity = newTotal;
            if (asset.TrackingType == AssetTrackingType.BulkQuantity)
            {
                asset.AvailableQuantity = Math.Clamp(asset.AvailableQuantity + (newTotal - oldTotal), 0, newTotal);
            }
        }
        if (request.SalvageValueTzs.HasValue)
        {
            asset.SalvageValueTzs = request.SalvageValueTzs.Value;
        }
        if (request.UsefulLifeMonths.HasValue && request.UsefulLifeMonths.Value >= 1)
        {
            asset.UsefulLifeMonths = request.UsefulLifeMonths.Value;
        }

        // Re-calculate current book value
        asset.CurrentBookValueTzs = Math.Clamp(asset.ValueTzs - asset.AccumulatedDepreciationTzs, 0, asset.ValueTzs);
        asset.UpdatedAt = DateTime.UtcNow;

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "ASSET_UPDATED",
            category: "ASSETS",
            resource: "AssetItem",
            resourceId: asset.Id.ToString(),
            actorUserId: request.UpdatedByUserId,
            actorName: request.UpdatedByName ?? "StoreManager",
            businessUnitId: asset.BusinessUnitId,
            businessUnitName: asset.BusinessUnitName,
            metadataJson: $"{{\"shortTag\":\"{asset.ShortTag}\",\"name\":\"{asset.Name}\",\"val\":{asset.ValueTzs}}}",
            cancellationToken: cancellationToken);

        return asset.ToDto();
    }
}
