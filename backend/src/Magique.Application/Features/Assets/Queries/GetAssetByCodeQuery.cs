using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;

namespace Magique.Application.Features.Assets.Queries;

public record GetAssetByCodeQuery(string Code) : IRequest<AssetItemDto?>;

public class GetAssetByCodeQueryHandler : IRequestHandler<GetAssetByCodeQuery, AssetItemDto?>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetAssetByCodeQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<AssetItemDto?> Handle(GetAssetByCodeQuery request, CancellationToken cancellationToken)
    {
        var cleanCode = request.Code.Trim().ToUpperInvariant();
        var a = await _dbContext.Assets
            .AsNoTracking()
            .FirstOrDefaultAsync(x => x.Code.ToUpper() == cleanCode, cancellationToken);

        if (a == null)
        {
            return null;
        }

        return a.ToDto();
    }
}
