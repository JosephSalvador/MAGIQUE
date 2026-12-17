using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Finance;

public record FinanceVendorDto(
    Guid Id,
    string VendorCode,
    string Name,
    string Category,
    string? TinNumber,
    string? VrnNumber,
    string? ContactPerson,
    string? Phone,
    string? Email,
    string? Address,
    Guid? BusinessUnitId,
    bool IsGeneralDefault
);

public record GetFinanceVendorsQuery(
    Guid? BusinessUnitId = null,
    string? Category = null
) : IRequest<List<FinanceVendorDto>>;

public class GetFinanceVendorsQueryHandler : IRequestHandler<GetFinanceVendorsQuery, List<FinanceVendorDto>>
{
    private readonly IMagiqueDbContext _db;

    public GetFinanceVendorsQueryHandler(IMagiqueDbContext db)
    {
        _db = db;
    }

    public async Task<List<FinanceVendorDto>> Handle(GetFinanceVendorsQuery request, CancellationToken ct)
    {
        // Ensure the universal fallback "Msambazaji wa Jumla (General Supplier)" always exists
        var hasGeneral = await _db.Vendors
            .AnyAsync(v => !v.IsDeleted && v.VendorCode == "VND-GENERAL", ct);

        if (!hasGeneral)
        {
            _db.Vendors.Add(new Vendor
            {
                VendorCode = "VND-GENERAL",
                Name = "Msambazaji wa Jumla (General Supplier)",
                Category = VendorCategory.BeverageSupplier,
                BusinessUnitId = null,
                IsActive = true
            });
            await _db.SaveChangesAsync(ct);
        }

        var query = _db.Vendors.AsNoTracking()
            .Where(v => !v.IsDeleted && v.IsActive);

        if (request.BusinessUnitId.HasValue)
        {
            var buId = request.BusinessUnitId.Value;
            query = query.Where(v => v.BusinessUnitId == null || v.BusinessUnitId == buId);
        }

        if (!string.IsNullOrWhiteSpace(request.Category) &&
            Enum.TryParse<VendorCategory>(request.Category.Trim(), true, out var catEnum))
        {
            query = query.Where(v => v.Category == catEnum || v.VendorCode == "VND-GENERAL");
        }

        var items = await query
            .OrderByDescending(v => v.VendorCode == "VND-GENERAL")
            .ThenBy(v => v.Name)
            .ToListAsync(ct);

        return items.Select(v => new FinanceVendorDto(
            v.Id,
            v.VendorCode,
            v.Name,
            v.Category.ToString(),
            v.TinNumber,
            v.VrnNumber,
            v.ContactPerson,
            v.Phone,
            v.Email,
            v.Address,
            v.BusinessUnitId,
            v.VendorCode == "VND-GENERAL"
        )).ToList();
    }
}

public record CreateFinanceVendorCommand(
    string Name,
    string Category,
    string? Phone = null,
    string? ContactPerson = null,
    string? TinNumber = null,
    string? VrnNumber = null,
    string? Email = null,
    string? Address = null,
    Guid? BusinessUnitId = null
) : IRequest<FinanceVendorDto>;

public class CreateFinanceVendorCommandHandler : IRequestHandler<CreateFinanceVendorCommand, FinanceVendorDto>
{
    private readonly IMagiqueDbContext _db;

    public CreateFinanceVendorCommandHandler(IMagiqueDbContext db)
    {
        _db = db;
    }

    public async Task<FinanceVendorDto> Handle(CreateFinanceVendorCommand request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Name))
            throw new InvalidOperationException("Supplier name is required.");

        if (!Enum.TryParse<VendorCategory>(request.Category ?? "BeverageSupplier", true, out var catEnum))
            catEnum = VendorCategory.BeverageSupplier;

        var count = await _db.Vendors.CountAsync(ct);
        var code = $"VND-{1001 + count}";

        var vendor = new Vendor
        {
            VendorCode = code,
            Name = request.Name.Trim(),
            Category = catEnum,
            Phone = string.IsNullOrWhiteSpace(request.Phone) ? null : request.Phone.Trim(),
            ContactPerson = string.IsNullOrWhiteSpace(request.ContactPerson) ? null : request.ContactPerson.Trim(),
            TinNumber = string.IsNullOrWhiteSpace(request.TinNumber) ? null : request.TinNumber.Trim(),
            VrnNumber = string.IsNullOrWhiteSpace(request.VrnNumber) ? null : request.VrnNumber.Trim(),
            Email = string.IsNullOrWhiteSpace(request.Email) ? null : request.Email.Trim(),
            Address = string.IsNullOrWhiteSpace(request.Address) ? null : request.Address.Trim(),
            BusinessUnitId = request.BusinessUnitId,
            IsActive = true
        };

        await _db.Vendors.AddAsync(vendor, ct);
        await _db.SaveChangesAsync(ct);

        return new FinanceVendorDto(
            vendor.Id,
            vendor.VendorCode,
            vendor.Name,
            vendor.Category.ToString(),
            vendor.TinNumber,
            vendor.VrnNumber,
            vendor.ContactPerson,
            vendor.Phone,
            vendor.Email,
            vendor.Address,
            vendor.BusinessUnitId,
            false
        );
    }
}

public record UpdateFinanceVendorCommand(
    Guid VendorId,
    string Name,
    string Category,
    string? Phone = null,
    string? ContactPerson = null,
    string? TinNumber = null,
    string? VrnNumber = null,
    string? Email = null,
    string? Address = null
) : IRequest<FinanceVendorDto>;

public class UpdateFinanceVendorCommandHandler : IRequestHandler<UpdateFinanceVendorCommand, FinanceVendorDto>
{
    private readonly IMagiqueDbContext _db;

    public UpdateFinanceVendorCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<FinanceVendorDto> Handle(UpdateFinanceVendorCommand request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Name))
            throw new InvalidOperationException("Supplier name is required.");

        var vendor = await _db.Vendors.FirstOrDefaultAsync(v => v.Id == request.VendorId && !v.IsDeleted, ct)
            ?? throw new KeyNotFoundException("Vendor not found.");

        if (vendor.VendorCode == "VND-GENERAL")
            throw new InvalidOperationException("The default general supplier cannot be modified.");

        if (Enum.TryParse<VendorCategory>(request.Category ?? vendor.Category.ToString(), true, out var catEnum))
            vendor.Category = catEnum;

        vendor.Name = request.Name.Trim();
        vendor.Phone = string.IsNullOrWhiteSpace(request.Phone) ? null : request.Phone.Trim();
        vendor.ContactPerson = string.IsNullOrWhiteSpace(request.ContactPerson) ? null : request.ContactPerson.Trim();
        vendor.TinNumber = string.IsNullOrWhiteSpace(request.TinNumber) ? null : request.TinNumber.Trim();
        vendor.VrnNumber = string.IsNullOrWhiteSpace(request.VrnNumber) ? null : request.VrnNumber.Trim();
        vendor.Email = string.IsNullOrWhiteSpace(request.Email) ? null : request.Email.Trim();
        vendor.Address = string.IsNullOrWhiteSpace(request.Address) ? null : request.Address.Trim();

        await _db.SaveChangesAsync(ct);

        return new FinanceVendorDto(
            vendor.Id,
            vendor.VendorCode,
            vendor.Name,
            vendor.Category.ToString(),
            vendor.TinNumber,
            vendor.VrnNumber,
            vendor.ContactPerson,
            vendor.Phone,
            vendor.Email,
            vendor.Address,
            vendor.BusinessUnitId,
            false
        );
    }
}

public record DeleteFinanceVendorCommand(Guid VendorId) : IRequest<bool>;

public class DeleteFinanceVendorCommandHandler : IRequestHandler<DeleteFinanceVendorCommand, bool>
{
    private readonly IMagiqueDbContext _db;

    public DeleteFinanceVendorCommandHandler(IMagiqueDbContext db) => _db = db;

    public async Task<bool> Handle(DeleteFinanceVendorCommand request, CancellationToken ct)
    {
        var vendor = await _db.Vendors.FirstOrDefaultAsync(v => v.Id == request.VendorId && !v.IsDeleted, ct)
            ?? throw new KeyNotFoundException("Vendor not found.");

        if (vendor.VendorCode == "VND-GENERAL")
            throw new InvalidOperationException("The default general supplier cannot be deleted.");

        var hasOpenBills = await _db.VendorBills.AnyAsync(
            b => b.VendorId == vendor.Id &&
                 b.Status != VendorBillStatus.Paid &&
                 b.Status != VendorBillStatus.Cancelled, ct);

        if (hasOpenBills)
            throw new InvalidOperationException("Cannot delete a vendor with unpaid or draft vendor bills.");

        vendor.IsActive = false;
        vendor.IsDeleted = true;
        await _db.SaveChangesAsync(ct);
        return true;
    }
}
