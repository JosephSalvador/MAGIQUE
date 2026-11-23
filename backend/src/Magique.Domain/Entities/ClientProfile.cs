namespace Magique.Domain.Entities;

public class ClientProfile
{
    public Guid Id { get; set; } = Guid.NewGuid();

    // Core details
    public string Name { get; set; } = string.Empty;
    public string? TinNumber { get; set; }
    public string? VrnNumber { get; set; }
    public string BillingAddress { get; set; } = string.Empty;

    // Contact Info
    public string? ContactPerson { get; set; }
    public string? Email { get; set; }
    public string? Phone { get; set; }

    // Enterprise Billing
    public decimal? MaxCreditLimit { get; set; }

    // Tracking
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAt { get; set; }
}
