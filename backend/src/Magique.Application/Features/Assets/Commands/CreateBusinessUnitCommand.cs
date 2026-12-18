using MediatR;
using Microsoft.EntityFrameworkCore;
using Magique.Application.Common.Interfaces;
using Magique.Application.Features.Assets.DTOs;
using Magique.Domain.Entities;
using Magique.Domain.Enums;

namespace Magique.Application.Features.Assets.Commands;

public record CreateBusinessUnitCommand(
    string Code,
    string Name,
    string BusinessType,
    string OfficeLocation,
    string? TaxIdentificationNumber = null,
    string Currency = "TZS",
    string? VrnNumber = null,
    string? Category = null,
    List<string>? EnabledModules = null,
    List<string>? Departments = null,
    bool AutoCreateStarterBarSetup = true,
    string? ManagerFullName = null,
    string? ManagerEmail = null,
    Guid? ActorUserId = null
) : IRequest<BusinessUnitDto>;

public class CreateBusinessUnitCommandHandler : IRequestHandler<CreateBusinessUnitCommand, BusinessUnitDto>
{
    private readonly IMagiqueDbContext _dbContext;
    private readonly IPasswordHasher? _passwordHasher;
    private readonly IPinHasher? _pinHasher;

    public CreateBusinessUnitCommandHandler(
        IMagiqueDbContext dbContext,
        IPasswordHasher? passwordHasher = null,
        IPinHasher? pinHasher = null)
    {
        _dbContext = dbContext;
        _passwordHasher = passwordHasher;
        _pinHasher = pinHasher;
    }

    public async Task<BusinessUnitDto> Handle(CreateBusinessUnitCommand request, CancellationToken cancellationToken)
    {
        var cleanName = request.Name.Trim();
        if (string.IsNullOrWhiteSpace(cleanName))
            throw new InvalidOperationException("Company name is required.");

        var cleanCode = string.IsNullOrWhiteSpace(request.Code)
            ? await GenerateUniqueCodeAsync(cleanName, cancellationToken)
            : request.Code.Trim().ToUpperInvariant();

        bool exists = await _dbContext.BusinessUnits
            .AnyAsync(b => b.Code.ToUpper() == cleanCode, cancellationToken);
        if (exists)
        {
            throw new InvalidOperationException($"A business unit with code '{cleanCode}' already exists.");
        }

        var category = NormalizeCategory(request.Category, request.BusinessType);
        var business = new BusinessUnit
        {
            Code = cleanCode,
            Name = cleanName,
            Category = category,
            BusinessType = string.IsNullOrWhiteSpace(request.BusinessType) ? DefaultBusinessType(category) : request.BusinessType.Trim(),
            OfficeLocation = string.IsNullOrWhiteSpace(request.OfficeLocation) ? "Dar es Salaam" : request.OfficeLocation.Trim(),
            TaxIdentificationNumber = string.IsNullOrWhiteSpace(request.TaxIdentificationNumber) ? null : request.TaxIdentificationNumber.Trim(),
            VrnNumber = string.IsNullOrWhiteSpace(request.VrnNumber) ? null : request.VrnNumber.Trim(),
            Currency = string.IsNullOrWhiteSpace(request.Currency) ? "TZS" : request.Currency.Trim().ToUpperInvariant(),
            IsActive = true
        };

        var modules = ResolveModules(category, request.EnabledModules);
        business.SetEnabledModules(modules);

        await _dbContext.BusinessUnits.AddAsync(business, cancellationToken);

        // 1. Auto-create Primary Physical Location
        var primaryLocation = new Location
        {
            BusinessUnitId = business.Id,
            Code = $"{cleanCode}-HQ",
            Name = business.HasModule(AppModule.BarInventory) ? $"{cleanName} Main Venue" : $"{cleanName} Head Office",
            LocationType = business.HasModule(AppModule.BarInventory) ? LocationType.Bar : LocationType.HeadOffice,
            Address = business.OfficeLocation,
            IsPrimary = true,
            IsActive = true
        };
        await _dbContext.Locations.AddAsync(primaryLocation, cancellationToken);

        // 2. Auto-create Default or Custom Departments
        var deptNames = (request.Departments != null && request.Departments.Count > 0)
            ? request.Departments.Select(d => d.Trim()).Where(d => d.Length > 0).Distinct(StringComparer.OrdinalIgnoreCase).ToList()
            : DefaultDepartmentsForCategory(category);

        var createdDeptNames = new List<string>();
        int deptIdx = 1;
        foreach (var deptName in deptNames)
        {
            var dept = new Department
            {
                BusinessUnitId = business.Id,
                Code = $"{cleanCode}-D{deptIdx:00}",
                Name = deptName,
                Description = $"{deptName} department for {cleanName}",
                IsActive = true
            };
            await _dbContext.Departments.AddAsync(dept, cancellationToken);
            createdDeptNames.Add(deptName);
            deptIdx++;
        }

        // 3. If Hospitality/Bar enabled, optionally provision starter Main Bar & Spirits Counters
        if (business.HasModule(AppModule.BarInventory) && request.AutoCreateStarterBarSetup)
        {
            await _dbContext.BarStations.AddRangeAsync(new[]
            {
                new BarStation
                {
                    BusinessUnitId = business.Id,
                    Code = "MAIN-BAR",
                    Name = "Main Bar (Beer & Soda)",
                    StationType = BarStationType.LocalBeerAndSoda,
                    IsActive = true
                },
                new BarStation
                {
                    BusinessUnitId = business.Id,
                    Code = "SPIRITS-BAR",
                    Name = "Spirits & Cocktail Counter",
                    StationType = BarStationType.Spirits,
                    IsActive = true
                }
            }, cancellationToken);
        }

        // 4. Optional inline Subsidiary Manager invite (strictly scoped to this exact BusinessUnit)
        if (!string.IsNullOrWhiteSpace(request.ManagerEmail) && !string.IsNullOrWhiteSpace(request.ManagerFullName))
        {
            var mgrEmail = request.ManagerEmail.Trim().ToLowerInvariant();
            bool emailTaken = await _dbContext.Users.AnyAsync(u => u.Email.ToLower() == mgrEmail, cancellationToken);
            if (!emailTaken)
            {
                var mgrName = request.ManagerFullName.Trim();
                var initials = BuildInitials(mgrName);
                var role = business.HasModule(AppModule.BarInventory)
                    ? UserRole.BarOperationsManager
                    : UserRole.DepartmentHead;

                var tempPassword = $"Mgq!{Guid.NewGuid().ToString("N")[..10]}";
                var tempPin = Random.Shared.Next(1000, 9999).ToString();
                string pHash = string.Empty, pSalt = string.Empty, pinHash = string.Empty, pinSalt = string.Empty;
                if (_passwordHasher != null) (pHash, pSalt) = _passwordHasher.HashPassword(tempPassword);
                if (_pinHasher != null) (pinHash, pinSalt) = _pinHasher.HashPin(tempPin);

                var userCount = await _dbContext.Users.CountAsync(cancellationToken);
                var mgr = new EmployeeUser
                {
                    EmployeeCode = $"EMP-{1000 + userCount + 1}",
                    FullName = mgrName,
                    Initials = initials,
                    Email = mgrEmail,
                    Department = createdDeptNames.FirstOrDefault() ?? "Management",
                    Role = role,
                    AccountStatus = AccountStatus.Active,
                    Scope = UserScope.BusinessUnit,
                    BusinessUnitId = business.Id,
                    BusinessUnitName = business.Name,
                    OfficeLocation = business.OfficeLocation,
                    PasswordHash = pHash,
                    PasswordSalt = pSalt,
                    PinHash = pinHash,
                    PinSalt = pinSalt,
                    PendingInitialPassword = tempPassword,
                    PendingInitialPin = tempPin,
                    MustChangePassword = true,
                    PinResetDue = true,
                    ActivatedByUserId = request.ActorUserId,
                    ActivatedAt = DateTime.UtcNow
                };
                await _dbContext.Users.AddAsync(mgr, cancellationToken);
            }
        }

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
            0,
            business.TaxIdentificationNumber,
            business.VrnNumber,
            business.Category,
            business.GetEnabledModules().Select(m => m.ToString()).ToList(),
            createdDeptNames
        );
    }

    private async Task<string> GenerateUniqueCodeAsync(string name, CancellationToken ct)
    {
        var cleaned = new string(name.ToUpperInvariant().Where(c => char.IsLetterOrDigit(c) || c == ' ').ToArray());
        var words = cleaned.Split(' ', StringSplitOptions.RemoveEmptyEntries)
            .Where(w => w is not ("MAGIQUE" or "LTD" or "LIMITED" or "GROUP" or "THE" or "AND" or "OF" or "CO"))
            .ToList();
        var key = words.Count > 0 ? words[0] : "UNIT";
        if (key.Length > 6) key = key[..6];
        var baseCode = $"MQ-{key}";
        var candidate = baseCode;
        int n = 2;
        while (await _dbContext.BusinessUnits.AnyAsync(b => b.Code.ToUpper() == candidate, ct))
        {
            candidate = $"{baseCode}-{n++}";
        }
        return candidate;
    }

    private static string NormalizeCategory(string? category, string? businessType)
    {
        if (!string.IsNullOrWhiteSpace(category)) return category.Trim();
        var bt = (businessType ?? string.Empty).ToLowerInvariant();
        if (bt.Contains("bar") || bt.Contains("lounge") || bt.Contains("hospitality") || bt.Contains("restaurant"))
            return "HospitalityBar";
        if (bt.Contains("media") || bt.Contains("film") || bt.Contains("production"))
            return "MediaProduction";
        if (bt.Contains("event") || bt.Contains("sound") || bt.Contains("stage"))
            return "EventsSound";
        return "Corporate";
    }

    private static string DefaultBusinessType(string category) => category switch
    {
        "HospitalityBar" => "Hospitality & Beverage",
        "MediaProduction" => "Production & Creative",
        "EventsSound" => "Stage, Sound & Events",
        "Hybrid" => "Hospitality & Events",
        _ => "Corporate & General Operations"
    };

    private static List<AppModule> ResolveModules(string category, List<string>? requested)
    {
        var list = new List<AppModule>(BusinessUnit.CoreModules);
        if (requested != null && requested.Count > 0)
        {
            foreach (var raw in requested)
            {
                if (Enum.TryParse<AppModule>(raw, true, out var m)) list.Add(m);
            }
            return list;
        }
        if (category.Equals("HospitalityBar", StringComparison.OrdinalIgnoreCase) ||
            category.Equals("Hybrid", StringComparison.OrdinalIgnoreCase))
        {
            list.Add(AppModule.BarInventory);
        }
        return list;
    }

    private static List<string> DefaultDepartmentsForCategory(string category) => category switch
    {
        "HospitalityBar" => new() { "Bar Dispensing", "Floor Service", "Kitchen & Catering", "Main Store", "Hospitality Management", "Finance & Billing" },
        "MediaProduction" => new() { "Production & Media", "Camera & Lighting", "Equipment Store", "Finance & Billing" },
        "EventsSound" => new() { "Stage & Rigging", "Sound & Lighting", "Equipment Store", "Operations & Logistics", "Finance & Billing" },
        "Hybrid" => new() { "Bar Dispensing", "Floor Service", "Events & Equipment", "Main Store", "Management", "Finance & Billing" },
        _ => new() { "Operations", "Finance & Billing", "General Administration" }
    };

    private static string BuildInitials(string fullName)
    {
        var parts = fullName.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length == 0) return "MG";
        if (parts.Length == 1) return parts[0][..Math.Min(2, parts[0].Length)].ToUpperInvariant();
        return $"{char.ToUpperInvariant(parts[0][0])}{char.ToUpperInvariant(parts[^1][0])}";
    }
}
