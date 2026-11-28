using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Normalized physical branch, studio, warehouse, bar station, or storage area under a BusinessUnit.
/// </summary>
public class Location
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public string Code { get; set; } = string.Empty; // e.g. LOC-MEDIA-HQ, LOC-LOUNGE-BAR
    public string Name { get; set; } = string.Empty; // e.g. Masaki Creative Hub, Front Bar Station
    public LocationType LocationType { get; set; } = LocationType.Branch;
    public string Address { get; set; } = string.Empty;
    public bool IsPrimary { get; set; } = false;
    public bool IsActive { get; set; } = true;
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
