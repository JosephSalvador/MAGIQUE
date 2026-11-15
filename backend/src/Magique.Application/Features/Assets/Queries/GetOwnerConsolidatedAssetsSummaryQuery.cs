using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;

namespace Magique.Application.Features.Assets.Queries;

public record GetOwnerConsolidatedAssetsSummaryQuery : IRequest<OwnerConsolidatedAssetsSummaryDto>;

public class GetOwnerConsolidatedAssetsSummaryQueryHandler : IRequestHandler<GetOwnerConsolidatedAssetsSummaryQuery, OwnerConsolidatedAssetsSummaryDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetOwnerConsolidatedAssetsSummaryQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<OwnerConsolidatedAssetsSummaryDto> Handle(GetOwnerConsolidatedAssetsSummaryQuery request, CancellationToken cancellationToken)
    {
        var businesses = await _dbContext.BusinessUnits
            .AsNoTracking()
            .Where(b => b.IsActive)
            .OrderBy(b => b.Name)
            .ToListAsync(cancellationToken);

        var assets = await _dbContext.Assets
            .AsNoTracking()
            .ToListAsync(cancellationToken);

        var breakdown = new List<BusinessUnitDto>();

        foreach (var b in businesses)
        {
            var businessAssets = assets.Where(a => a.BusinessUnitId == b.Id).ToList();
            breakdown.Add(new BusinessUnitDto(
                b.Id,
                b.Code,
                b.Name,
                b.BusinessType,
                b.OfficeLocation,
                b.Currency,
                b.IsActive,
                businessAssets.Count,
                businessAssets.Sum(a => a.ValueTzs)
            ));
        }

        return new OwnerConsolidatedAssetsSummaryDto(
            businesses.Count,
            assets.Count,
            assets.Sum(a => a.ValueTzs),
            breakdown
        );
    }
}
