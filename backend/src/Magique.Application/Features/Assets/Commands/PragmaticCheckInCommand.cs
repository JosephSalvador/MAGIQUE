using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record PragmaticCheckInCommand(
    string AssetTagOrCode,
    Guid StoreKeeperUserId,
    string? StoreKeeperName = null,
    int QuantityReturned = 1,
    bool IsDamaged = false,
    string? DamageNotes = null,
    string? DamagePhotoUrl = null,
    decimal? EstimatedCostTzs = null,
    bool BillToCustodian = false
) : IRequest<PragmaticCheckInResponse>;

public class PragmaticCheckInCommandHandler : IRequestHandler<PragmaticCheckInCommand, PragmaticCheckInResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public PragmaticCheckInCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<PragmaticCheckInResponse> Handle(PragmaticCheckInCommand request, CancellationToken cancellationToken)
    {
        var cleanQuery = request.AssetTagOrCode.Trim().ToUpperInvariant();
        var asset = await _dbContext.Assets
            .FirstOrDefaultAsync(a => a.ShortTag.ToUpper() == cleanQuery || a.Code.ToUpper() == cleanQuery, cancellationToken);

        if (asset == null)
        {
            return new PragmaticCheckInResponse(
                IsSuccess: false,
                Message: $"Asset '{request.AssetTagOrCode}' not found.",
                ShortTag: request.AssetTagOrCode,
                AssetName: string.Empty,
                AvailableQuantity: 0,
                FinalStatus: AssetStatus.Available,
                DamagePendingAssessment: false
            );
        }

        var storeKeeper = await _dbContext.Users
            .FirstOrDefaultAsync(u => u.Id == request.StoreKeeperUserId, cancellationToken);

        var keeperName = storeKeeper?.FullName ?? request.StoreKeeperName ?? "Store Keeper";

        int qtyReturned = Math.Max(1, request.QuantityReturned);

        // Update asset domain state
        asset.ReturnFromDispatch(qtyReturned, request.IsDamaged, request.DamageNotes, request.DamagePhotoUrl);

        // Find active checkout log to close
        var activeLog = await _dbContext.AssetCheckoutLogs
            .Where(l => l.AssetId == asset.Id && l.ReturnedAt == null)
            .OrderByDescending(l => l.CheckedOutAt)
            .FirstOrDefaultAsync(cancellationToken);

        if (activeLog != null)
        {
            if (request.IsDamaged)
            {
                activeLog.MarkReturnedWithDamage(
                    request.StoreKeeperUserId,
                    keeperName,
                    request.DamagePhotoUrl,
                    null,
                    request.DamageNotes ?? "Damaged on return",
                    request.EstimatedCostTzs,
                    request.BillToCustodian,
                    qtyReturned
                );
            }
            else
            {
                activeLog.MarkReturnedClean(request.StoreKeeperUserId, keeperName, qtyReturned);
            }
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        // Audit Log
        if (request.IsDamaged)
        {
            await _auditService.LogAsync(
                action: "ASSET_RETURNED_DAMAGED",
                category: "ASSETS",
                resource: "AssetItem",
                resourceId: asset.Id.ToString(),
                actorUserId: request.StoreKeeperUserId,
                actorName: keeperName,
                businessUnitId: asset.BusinessUnitId,
                businessUnitName: asset.BusinessUnitName,
                metadataJson: $"{{\"shortTag\":\"{asset.ShortTag}\",\"notes\":\"{request.DamageNotes}\",\"pendingAssessment\":true,\"billedToCustodian\":{request.BillToCustodian}}}",
                cancellationToken: cancellationToken);
        }
        else
        {
            await _auditService.LogAsync(
                action: "ASSET_CHECKED_IN",
                category: "ASSETS",
                resource: "AssetItem",
                resourceId: asset.Id.ToString(),
                actorUserId: request.StoreKeeperUserId,
                actorName: keeperName,
                businessUnitId: asset.BusinessUnitId,
                businessUnitName: asset.BusinessUnitName,
                metadataJson: $"{{\"shortTag\":\"{asset.ShortTag}\",\"qtyReturned\":{qtyReturned},\"availableQty\":{asset.AvailableQuantity}}}",
                cancellationToken: cancellationToken);
        }

        var message = request.IsDamaged
            ? $"Asset {asset.Name} ({asset.ShortTag}) checked in with damage. Status set to Workshop Repair (assessment pending)."
            : $"Asset {asset.Name} ({asset.ShortTag}) returned in good condition. Available: {asset.AvailableQuantity}/{asset.TotalQuantity}.";

        return new PragmaticCheckInResponse(
            IsSuccess: true,
            Message: message,
            ShortTag: asset.ShortTag,
            AssetName: asset.Name,
            AvailableQuantity: asset.AvailableQuantity,
            FinalStatus: asset.Status,
            DamagePendingAssessment: asset.DamagePendingAssessment
        );
    }
}
