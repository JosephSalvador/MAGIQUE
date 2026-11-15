using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;

namespace Magique.Application.Features.Assets.Commands;

public record CreateBusinessUnitCommand(
    string Code,
    string Name,
    string BusinessType,
    string OfficeLocation,
    string? TaxIdentificationNumber = null,
    string Currency = "TZS"
) : IRequest<BusinessUnitDto>;

public class CreateBusinessUnitCommandHandler : IRequestHandler<CreateBusinessUnitCommand, BusinessUnitDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public CreateBusinessUnitCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<BusinessUnitDto> Handle(CreateBusinessUnitCommand request, CancellationToken cancellationToken)
    {
        var cleanCode = request.Code.Trim().ToUpperInvariant();
        bool exists = await _dbContext.BusinessUnits
            .AnyAsync(b => b.Code.ToUpper() == cleanCode, cancellationToken);
        if (exists)
        {
            throw new InvalidOperationException($"A business unit with code '{cleanCode}' already exists.");
        }

        var business = new BusinessUnit
        {
            Code = cleanCode,
            Name = request.Name.Trim(),
            BusinessType = request.BusinessType.Trim(),
            OfficeLocation = request.OfficeLocation.Trim(),
            TaxIdentificationNumber = request.TaxIdentificationNumber?.Trim(),
            Currency = request.Currency.Trim(),
            IsActive = true
        };

        await _dbContext.BusinessUnits.AddAsync(business, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        return new BusinessUnitDto(
            business.Id,
            business.Code,
            business.Name,
            business.BusinessType,
            business.OfficeLocation,
            business.Currency,
            business.IsActive,
            0,
            0
        );
    }
}
