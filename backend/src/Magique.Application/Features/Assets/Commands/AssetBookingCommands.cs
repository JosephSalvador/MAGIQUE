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

        int count = await _dbContext.AssetRequests.CountAsync(cancellationToken);
        string requestCode = $"AR-2026-{(count + 40):D3}";
        string dateRangeText = $"{request.StartDate:dd}–{request.EndDate:dd MMM yyyy}";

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
public record ApproveAssetRequestCommand(Guid RequestId, Guid ReviewerUserId, string? Notes = null) : IRequest<bool>;

public class ApproveAssetRequestCommandHandler : IRequestHandler<ApproveAssetRequestCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;

    public ApproveAssetRequestCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> Handle(ApproveAssetRequestCommand request, CancellationToken cancellationToken)
    {
        var assetRequest = await _dbContext.AssetRequests.FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken);
        if (assetRequest == null || assetRequest.Status != AssetRequestStatus.Pending)
        {
            return false;
        }

        assetRequest.Approve(request.ReviewerUserId, request.Notes);
        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}

// 3. Reject Requisition
public record RejectAssetRequestCommand(Guid RequestId, Guid ReviewerUserId, string Reason) : IRequest<bool>;

public class RejectAssetRequestCommandHandler : IRequestHandler<RejectAssetRequestCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;

    public RejectAssetRequestCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> Handle(RejectAssetRequestCommand request, CancellationToken cancellationToken)
    {
        var assetRequest = await _dbContext.AssetRequests.FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken);
        if (assetRequest == null || assetRequest.Status != AssetRequestStatus.Pending)
        {
            return false;
        }

        assetRequest.Reject(request.ReviewerUserId, request.Reason);
        await _dbContext.SaveChangesAsync(cancellationToken);
        return true;
    }
}
