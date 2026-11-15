using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Queries;

public record GetAssetRequestsQuery(AssetRequestStatus? Status = null) : IRequest<List<AssetRequestDto>>;

public class GetAssetRequestsQueryHandler : IRequestHandler<GetAssetRequestsQuery, List<AssetRequestDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetAssetRequestsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<AssetRequestDto>> Handle(GetAssetRequestsQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.AssetRequests.AsNoTracking().AsQueryable();

        if (request.Status.HasValue)
        {
            query = query.Where(r => r.Status == request.Status.Value);
        }

        var requests = await query.OrderByDescending(r => r.CreatedAt).ToListAsync(cancellationToken);

        return requests.Select(r => new AssetRequestDto(
            r.Id,
            r.RequestCode,
            r.BusinessUnitId,
            r.BusinessUnitName,
            r.OfficeLocation,
            r.AssetId,
            r.AssetName,
            r.AssetValueTzs,
            r.RequesterUserId,
            r.RequesterName,
            r.RequesterInitials,
            r.Department,
            r.DateRangeText,
            r.StartDate,
            r.EndDate,
            r.BusinessPurpose,
            r.ValueTier,
            r.Status,
            r.Status.ToString(),
            r.CreatedAt
        )).ToList();
    }
}
