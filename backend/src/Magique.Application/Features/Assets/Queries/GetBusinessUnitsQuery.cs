using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;

namespace Magique.Application.Features.Assets.Queries;

public record GetBusinessUnitsQuery : IRequest<List<BusinessUnitDto>>;

public class GetBusinessUnitsQueryHandler : IRequestHandler<GetBusinessUnitsQuery, List<BusinessUnitDto>>
{
    private readonly IMagiqueDbContext _dbContext;

    public GetBusinessUnitsQueryHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<List<BusinessUnitDto>> Handle(GetBusinessUnitsQuery request, CancellationToken cancellationToken)
    {
        var businesses = await _dbContext.BusinessUnits
            .AsNoTracking()
            .Where(b => !b.IsDeleted)
            .OrderByDescending(b => b.IsActive).ThenBy(b => b.Name)
            .ToListAsync(cancellationToken);

        var assets = await _dbContext.Assets
            .AsNoTracking()
            .ToListAsync(cancellationToken);

        var departments = await _dbContext.Departments
            .AsNoTracking()
            .Where(d => d.IsActive)
            .ToListAsync(cancellationToken);

        return businesses.Select(b =>
        {
            var bAssets = assets.Where(a => a.BusinessUnitId == b.Id).ToList();
            var bDepts = departments.Where(d => d.BusinessUnitId == b.Id).Select(d => d.Name).ToList();
            return new BusinessUnitDto(
                b.Id,
                b.Code,
                b.Name,
                b.BusinessType,
                b.OfficeLocation,
                b.Currency,
                b.IsActive,
                bAssets.Count,
                bAssets.Sum(a => a.ValueTzs),
                b.TaxIdentificationNumber,
                b.VrnNumber,
                b.Category,
                b.GetEnabledModules().Select(m => m.ToString()).ToList(),
                bDepts
            );
        }).ToList();
    }
}
