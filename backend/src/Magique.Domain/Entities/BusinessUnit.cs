namespace Magique.Domain.Entities;

public class BusinessUnit
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Code { get; set; } = string.Empty; // e.g. "MQ-MEDIA", "MQ-LOUNGE", "MQ-EVENTS"
    public string Name { get; set; } = string.Empty; // e.g. "Magique Media & Film Studios Ltd"
    public string BusinessType { get; set; } = string.Empty; // Production, Hospitality, Events, Logistics
    public string OfficeLocation { get; set; } = string.Empty; // e.g. "Masaki Creative Hub, Dar es Salaam"
    public string? TaxIdentificationNumber { get; set; }
    public string? VrnNumber { get; set; }
    public string Currency { get; set; } = "TZS";
    public bool IsActive { get; set; } = true;
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    public void UpdateDetails(string name, string officeLocation, string businessType)
    {
        Name = name.Trim();
        OfficeLocation = officeLocation.Trim();
        BusinessType = businessType.Trim();
        UpdatedAt = DateTime.UtcNow;
    }
}
