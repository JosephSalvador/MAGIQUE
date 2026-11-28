using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class PaymentRecordConfiguration : IEntityTypeConfiguration<PaymentRecord>
{
    public void Configure(EntityTypeBuilder<PaymentRecord> builder)
    {
        builder.ToTable("payments", DbSchemas.Finance);

        builder.HasKey(p => p.Id);

        builder.Property(p => p.Amount).HasColumnType("decimal(18,2)");
        builder.Property(p => p.PaymentMethod).HasMaxLength(100);
        builder.Property(p => p.ExternalReference).HasMaxLength(120);
        builder.Property(p => p.ReferenceNote).HasMaxLength(500);
        builder.Property(p => p.VoidReason).HasMaxLength(300);

        builder.HasIndex(p => new { p.BusinessUnitId, p.PaymentDate });

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(p => p.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<EmployeeUser>()
            .WithMany()
            .HasForeignKey(p => p.RecordedByUserId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}
