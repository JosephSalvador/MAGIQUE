using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Queries;

public record GetAssetsQuery(
    Guid? BusinessUnitId = null,
    string? Category = null,
    AssetStatus? Status = null,
    string? Search = null
) : IRequest<List<AssetItemDto>>;

public class GetAssetsQueryHandler : IRequestHandler<GetAssetsQuery, List<AssetItemDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetAssetsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<AssetItemDto>> Handle(GetAssetsQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.Assets.AsNoTracking().AsQueryable();

        // Multi-business filter: If specific business unit is requested (or enforced by user scope)
        if (request.BusinessUnitId.HasValue && request.BusinessUnitId.Value != Guid.Empty)
        {
            query = query.Where(a => a.BusinessUnitId == request.BusinessUnitId.Value);
        }

        if (!string.IsNullOrWhiteSpace(request.Category))
        {
            query = query.Where(a => a.Category.ToLower() == request.Category.ToLower());
        }

        if (request.Status.HasValue)
        {
            query = query.Where(a => a.Status == request.Status.Value);
        }

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var s = request.Search.ToLower();
            query = query.Where(a => a.Name.ToLower().Contains(s) || a.Code.ToLower().Contains(s) || a.SerialNumber.ToLower().Contains(s) || a.OfficeLocation.ToLower().Contains(s));
        }

        var assets = await query.OrderBy(a => a.BusinessUnitName).ThenBy(a => a.Code).ToListAsync(cancellationToken);

        return assets.Select(a => new AssetItemDto(
            a.Id,
            a.BusinessUnitId,
            a.BusinessUnitName,
            a.OfficeLocation,
            a.Code,
            a.Name,
            a.SerialNumber,
            a.Category,
            a.Status,
            a.Status.ToString(),
            a.ValueTzs,
            a.MasterPhotoUrl,
            a.MasterPhotoSha256,
            a.CurrentAssignedUserId,
            a.CurrentAssignedUserName,
            a.ConditionNotes,
            a.CreatedAt
        )).ToList();
    }
}
