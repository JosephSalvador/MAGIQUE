using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class InvoiceConfiguration : IEntityTypeConfiguration<Invoice>
{
    public void Configure(EntityTypeBuilder<Invoice> builder)
    {
        builder.HasKey(i => i.Id);

        // Strict Sequence Enforcement
        builder.Property(i => i.InvoiceNumber).IsRequired().HasMaxLength(50);
        builder.HasIndex(i => new { i.BusinessUnitId, i.InvoiceNumber }).IsUnique();

        builder.Property(i => i.WalkInClientName).HasMaxLength(200);
        builder.Property(i => i.WalkInClientTin).HasMaxLength(50);

        builder.Property(i => i.CurrencyCode).HasMaxLength(10);
        builder.Property(i => i.ExchangeRate).HasColumnType("decimal(18,4)");
        builder.Property(i => i.ClientPoNumber).HasMaxLength(100);

        // Navigation Properties
        builder.HasOne(i => i.ClientProfile)
            .WithMany()
            .HasForeignKey(i => i.ClientProfileId)
            .OnDelete(DeleteBehavior.Restrict); // Don't delete invoices if a client is deleted (or vice versa)

        builder.HasMany(i => i.Items)
            .WithOne(li => li.Invoice)
            .HasForeignKey(li => li.InvoiceId)
            .OnDelete(DeleteBehavior.Cascade); // Deleting draft invoice deletes its items

        builder.HasMany(i => i.Payments)
            .WithOne(p => p.Invoice)
            .HasForeignKey(p => p.InvoiceId)
            .OnDelete(DeleteBehavior.Cascade);

        // Ignore calculated properties
        builder.Ignore(i => i.TotalSubtotal);
        builder.Ignore(i => i.TotalVat);
        builder.Ignore(i => i.GrandTotal);
        builder.Ignore(i => i.AmountPaid);
        builder.Ignore(i => i.BalanceDue);
    }
}
