using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public class BusinessUnit
{
    public static readonly AppModule[] CoreModules =
    {
        AppModule.SystemHub,
        AppModule.FinanceAccounting,
        AppModule.AssetManagement,
        AppModule.InvoiceManagement,
        AppModule.UsersAccess,
        AppModule.AuditLogs,
        AppModule.Settings
    };

    public Guid Id { get; set; } = Guid.NewGuid();
    public string Code { get; set; } = string.Empty; // e.g. "MQ-MEDIA", "MQ-LOUNGE", "MQ-EVENTS"
    public string Name { get; set; } = string.Empty; // e.g. "Magique Media & Film Studios Ltd"
    public string Category { get; set; } = "Corporate"; // HospitalityBar, MediaProduction, EventsSound, Corporate, Hybrid
    public string BusinessType { get; set; } = string.Empty; // Display label: Hospitality & Beverage, Production & Creative, etc.
    public string EnabledModulesCsv { get; set; } = "FinanceAccounting,AssetManagement,InvoiceManagement,UsersAccess,AuditLogs,Settings";
    public string OfficeLocation { get; set; } = string.Empty; // e.g. "Masaki Creative Hub, Dar es Salaam"
    public string? TaxIdentificationNumber { get; set; }
    public string? VrnNumber { get; set; }
    public string Currency { get; set; } = "TZS";
    public bool IsActive { get; set; } = true;
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public IReadOnlyList<AppModule> GetEnabledModules()
    {
        var set = new HashSet<AppModule>(CoreModules);
        if (!string.IsNullOrWhiteSpace(EnabledModulesCsv))
        {
            foreach (var raw in EnabledModulesCsv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
            {
                if (Enum.TryParse<AppModule>(raw, true, out var mod))
                {
                    set.Add(mod);
                }
            }
        }
        else if (IsHospitalityCategory())
        {
            set.Add(AppModule.BarInventory);
        }
        return set.ToList();
    }

    public bool IsHospitalityCategory()
    {
        var cat = (Category ?? string.Empty).Trim();
        var bt = (BusinessType ?? string.Empty).Trim();
        return cat.Equals("HospitalityBar", StringComparison.OrdinalIgnoreCase)
            || cat.Equals("Hybrid", StringComparison.OrdinalIgnoreCase)
            || bt.Contains("Hospitality", StringComparison.OrdinalIgnoreCase)
            || bt.Contains("Bar", StringComparison.OrdinalIgnoreCase)
            || bt.Contains("Lounge", StringComparison.OrdinalIgnoreCase);
    }

    public bool HasModule(AppModule module) => GetEnabledModules().Contains(module);

    public void SetEnabledModules(IEnumerable<AppModule>? modules)
    {
        var set = new HashSet<AppModule>(CoreModules);
        if (modules != null)
        {
            foreach (var m in modules) set.Add(m);
        }
        EnabledModulesCsv = string.Join(',', set.Select(m => m.ToString()));
        UpdatedAt = DateTime.UtcNow;
    }

    public void UpdateDetails(string name, string officeLocation, string businessType)
    {
        Name = name.Trim();
        OfficeLocation = officeLocation.Trim();
        BusinessType = businessType.Trim();
        UpdatedAt = DateTime.UtcNow;
    }
}
