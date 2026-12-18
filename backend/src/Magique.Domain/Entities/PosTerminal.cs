namespace Magique.Domain.Entities;

/// <summary>
/// Server-registered POS Terminal bound strictly to a single Bar-enabled BusinessUnit (and optional BarStation).
/// Supports both Manager First-Login provisioning and 6-digit one-time Pairing Codes from the Web Portal.
/// </summary>
public class PosTerminal
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid? BarStationId { get; set; }
    public string TerminalCode { get; set; } = string.Empty; // e.g. "POS-BAR-01"
    public string Name { get; set; } = string.Empty;         // e.g. "Main Bar Counter POS"
    public string DeviceToken { get; set; } = string.Empty;  // Signed/random secret bound to device
    public string? PairingCode { get; set; }                 // 6-digit one-time pairing code (cleared once paired)
    public DateTime? PairingCodeExpiresAt { get; set; }
    public bool IsPaired { get; set; } = false;
    public bool IsActive { get; set; } = true;
    public Guid? RegisteredByUserId { get; set; }
    public DateTime? PairedAt { get; set; }
    public DateTime? LastSeenAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
