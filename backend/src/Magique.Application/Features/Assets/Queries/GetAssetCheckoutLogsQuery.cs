using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;

namespace Magique.Application.Features.Assets.Queries;

public record GetAssetCheckoutLogsQuery(Guid? AssetId = null) : IRequest<List<AssetCheckoutLogDto>>;

public class GetAssetCheckoutLogsQueryHandler : IRequestHandler<GetAssetCheckoutLogsQuery, List<AssetCheckoutLogDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetAssetCheckoutLogsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<AssetCheckoutLogDto>> Handle(GetAssetCheckoutLogsQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.AssetCheckoutLogs.AsNoTracking().AsQueryable();

        if (request.AssetId.HasValue)
        {
            query = query.Where(l => l.AssetId == request.AssetId.Value);
        }

        var logs = await query.OrderByDescending(l => l.CheckedOutAt).ToListAsync(cancellationToken);

        return logs.Select(l => new AssetCheckoutLogDto(
            l.Id,
            l.BusinessUnitId,
            l.BusinessUnitName,
            l.OfficeLocation,
            l.AssetId,
            l.AssetCode,
            l.AssetName,
            l.BorrowerUserId,
            l.BorrowerName,
            l.StoreKeeperUserId,
            l.StoreKeeperName,
            l.CheckedOutAt,
            l.PinVerified,
            l.ReturnedAt,
            l.ReturnStoreKeeperName,
            l.IsDamagedReturn,
            l.DamagePhotoUrl,
            l.DamageDescription,
            l.EstimatedRepairCostTzs,
            l.ClaimBilledToBorrower
        )).ToList();
    }
}
