namespace Magique.Domain.Entities;

/// <summary>
/// Atomic, gap-safe sequence counter for official staff & identity codes.
/// Reserves 0001–1000 for Founders, Board, Executives, and legacy seeded staff.
/// Auto-assigned codes start at 1001 (e.g., EMP-1001, CON-1001, EXT-1001, CLI-1001).
/// </summary>
public class IdentityCodeSequence
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Prefix { get; set; } = "EMP";
    public int CurrentValue { get; set; } = 1000;
    public int MinPadding { get; set; } = 4;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
