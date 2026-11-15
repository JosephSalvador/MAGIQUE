using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record RegisterAssetCommand(
    Guid BusinessUnitId,
    string Code,
    string Name,
    string SerialNumber,
    string Category,
    decimal ValueTzs,
    string OfficeLocation,
    string? ConditionNotes = null,
    string? MasterPhotoUrl = null,
    string? MasterPhotoSha256 = null
) : IRequest<AssetItemDto>;

public class RegisterAssetCommandHandler : IRequestHandler<RegisterAssetCommand, AssetItemDto>
{
    private readonly IMagiqueDbContext _dbContext;

    public RegisterAssetCommandHandler(IMagiqueDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<AssetItemDto> Handle(RegisterAssetCommand request, CancellationToken cancellationToken)
    {
        var cleanCode = request.Code.Trim().ToUpperInvariant();
        bool exists = await _dbContext.Assets.AnyAsync(a => a.Code.ToUpper() == cleanCode, cancellationToken);
        if (exists)
        {
            throw new InvalidOperationException($"Asset with barcode '{request.Code}' is already registered.");
        }

        var business = await _dbContext.BusinessUnits.FirstOrDefaultAsync(b => b.Id == request.BusinessUnitId, cancellationToken);
        if (business == null)
        {
            throw new ArgumentException("Business Unit not found.");
        }

        var asset = new AssetItem
        {
            BusinessUnitId = business.Id,
            BusinessUnitName = business.Name,
            OfficeLocation = string.IsNullOrWhiteSpace(request.OfficeLocation) ? business.OfficeLocation : request.OfficeLocation.Trim(),
            Code = cleanCode,
            Name = request.Name.Trim(),
            SerialNumber = request.SerialNumber.Trim(),
            Category = request.Category.Trim(),
            Status = AssetStatus.Available,
            ValueTzs = request.ValueTzs,
            ConditionNotes = request.ConditionNotes,
            MasterPhotoUrl = request.MasterPhotoUrl,
            MasterPhotoSha256 = request.MasterPhotoSha256
        };

        await _dbContext.Assets.AddAsync(asset, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);

        return new AssetItemDto(
            asset.Id,
            asset.BusinessUnitId,
            asset.BusinessUnitName,
            asset.OfficeLocation,
            asset.Code,
            asset.Name,
            asset.SerialNumber,
            asset.Category,
            asset.Status,
            asset.Status.ToString(),
            asset.ValueTzs,
            asset.MasterPhotoUrl,
            asset.MasterPhotoSha256,
            asset.CurrentAssignedUserId,
            asset.CurrentAssignedUserName,
            asset.ConditionNotes,
            asset.CreatedAt
        );
    }
}
