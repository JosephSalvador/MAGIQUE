using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record RetireAssetCommand(
    Guid AssetId,
    string? Reason = null,
    Guid? ActorUserId = null,
    string? ActorName = null
) : IRequest<bool>;

public class RetireAssetCommandHandler : IRequestHandler<RetireAssetCommand, bool>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly ISecurityAuditService _auditService;
    private readonly IGeneralLedgerService? _glService;

    public RetireAssetCommandHandler(IMagiqueDbContext dbContext, ISecurityAuditService auditService, IGeneralLedgerService? glService = null)
    {
        _dbContext = dbContext;
        _auditService = auditService;
        _glService = glService;
    }

    public async Task<bool> Handle(RetireAssetCommand request, CancellationToken cancellationToken)
    {
        var asset = await _dbContext.Assets
            .FirstOrDefaultAsync(a => a.Id == request.AssetId && !a.IsDeleted, cancellationToken);

        if (asset == null)
        {
            throw new KeyNotFoundException($"Asset with ID '{request.AssetId}' not found.");
        }

        asset.IsDeleted = true;
        asset.DeletedAt = DateTime.UtcNow;
        asset.Status = AssetStatus.Retired;
        asset.AvailableQuantity = 0;
        asset.UpdatedAt = DateTime.UtcNow;

        if (!string.IsNullOrWhiteSpace(request.Reason))
        {
            asset.ConditionNotes = $"Retired / Decommissioned: {request.Reason.Trim()}";
        }

        if (_glService != null && asset.ValueTzs > 0)
        {
            await _glService.PostAssetRetirementAsync(asset, request.ActorUserId ?? Guid.Empty, cancellationToken);
        }

        await _dbContext.SaveChangesAsync(cancellationToken);

        await _auditService.LogAsync(
            action: "ASSET_RETIRED",
            category: "ASSETS",
            resource: "AssetItem",
            resourceId: asset.Id.ToString(),
            actorUserId: request.ActorUserId,
            actorName: request.ActorName ?? "System",
            businessUnitId: asset.BusinessUnitId,
            businessUnitName: asset.BusinessUnitName,
            metadataJson: $"{{\"code\":\"{asset.Code}\",\"reason\":\"{request.Reason}\"}}",
            cancellationToken: cancellationToken);

        return true;
    }
}
