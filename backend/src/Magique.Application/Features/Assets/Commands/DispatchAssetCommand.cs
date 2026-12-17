using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record DispatchAssetCommand(
    string AssetTagOrCode,
    Guid CustodianUserId,
    CheckoutPurposeType Purpose,
    string? ProjectName = null,
    int Quantity = 1,
    string? DispatchNotes = null,
    Guid? StoreKeeperUserId = null,
    string? StoreKeeperName = null,
    DateTime? ExpectedReturnAtUtc = null,
    string? DurationLabel = null
) : IRequest<DispatchAssetResponse>;

public class DispatchAssetCommandHandler : IRequestHandler<DispatchAssetCommand, DispatchAssetResponse>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;

    public DispatchAssetCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService)
    {
        _dbContext = dbContext;
        _auditService = auditService;
    }

    public async Task<DispatchAssetResponse> Handle(DispatchAssetCommand request, CancellationToken cancellationToken)
    {
        var cleanQuery = request.AssetTagOrCode.Trim().ToUpperInvariant();
        var asset = await _dbContext.Assets
            .FirstOrDefaultAsync(a => a.ShortTag.ToUpper() == cleanQuery || a.Code.ToUpper() == cleanQuery, cancellationToken);

        if (asset == null)
        {
            return new DispatchAssetResponse(
                IsSuccess: false,
                Message: $"Asset '{request.AssetTagOrCode}' was not found in inventory.",
                CheckoutLogId: null,
                ShortTag: request.AssetTagOrCode,
                AssetName: string.Empty,
                QuantityDispatched: 0,
                RemainingAvailable: 0,
                CustodianName: string.Empty,
                ProjectName: request.ProjectName
            );
        }

        var custodian = await _dbContext.Users
            .FirstOrDefaultAsync(u => u.Id == request.CustodianUserId, cancellationToken);

        if (custodian == null)
        {
            return new DispatchAssetResponse(
                IsSuccess: false,
                Message: $"Custodian user with ID '{request.CustodianUserId}' was not found.",
                CheckoutLogId: null,
                ShortTag: asset.ShortTag,
                AssetName: asset.Name,
                QuantityDispatched: 0,
                RemainingAvailable: asset.AvailableQuantity,
                CustodianName: string.Empty,
                ProjectName: request.ProjectName
            );
        }

        int qtyToDispatch = Math.Max(1, request.Quantity);

        var isLongTerm = request.Purpose == CheckoutPurposeType.PersonalWorkTool || request.Purpose == CheckoutPurposeType.FacilityArea;
        var dueReturnUtc = isLongTerm ? null : request.ExpectedReturnAtUtc;

        try
        {
            asset.Dispatch(qtyToDispatch, request.Purpose, request.ProjectName, custodian.Id, custodian.FullName, dueReturnUtc);
        }
        catch (InvalidOperationException ex)
        {
            return new DispatchAssetResponse(
                IsSuccess: false,
                Message: ex.Message,
                CheckoutLogId: null,
                ShortTag: asset.ShortTag,
                AssetName: asset.Name,
                QuantityDispatched: 0,
                RemainingAvailable: asset.AvailableQuantity,
                CustodianName: custodian.FullName,
                ProjectName: request.ProjectName
            );
        }

        var log = new AssetCheckoutLog
        {
            BusinessUnitId = asset.BusinessUnitId,
            BusinessUnitName = asset.BusinessUnitName,
            OfficeLocation = asset.OfficeLocation,
            AssetId = asset.Id,
            AssetCode = asset.Code,
            ShortTag = asset.ShortTag,
            AssetName = asset.Name,
            QuantityCheckedOut = qtyToDispatch,
            PurposeType = request.Purpose,
            ProjectOrGigName = request.ProjectName,
            BorrowerUserId = custodian.Id,
            BorrowerName = custodian.FullName,
            StoreKeeperUserId = request.StoreKeeperUserId ?? Guid.Empty,
            StoreKeeperName = request.StoreKeeperName ?? "Store Dispatch Terminal",
            CheckedOutAt = DateTime.UtcNow,
            ExpectedReturnAtUtc = dueReturnUtc,
            IsLongTermCustody = isLongTerm,
            DurationLabel = isLongTerm ? "Long-Term" : request.DurationLabel,
            PinVerified = true,
            BaselinePhotoUrlAtCheckout = asset.MasterPhotoUrl
        };

        await _dbContext.AssetCheckoutLogs.AddAsync(log, cancellationToken);

        // Also transition any matching Approved AssetRequest for this custodian and asset to CheckedOut
        var matchingReq = await _dbContext.AssetRequests.FirstOrDefaultAsync(
            r => r.AssetId == asset.Id &&
                 r.RequesterUserId == custodian.Id &&
                 r.Status == AssetRequestStatus.Approved,
            cancellationToken);

        if (matchingReq != null)
        {
            matchingReq.MarkCheckedOut();
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        // Tamper-evident Audit Entry
        var purposeText = request.Purpose switch
        {
            CheckoutPurposeType.GigOrProject => $"Gig/Concert '{request.ProjectName}'",
            CheckoutPurposeType.PersonalWorkTool => "Personal Staff Work Tool",
            CheckoutPurposeType.FacilityArea => "Facility Mounting",
            CheckoutPurposeType.InterCompanyLending => "Inter-Company Lending",
            _ => request.Purpose.ToString()
        };

        await _auditService.LogAsync(
            action: "ASSET_DISPATCHED",
            category: "ASSETS",
            resource: "AssetItem",
            resourceId: asset.Id.ToString(),
            actorUserId: request.StoreKeeperUserId,
            actorName: request.StoreKeeperName ?? "StoreKeeper",
            businessUnitId: asset.BusinessUnitId,
            businessUnitName: asset.BusinessUnitName,
            metadataJson: $"{{\"shortTag\":\"{asset.ShortTag}\",\"qty\":{qtyToDispatch},\"custodian\":\"{custodian.FullName}\",\"purpose\":\"{purposeText}\"}}",
            cancellationToken: cancellationToken);

        return new DispatchAssetResponse(
            IsSuccess: true,
            Message: $"Successfully dispatched {qtyToDispatch}x {asset.Name} ({asset.ShortTag}) to {custodian.FullName} for {purposeText}.",
            CheckoutLogId: log.Id,
            ShortTag: asset.ShortTag,
            AssetName: asset.Name,
            QuantityDispatched: qtyToDispatch,
            RemainingAvailable: asset.AvailableQuantity,
            CustodianName: custodian.FullName,
            ProjectName: request.ProjectName
        );
    }
}
