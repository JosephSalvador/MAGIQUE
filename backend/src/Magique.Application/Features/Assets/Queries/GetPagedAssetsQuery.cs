using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Common.Models;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Queries;

public record GetPagedAssetsQuery(
    int Page = 1,
    int PageSize = 20,
    Guid? BusinessUnitId = null,
    string? Category = null,
    AssetStatus? Status = null,
    string? Search = null,
    string? SortBy = null,
    string? SortDir = "asc"
) : IRequest<PagedResult<AssetItemDto>>;

public class GetPagedAssetsQueryHandler : IRequestHandler<GetPagedAssetsQuery, PagedResult<AssetItemDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetPagedAssetsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<PagedResult<AssetItemDto>> Handle(GetPagedAssetsQuery request, CancellationToken cancellationToken)
    {
        var query = _dbContext.Assets.AsNoTracking().Where(a => !a.IsDeleted);

        if (request.BusinessUnitId.HasValue && request.BusinessUnitId.Value != Guid.Empty)
        {
            query = query.Where(a => a.BusinessUnitId == request.BusinessUnitId.Value);
        }

        if (!string.IsNullOrWhiteSpace(request.Category))
        {
            var cat = request.Category.Trim().ToLower();
            query = query.Where(a => a.Category.ToLower() == cat);
        }

        if (request.Status.HasValue)
        {
            query = query.Where(a => a.Status == request.Status.Value);
        }

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var s = request.Search.Trim().ToLower();
            query = query.Where(a =>
                a.Name.ToLower().Contains(s) ||
                a.Code.ToLower().Contains(s) ||
                a.ShortTag.ToLower().Contains(s) ||
                a.SerialNumber.ToLower().Contains(s) ||
                a.OfficeLocation.ToLower().Contains(s));
        }

        var desc = string.Equals(request.SortDir, "desc", StringComparison.OrdinalIgnoreCase);
        query = (request.SortBy?.Trim().ToLowerInvariant()) switch
        {
            "name" => desc ? query.OrderByDescending(a => a.Name) : query.OrderBy(a => a.Name),
            "value" or "valuetzs" => desc ? query.OrderByDescending(a => a.ValueTzs) : query.OrderBy(a => a.ValueTzs),
            "status" => desc ? query.OrderByDescending(a => a.Status) : query.OrderBy(a => a.Status),
            _ => desc
                ? query.OrderByDescending(a => a.BusinessUnitName).ThenByDescending(a => a.Code)
                : query.OrderBy(a => a.BusinessUnitName).ThenBy(a => a.Code),
        };

        return await query.ToPagedResultAsync(request.Page, request.PageSize, a => a.ToDto(), cancellationToken);
    }
}
