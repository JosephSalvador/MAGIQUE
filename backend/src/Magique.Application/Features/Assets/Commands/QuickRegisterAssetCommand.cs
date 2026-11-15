using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record QuickRegisterAssetCommand(
    Guid BusinessUnitId,
    string Name,
    string? SerialNumber,
    string Category,
    decimal ValueTzs,
    string OfficeLocation,
    AssetTrackingType TrackingType = AssetTrackingType.Serialized,
    int TotalQuantity = 1,
    string? StorageLocationNote = null,
    string? CustomShortTag = null,
    string? ConditionNotes = null,
    string? MasterPhotoUrl = null,
    string? MasterPhotoSha256 = null,
    Guid? RegisteredByUserId = null,
    string? RegisteredByName = null
) : IRequest<AssetItemDto>;

public class QuickRegisterAssetCommandHandler : IRequestHandler<QuickRegisterAssetCommand, AssetItemDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public QuickRegisterAssetCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<AssetItemDto> Handle(QuickRegisterAssetCommand request, CancellationToken cancellationToken)
    {
        var business = await _dbContext.BusinessUnits
            .FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, cancellationToken);

        if (business == null)
        {
            throw new ArgumentException($"Business unit with ID '{request.BusinessUnitId}' not found.");
        }

        string shortTag;
        if (!string.IsNullOrWhiteSpace(request.CustomShortTag))
        {
            shortTag = request.CustomShortTag.Trim().ToUpperInvariant();
            bool tagExists = await _dbContext.Assets.AnyAsync(a => a.ShortTag.ToUpper() == shortTag, cancellationToken);
            if (tagExists)
            {
                throw new InvalidOperationException($"Asset short tag '{shortTag}' is already registered.");
            }
        }
        else
        {
            // Auto-generate compact short tag
            int count = await _dbContext.Assets.CountAsync(cancellationToken);
            if (request.TrackingType == AssetTrackingType.BulkQuantity)
            {
                var catPrefix = request.Category.Length >= 3 ? request.Category.Substring(0, 3).ToUpperInvariant() : "BLK";
                shortTag = $"MQ-{catPrefix}-{(count + 1):D2}";
            }
            else
            {
                shortTag = $"MQ-{(count + 1):D4}";
            }

            // Ensure uniqueness
            while (await _dbContext.Assets.AnyAsync(a => a.ShortTag.ToUpper() == shortTag, cancellationToken))
            {
                count++;
                shortTag = request.TrackingType == AssetTrackingType.BulkQuantity
                    ? $"MQ-BLK-{count:D2}"
                    : $"MQ-{count:D4}";
            }
        }

        var assetCode = $"AST-{shortTag}";
        int qty = Math.Max(1, request.TotalQuantity);

        var asset = new AssetItem
        {
            BusinessUnitId = business.Id,
            BusinessUnitName = business.Name,
            OfficeLocation = string.IsNullOrWhiteSpace(request.OfficeLocation) ? business.OfficeLocation : request.OfficeLocation.Trim(),
            Code = assetCode,
            ShortTag = shortTag,
            TrackingType = request.TrackingType,
            Name = request.Name.Trim(),
            SerialNumber = string.IsNullOrWhiteSpace(request.SerialNumber) ? "N/A" : request.SerialNumber.Trim(),
            Category = request.Category.Trim(),
            Status = AssetStatus.Available,
            ValueTzs = request.ValueTzs,
            TotalQuantity = request.TrackingType == AssetTrackingType.BulkQuantity ? qty : 1,
            AvailableQuantity = request.TrackingType == AssetTrackingType.BulkQuantity ? qty : 1,
            StorageLocationNote = request.StorageLocationNote,
            ConditionNotes = request.ConditionNotes,
            MasterPhotoUrl = request.MasterPhotoUrl,
            MasterPhotoSha256 = request.MasterPhotoSha256
        };

        await _dbContext.Assets.AddAsync(asset, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        // Tamper-evident SHA-256 audit log
        await _auditService.LogAsync(
            action: "ASSET_REGISTERED",
            category: "ASSETS",
            resource: "AssetItem",
            resourceId: asset.Id.ToString(),
            actorUserId: request.RegisteredByUserId,
            actorName: request.RegisteredByName ?? "StoreKeeper",
            businessUnitId: business.Id,
            businessUnitName: business.Name,
            metadataJson: $"{{\"shortTag\":\"{asset.ShortTag}\",\"trackingType\":\"{asset.TrackingType}\",\"qty\":{asset.TotalQuantity},\"val\":{asset.ValueTzs}}}",
            cancellationToken: cancellationToken);

        return asset.ToDto();
    }
}
