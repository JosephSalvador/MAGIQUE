using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;

namespace Magique.Application.Features.Assets.Queries;

public record LookupAssetByTagQuery(string ScanQuery) : IRequest<LookupAssetResultDto?>;

public class LookupAssetByTagQueryHandler : IRequestHandler<LookupAssetByTagQuery, LookupAssetResultDto?>
{
    private readonly IMagiqueDbContext _dbContext;

    public LookupAssetByTagQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<LookupAssetResultDto?> Handle(LookupAssetByTagQuery request, CancellationToken cancellationToken)
    {
        var clean = request.ScanQuery.Trim();
        var upper = clean.ToUpperInvariant();

        var asset = await _dbContext.Assets
            .AsNoTracking()
            .FirstOrDefaultAsync(a =>
                a.ShortTag.ToUpper() == upper ||
                a.Code.ToUpper() == upper ||
                a.SerialNumber.ToUpper() == upper,
                cancellationToken);

        if (asset == null)
        {
            return null;
        }

        var recentLogs = await _dbContext.AssetCheckoutLogs
            .AsNoTracking()
            .Where(l => l.AssetId == asset.Id)
            .OrderByDescending(l => l.CheckedOutAt)
            .Take(5)
            .ToListAsync(cancellationToken);

        return new LookupAssetResultDto(
            Asset: asset.ToDto(),
            RecentHistory: recentLogs.Select(l => l.ToDto()).ToList()
        );
    }
}
