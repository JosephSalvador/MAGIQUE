using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class ClientProfileConfiguration : IEntityTypeConfiguration<ClientProfile>
{
    public void Configure(EntityTypeBuilder<ClientProfile> builder)
    {
        builder.ToTable("clients", DbSchemas.Finance);

        builder.HasKey(c => c.Id);

        builder.Property(c => c.ClientCode).HasMaxLength(32);
        builder.HasIndex(c => c.ClientCode)
            .IsUnique()
            .HasFilter("\"ClientCode\" IS NOT NULL");

        builder.Property(c => c.Name).IsRequired().HasMaxLength(255);
        builder.Property(c => c.TinNumber).HasMaxLength(50);
        builder.Property(c => c.VrnNumber).HasMaxLength(50);
        builder.Property(c => c.ContactPerson).HasMaxLength(255);
        builder.Property(c => c.Email).HasMaxLength(255);
        builder.Property(c => c.Phone).HasMaxLength(50);
        builder.Property(c => c.MaxCreditLimit).HasColumnType("decimal(18,2)");

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(c => c.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<EmployeeUser>()
            .WithMany()
            .HasForeignKey(c => c.PortalUserId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}
