using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Master catalog of fixed-asset categories with standardized IAS 16 depreciation defaults.
/// </summary>
public class AssetCategory
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Code { get; set; } = string.Empty; // e.g. CAT-CAM, CAT-CPU, CAT-VEH
    public string Name { get; set; } = string.Empty; // e.g. Cameras, Computers, Vehicles
    public AssetClass AssetClass { get; set; } = AssetClass.MediaAndProduction;
    public DepreciationMethod DefaultDepreciationMethod { get; set; } = DepreciationMethod.StraightLine;
    public int DefaultUsefulLifeMonths { get; set; } = 36;
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
