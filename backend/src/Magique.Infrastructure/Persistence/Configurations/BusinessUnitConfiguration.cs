using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class BusinessUnitConfiguration : IEntityTypeConfiguration<BusinessUnit>
{
    public void Configure(EntityTypeBuilder<BusinessUnit> builder)
    {
        builder.ToTable("business_units", DbSchemas.Org);

        builder.HasKey(b => b.Id);

        builder.Property(b => b.Code)
            .IsRequired()
            .HasMaxLength(32);

        builder.HasIndex(b => b.Code)
            .IsUnique();

        builder.Property(b => b.Name)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(b => b.Category)
            .IsRequired()
            .HasMaxLength(64)
            .HasDefaultValue("Corporate");

        builder.Property(b => b.BusinessType)
            .IsRequired()
            .HasMaxLength(64);

        builder.Property(b => b.EnabledModulesCsv)
            .IsRequired()
            .HasMaxLength(512)
            .HasDefaultValue("FinanceAccounting,AssetManagement,InvoiceManagement,UsersAccess,AuditLogs,Settings");

        builder.Property(b => b.OfficeLocation)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(b => b.TaxIdentificationNumber)
            .HasMaxLength(64);

        builder.Property(b => b.VrnNumber)
            .HasMaxLength(64);

        builder.Property(b => b.Currency)
            .IsRequired()
            .HasMaxLength(8);
    }
}
