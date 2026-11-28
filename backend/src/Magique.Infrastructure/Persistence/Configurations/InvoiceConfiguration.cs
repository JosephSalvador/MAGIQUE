using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class InvoiceConfiguration : IEntityTypeConfiguration<Invoice>
{
    public void Configure(EntityTypeBuilder<Invoice> builder)
    {
        builder.ToTable("invoices", DbSchemas.Finance);

        builder.HasKey(i => i.Id);

        // Strict Sequence Enforcement
        builder.Property(i => i.InvoiceNumber).IsRequired().HasMaxLength(50);
        builder.HasIndex(i => new { i.BusinessUnitId, i.InvoiceNumber }).IsUnique();

        builder.Property(i => i.WalkInClientName).HasMaxLength(200);
        builder.Property(i => i.WalkInClientTin).HasMaxLength(50);

        builder.Property(i => i.CurrencyCode).HasMaxLength(10);
        builder.Property(i => i.ExchangeRate).HasColumnType("decimal(18,4)");
        builder.Property(i => i.ClientPoNumber).HasMaxLength(100);
        builder.Property(i => i.EfdReceiptCode).HasMaxLength(120);

        builder.Property(i => i.PersistedSubtotal).HasColumnType("numeric(18,2)").HasDefaultValue(0m);
        builder.Property(i => i.PersistedVat).HasColumnType("numeric(18,2)").HasDefaultValue(0m);
        builder.Property(i => i.PersistedGrandTotal).HasColumnType("numeric(18,2)").HasDefaultValue(0m);
        builder.Property(i => i.PersistedAmountPaid).HasColumnType("numeric(18,2)").HasDefaultValue(0m);

        // Foreign Keys
        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(i => i.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<EmployeeUser>()
            .WithMany()
            .HasForeignKey(i => i.CreatedByUserId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<Invoice>()
            .WithMany()
            .HasForeignKey(i => i.ParentInvoiceId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne(i => i.ClientProfile)
            .WithMany()
            .HasForeignKey(i => i.ClientProfileId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasMany(i => i.Items)
            .WithOne(li => li.Invoice)
            .HasForeignKey(li => li.InvoiceId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasMany(i => i.Payments)
            .WithOne(p => p.Invoice)
            .HasForeignKey(p => p.InvoiceId)
            .OnDelete(DeleteBehavior.Cascade);

        // Ignore derived C# convenience properties (persisted columns above hold SQL-queryable snapshots)
        builder.Ignore(i => i.TotalSubtotal);
        builder.Ignore(i => i.TotalVat);
        builder.Ignore(i => i.GrandTotal);
        builder.Ignore(i => i.AmountPaid);
        builder.Ignore(i => i.BalanceDue);
    }
}
