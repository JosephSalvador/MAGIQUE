using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record CheckinAssetCommand(
    string AssetCode,
    Guid StoreKeeperUserId,
    bool IsDamaged,
    string? DamageDescription = null,
    decimal? EstimatedRepairCostTzs = null,
    string? DamagePhotoUrl = null,
    string? DamagePhotoSha256 = null,
    string? Pin = null
) : IRequest<CheckinAssetResponse>;

public class CheckinAssetCommandHandler : IRequestHandler<CheckinAssetCommand, CheckinAssetResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public CheckinAssetCommandHandler(IMagiqueDbContext dbContext, IStepUpPinVerifier? pinVerifier = null)
    {
        _dbContext = dbContext;
        _pinVerifier = pinVerifier;
    }

    public async Task<CheckinAssetResponse> Handle(CheckinAssetCommand request, CancellationToken cancellationToken)
    {
        var cleanCode = request.AssetCode.Trim().ToUpperInvariant();
        var asset = await _dbContext.Assets.FirstOrDefaultAsync(a => a.Code.ToUpper() == cleanCode, cancellationToken);
        if (asset == null)
        {
            return new CheckinAssetResponse(false, $"Asset with code '{request.AssetCode}' was not found.", request.AssetCode, AssetStatus.Available, false, null);
        }

        if (asset.Status != AssetStatus.InUse)
        {
            return new CheckinAssetResponse(false, $"Asset '{asset.Name}' is not currently marked as In Use (Current status: {asset.Status}).", asset.Code, asset.Status, false, null);
        }

        var storeKeeper = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.StoreKeeperUserId, cancellationToken);
        if (storeKeeper == null)
        {
            return new CheckinAssetResponse(false, "Store Keeper account not found.", asset.Code, asset.Status, false, null);
        }

        if (_pinVerifier != null && !string.IsNullOrWhiteSpace(request.Pin))
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.StoreKeeperUserId,
                pin: request.Pin,
                actionName: request.IsDamaged ? "ASSET_CHECKIN_DAMAGED" : "ASSET_CHECKIN_CLEAN",
                category: "ASSETS",
                resource: "AssetItem",
                resourceId: asset.Code,
                notes: request.IsDamaged ? request.DamageDescription : "Clean return to store",
                additionalMetadata: new Dictionary<string, object>
                {
                    ["AssetCode"] = asset.Code,
                    ["AssetName"] = asset.Name,
                    ["IsDamaged"] = request.IsDamaged,
                    ["EstimatedRepairCostTzs"] = request.EstimatedRepairCostTzs ?? 0
                },
                cancellationToken: cancellationToken);
        }

        // Find active open checkout log
        var openCheckout = await _dbContext.AssetCheckoutLogs
            .Where(l => l.AssetId == asset.Id && l.ReturnedAt == null)
            .OrderByDescending(l => l.CheckedOutAt)
            .FirstOrDefaultAsync(cancellationToken);

        if (!request.IsDamaged)
        {
            // Scenario A: Clean Return
            asset.ReturnToStore(false, null);
            openCheckout?.MarkReturnedClean(storeKeeper.Id, storeKeeper.FullName);

            // Update linked request if any
            if (openCheckout?.RequestId.HasValue == true)
            {
                var req = await _dbContext.AssetRequests.FirstOrDefaultAsync(r => r.Id == openCheckout.RequestId.Value, cancellationToken);
                req?.MarkReturned();
            }

            await _dbContext.SaveChangesAsync(cancellationToken);
            return new CheckinAssetResponse(true, $"Asset {asset.Name} returned in good order. Custody liability cleared.", asset.Code, AssetStatus.Available, false, null);
        }
        else
        {
            // Scenario B: Exception Return (Damaged / Swapped Gear)
            if (string.IsNullOrWhiteSpace(request.DamageDescription))
            {
                return new CheckinAssetResponse(false, "Exception return requires a detailed damage description.", asset.Code, asset.Status, false, null);
            }

            decimal cost = request.EstimatedRepairCostTzs ?? 0;
            asset.ReturnToStore(true, request.DamageDescription);

            openCheckout?.MarkReturnedWithDamage(
                storeKeeper.Id,
                storeKeeper.FullName,
                request.DamagePhotoUrl ?? string.Empty,
                request.DamagePhotoSha256 ?? string.Empty,
                request.DamageDescription,
                cost
            );

            // Update linked request if any
            if (openCheckout?.RequestId.HasValue == true)
            {
                var req = await _dbContext.AssetRequests.FirstOrDefaultAsync(r => r.Id == openCheckout.RequestId.Value, cancellationToken);
                req?.MarkReturned();
            }

            await _dbContext.SaveChangesAsync(cancellationToken);

            string borrowerName = openCheckout?.BorrowerName ?? "Borrower";
            return new CheckinAssetResponse(
                true,
                $"DAMAGE FLAGGED: Incident logged for {asset.Name}. Damage photos recorded. Incident liability of {cost:N0} TZS charged to {borrowerName}.",
                asset.Code,
                AssetStatus.Damaged,
                true,
                cost
            );
        }
    }
}
