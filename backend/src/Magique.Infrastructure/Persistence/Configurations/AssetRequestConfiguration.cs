using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class AssetRequestConfiguration : IEntityTypeConfiguration<AssetRequest>
{
    public void Configure(EntityTypeBuilder<AssetRequest> builder)
    {
        builder.ToTable("asset_requests", DbSchemas.Assets);

        builder.HasKey(r => r.Id);

        builder.Property(r => r.BusinessUnitName)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(r => r.OfficeLocation)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(r => r.RequestCode)
            .IsRequired()
            .HasMaxLength(64);

        builder.HasIndex(r => r.RequestCode)
            .IsUnique();

        builder.Property(r => r.AssetName)
            .IsRequired()
            .HasMaxLength(256);

        builder.Property(r => r.AssetValueTzs)
            .HasColumnType("numeric(15,2)");

        builder.Property(r => r.RequesterName)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(r => r.RequesterInitials)
            .HasMaxLength(8);

        builder.Property(r => r.Department)
            .IsRequired()
            .HasMaxLength(64);

        builder.Property(r => r.DateRangeText)
            .HasMaxLength(128);

        builder.Property(r => r.BusinessPurpose)
            .IsRequired()
            .HasMaxLength(1024);

        builder.Property(r => r.ValueTier)
            .HasMaxLength(32);

        builder.Property(r => r.Status)
            .IsRequired()
            .HasConversion<string>();

        builder.Property(r => r.ReviewNotes)
            .HasMaxLength(1024);

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(r => r.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AssetItem>()
            .WithMany()
            .HasForeignKey(r => r.AssetId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}
