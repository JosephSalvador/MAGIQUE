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
    string? RegisteredByName = null,
    AssetClass AssetClass = AssetClass.MediaAndProduction,
    DepreciationMethod DepreciationMethod = DepreciationMethod.StraightLine,
    int UsefulLifeMonths = 36,
    decimal SalvageValueTzs = 0.0m,
    string? ClassAttributesJson = null
) : IRequest<AssetItemDto>;

public class QuickRegisterAssetCommandHandler : IRequestHandler<QuickRegisterAssetCommand, AssetItemDto>
{
    /// <summary>
    /// Numbers 1..100 are reserved for pre-printed/legacy stickers and system migration.
    /// Auto-generated system tags begin at 101 (e.g. MQ-0101, MQ-FUR-101).
    /// </summary>
    public const int ReservedTagFloor = 100;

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

        // Always generate authoritative system tags starting past ReservedTagFloor (101+).
        var existingTags = await _dbContext.Assets
            .Select(a => a.ShortTag.ToUpper())
            .ToListAsync(cancellationToken);
        var existingSet = new HashSet<string>(existingTags, StringComparer.OrdinalIgnoreCase);

        int maxSeq = ReservedTagFloor;
        foreach (var t in existingTags)
        {
            var lastDash = t.LastIndexOf('-');
            if (lastDash >= 0 && lastDash + 1 < t.Length && int.TryParse(t[(lastDash + 1)..], out int parsed))
            {
                if (parsed > maxSeq) maxSeq = parsed;
            }
        }

        var lettersOnly = new string(request.Category.Where(char.IsLetter).ToArray()).ToUpperInvariant();
        var catPrefix = lettersOnly.Length >= 3 ? lettersOnly[..3] : "BLK";

        int seq = maxSeq + 1;
        string shortTag;
        while (true)
        {
            shortTag = request.TrackingType == AssetTrackingType.BulkQuantity
                ? $"MQ-{catPrefix}-{seq:D3}"
                : $"MQ-{seq:D4}";

            if (!existingSet.Contains(shortTag))
            {
                break;
            }
            seq++;
        }

        var assetCode = $"AST-{shortTag}";
        int qty = Math.Max(1, request.TotalQuantity);
        var assetClass = Enum.IsDefined(typeof(AssetClass), request.AssetClass)
            ? request.AssetClass
            : (request.TrackingType == AssetTrackingType.BulkQuantity
                ? AssetClass.BulkAndConsumables
                : AssetClass.MediaAndProduction);
        var depreciationMethod = Enum.IsDefined(typeof(DepreciationMethod), request.DepreciationMethod)
            ? request.DepreciationMethod
            : DepreciationMethod.StraightLine;
        int usefulLifeMonths = request.UsefulLifeMonths > 0 ? request.UsefulLifeMonths : 36;
        decimal salvageValueTzs = Math.Clamp(request.SalvageValueTzs, 0m, Math.Max(0m, request.ValueTzs));

        var asset = new AssetItem
        {
            BusinessUnitId = business.Id,
            BusinessUnitName = business.Name,
            OfficeLocation = string.IsNullOrWhiteSpace(request.OfficeLocation) ? business.OfficeLocation : request.OfficeLocation.Trim(),
            Code = assetCode,
            ShortTag = shortTag,
            AssetClass = assetClass,
            TrackingType = request.TrackingType,
            Name = request.Name.Trim(),
            SerialNumber = string.IsNullOrWhiteSpace(request.SerialNumber) ? "N/A" : request.SerialNumber.Trim(),
            Category = request.Category.Trim(),
            Status = AssetStatus.Available,
            ValueTzs = request.ValueTzs,
            CurrentBookValueTzs = request.ValueTzs,
            SalvageValueTzs = salvageValueTzs,
            UsefulLifeMonths = usefulLifeMonths,
            DepreciationMethod = depreciationMethod,
            ClassAttributesJson = string.IsNullOrWhiteSpace(request.ClassAttributesJson) ? null : request.ClassAttributesJson.Trim(),
            TotalQuantity = request.TrackingType == AssetTrackingType.BulkQuantity ? qty : 1,
            AvailableQuantity = request.TrackingType == AssetTrackingType.BulkQuantity ? qty : 1,
            StorageLocationNote = string.IsNullOrWhiteSpace(request.StorageLocationNote) ? null : request.StorageLocationNote.Trim(),
            ConditionNotes = string.IsNullOrWhiteSpace(request.ConditionNotes) ? null : request.ConditionNotes.Trim(),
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
