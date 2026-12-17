using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

// 1. Create Requisition
public record CreateAssetRequestCommand(
    Guid AssetId,
    Guid RequesterUserId,
    DateTime StartDate,
    DateTime EndDate,
    string BusinessPurpose
) : IRequest<AssetRequestDto>;

public class CreateAssetRequestCommandHandler : IRequestHandler<CreateAssetRequestCommand, AssetRequestDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public CreateAssetRequestCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<AssetRequestDto> Handle(CreateAssetRequestCommand request, CancellationToken cancellationToken)
    {
        var asset = await _dbContext.Assets.FirstOrDefaultAsync(a => a.Id == request.AssetId, cancellationToken);
        if (asset == null)
        {
            throw new ArgumentException("Asset not found.");
        }

        var requester = await _dbContext.Users.FirstOrDefaultAsync(u => u.Id == request.RequesterUserId, cancellationToken);
        if (requester == null)
        {
            throw new ArgumentException("Requester employee not found.");
        }

        // Date Overlap Validation: Check if serialized asset is already approved for overlapping dates
        if (asset.TrackingType == AssetTrackingType.Serialized)
        {
            var conflictingRequest = await _dbContext.AssetRequests.FirstOrDefaultAsync(
                r => r.AssetId == asset.Id &&
                     r.Status == AssetRequestStatus.Approved &&
                     r.StartDate < request.EndDate &&
                     request.StartDate < r.EndDate,
                cancellationToken);

            if (conflictingRequest != null)
            {
                var clashDates = conflictingRequest.DateRangeText;
                throw new InvalidOperationException(
                    $"Equipment '{asset.Name}' is already reserved by {conflictingRequest.RequesterName} for {clashDates}. Please choose non-overlapping dates or another equipment item.");
            }
        }

        int count = await _dbContext.AssetRequests.CountAsync(cancellationToken);
        string requestCode = $"AR-2026-{(count + 40):D3}";
        string dateRangeText = request.StartDate.Date == request.EndDate.Date
            ? $"{request.StartDate:dd MMM} {request.StartDate:HH:mm}–{request.EndDate:HH:mm}"
            : $"{request.StartDate:dd}–{request.EndDate:dd MMM yyyy}";

        var assetRequest = new AssetRequest
        {
            RequestCode = requestCode,
            BusinessUnitId = asset.BusinessUnitId,
            BusinessUnitName = asset.BusinessUnitName,
            OfficeLocation = asset.OfficeLocation,
            AssetId = asset.Id,
            AssetName = asset.Name,
            AssetValueTzs = asset.ValueTzs,
            RequesterUserId = requester.Id,
            RequesterName = requester.FullName,
            RequesterInitials = requester.Initials,
            Department = requester.Department,
            StartDate = request.StartDate,
            EndDate = request.EndDate,
            DateRangeText = dateRangeText,
            BusinessPurpose = request.BusinessPurpose,
            ValueTier = asset.ValueTzs >= 5_000_000 ? "High value" : "Medium value",
            Status = AssetRequestStatus.Pending
        };

        await _dbContext.AssetRequests.AddAsync(assetRequest, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        return new AssetRequestDto(
            assetRequest.Id,
            assetRequest.RequestCode,
            assetRequest.BusinessUnitId,
            assetRequest.BusinessUnitName,
            assetRequest.OfficeLocation,
            assetRequest.AssetId,
            assetRequest.AssetName,
            assetRequest.AssetValueTzs,
            assetRequest.RequesterUserId,
            assetRequest.RequesterName,
            assetRequest.RequesterInitials,
            assetRequest.Department,
            assetRequest.DateRangeText,
            assetRequest.StartDate,
            assetRequest.EndDate,
            assetRequest.BusinessPurpose,
            assetRequest.ValueTier,
            assetRequest.Status,
            assetRequest.Status.ToString(),
            assetRequest.CreatedAt
        );
    }
}

// 2. Approve Requisition (Department Head / Business Unit Manager / Owner)
public record ApproveAssetRequestCommand(
    Guid RequestId,
    Guid ReviewerUserId,
    string? Pin = null,
    string? Notes = null,
    string? RequestIdentifier = null
) : IRequest<bool>
{
    public ApproveAssetRequestCommand(string identifier, Guid reviewerUserId, string? pin = null, string? notes = null)
        : this(Guid.TryParse(identifier, out var g) ? g : Guid.Empty, reviewerUserId, pin, notes, identifier) { }
}

public class ApproveAssetRequestCommandHandler : IRequestHandler<ApproveAssetRequestCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public ApproveAssetRequestCommandHandler(IMagiqueDbContext dbContext, IStepUpPinVerifier? pinVerifier = null)
    {
        _dbContext = dbContext;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(ApproveAssetRequestCommand request, CancellationToken cancellationToken)
    {
        var idStr = request.RequestIdentifier?.Trim() ?? string.Empty;
        var hasValidGuid = request.RequestId != Guid.Empty;
        var isParsedGuid = Guid.TryParse(idStr, out var parsedGuid);
        var targetGuid = hasValidGuid ? request.RequestId : (isParsedGuid ? parsedGuid : Guid.Empty);

        var assetRequest = await _dbContext.AssetRequests.FirstOrDefaultAsync(
            r => (targetGuid != Guid.Empty && r.Id == targetGuid) ||
                 (idStr.Length > 0 && r.RequestCode == idStr),
            cancellationToken);

        if (assetRequest == null || assetRequest.Status != AssetRequestStatus.Pending)
        {
            return false;
        }

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ReviewerUserId,
                pin: request.Pin,
                actionName: "APPROVE_ASSET_REQUEST",
                category: "ASSETS",
                resource: "AssetRequest",
                resourceId: assetRequest.Id.ToString(),
                notes: request.Notes,
                additionalMetadata: new Dictionary<string, object>
                {
                    ["RequestCode"] = assetRequest.RequestCode,
                    ["RequesterName"] = assetRequest.RequesterName,
                    ["AssetId"] = assetRequest.AssetId.ToString(),
                    ["Department"] = assetRequest.Department,
                    ["Notes"] = request.Notes ?? ""
                },
                cancellationToken: cancellationToken);
        }

        assetRequest.Approve(request.ReviewerUserId, request.Notes);
        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}

// 3. Reject Requisition
public record RejectAssetRequestCommand(
    Guid RequestId,
    Guid ReviewerUserId,
    string Reason,
    string? Pin = null,
    string? RequestIdentifier = null
) : IRequest<bool>
{
    public RejectAssetRequestCommand(string identifier, Guid reviewerUserId, string reason, string? pin = null)
        : this(Guid.TryParse(identifier, out var g) ? g : Guid.Empty, reviewerUserId, reason, pin, identifier) { }
}

public class RejectAssetRequestCommandHandler : IRequestHandler<RejectAssetRequestCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IStepUpPinVerifier? _pinVerifier;

    public RejectAssetRequestCommandHandler(IMagiqueDbContext dbContext, IStepUpPinVerifier? pinVerifier = null)
    {
        _dbContext = dbContext;
        _pinVerifier = pinVerifier;
    }

    public async Task<bool> Handle(RejectAssetRequestCommand request, CancellationToken cancellationToken)
    {
        var idStr = request.RequestIdentifier?.Trim() ?? string.Empty;
        var hasValidGuid = request.RequestId != Guid.Empty;
        var isParsedGuid = Guid.TryParse(idStr, out var parsedGuid);
        var targetGuid = hasValidGuid ? request.RequestId : (isParsedGuid ? parsedGuid : Guid.Empty);

        var assetRequest = await _dbContext.AssetRequests.FirstOrDefaultAsync(
            r => (targetGuid != Guid.Empty && r.Id == targetGuid) ||
                 (idStr.Length > 0 && r.RequestCode == idStr),
            cancellationToken);

        if (assetRequest == null || assetRequest.Status != AssetRequestStatus.Pending)
        {
            return false;
        }

        if (_pinVerifier != null)
        {
            await _pinVerifier.VerifyAndAuditAsync(
                actorUserId: request.ReviewerUserId,
                pin: request.Pin,
                actionName: "REJECT_ASSET_REQUEST",
                category: "ASSETS",
                resource: "AssetRequest",
                resourceId: assetRequest.Id.ToString(),
                notes: request.Reason,
                additionalMetadata: new Dictionary<string, object>
                {
                    ["RequestCode"] = assetRequest.RequestCode,
                    ["RequesterName"] = assetRequest.RequesterName,
                    ["Reason"] = request.Reason
                },
                cancellationToken: cancellationToken);
        }

        assetRequest.Reject(request.ReviewerUserId, request.Reason);
        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}

// 4. Checkout Requisition (Transitions Request from Approved to CheckedOut in Database)
public record CheckoutAssetRequestCommand(
    Guid RequestId,
    string? WaybillNumber = null,
    string? Notes = null,
    string? RequestIdentifier = null
) : IRequest<bool>
{
    public CheckoutAssetRequestCommand(string identifier, string? waybillNumber = null, string? notes = null)
        : this(Guid.TryParse(identifier, out var g) ? g : Guid.Empty, waybillNumber, notes, identifier) { }
}

public class CheckoutAssetRequestCommandHandler : IRequestHandler<CheckoutAssetRequestCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;

    public CheckoutAssetRequestCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> Handle(CheckoutAssetRequestCommand request, CancellationToken cancellationToken)
    {
        var idStr = request.RequestIdentifier?.Trim() ?? string.Empty;
        var hasValidGuid = request.RequestId != Guid.Empty;
        var isParsedGuid = Guid.TryParse(idStr, out var parsedGuid);
        var targetGuid = hasValidGuid ? request.RequestId : (isParsedGuid ? parsedGuid : Guid.Empty);

        var assetRequest = await _dbContext.AssetRequests.FirstOrDefaultAsync(
            r => (targetGuid != Guid.Empty && r.Id == targetGuid) ||
                 (idStr.Length > 0 && r.RequestCode == idStr),
            cancellationToken);

        if (assetRequest == null)
        {
            return false;
        }

        assetRequest.MarkCheckedOut();
        if (!string.IsNullOrWhiteSpace(request.Notes))
        {
            assetRequest.ReviewNotes = string.IsNullOrWhiteSpace(assetRequest.ReviewNotes)
                ? request.Notes
                : $"{assetRequest.ReviewNotes} | Checkout: {request.Notes}";
        }

        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}

// 5. Return / Check-In Requisition (Transitions Request to Returned in Database)
public record CheckinAssetRequestStatusCommand(
    Guid RequestId,
    string? RequestIdentifier = null
) : IRequest<bool>
{
    public CheckinAssetRequestStatusCommand(string identifier)
        : this(Guid.TryParse(identifier, out var g) ? g : Guid.Empty, identifier) { }
}

public class CheckinAssetRequestStatusCommandHandler : IRequestHandler<CheckinAssetRequestStatusCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;

    public CheckinAssetRequestStatusCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> Handle(CheckinAssetRequestStatusCommand request, CancellationToken cancellationToken)
    {
        var idStr = request.RequestIdentifier?.Trim() ?? string.Empty;
        var hasValidGuid = request.RequestId != Guid.Empty;
        var isParsedGuid = Guid.TryParse(idStr, out var parsedGuid);
        var targetGuid = hasValidGuid ? request.RequestId : (isParsedGuid ? parsedGuid : Guid.Empty);

        var assetRequest = await _dbContext.AssetRequests.FirstOrDefaultAsync(
            r => (targetGuid != Guid.Empty && r.Id == targetGuid) ||
                 (idStr.Length > 0 && r.RequestCode == idStr),
            cancellationToken);

        if (assetRequest == null)
        {
            return false;
        }

        assetRequest.MarkReturned();
        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}
