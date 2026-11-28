namespace Magique.Domain.Entities;

public class ClientProfile
{
    public Guid Id { get; set; } = Guid.NewGuid();

    // Enterprise Client Identity & Scoping
    public string? ClientCode { get; set; } // e.g. CLT-1001
    public Guid? BusinessUnitId { get; set; } // null = Group-wide client
    public Guid? PortalUserId { get; set; } // Optional FK to iam.users for future Client Portal access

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
    public int PaymentTermsDays { get; set; } = 14;
    public bool IsActive { get; set; } = true;
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }

    // Tracking
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAt { get; set; }
}
