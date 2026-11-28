using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class AssetItemConfiguration : IEntityTypeConfiguration<AssetItem>
{
    public void Configure(EntityTypeBuilder<AssetItem> builder)
    {
        builder.ToTable("asset_items", DbSchemas.Assets);

        builder.HasKey(a => a.Id);

        builder.Property(a => a.BusinessUnitName)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(a => a.OfficeLocation)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(a => a.AssetClass)
            .IsRequired()
            .HasConversion<string>();

        builder.HasIndex(a => a.AssetClass);

        builder.Property(a => a.Code)
            .IsRequired()
            .HasMaxLength(64);

        builder.HasIndex(a => a.Code)
            .IsUnique();

        builder.Property(a => a.ShortTag)
            .IsRequired()
            .HasMaxLength(32)
            .HasDefaultValue(string.Empty);

        builder.HasIndex(a => a.ShortTag);

        builder.Property(a => a.TrackingType)
            .IsRequired()
            .HasConversion<string>();

        builder.Property(a => a.Name)
            .IsRequired()
            .HasMaxLength(256);

        builder.Property(a => a.SerialNumber)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(a => a.Category)
            .IsRequired()
            .HasMaxLength(64);

        builder.Property(a => a.Status)
            .IsRequired()
            .HasConversion<string>();

        builder.Property(a => a.ValueTzs)
            .HasColumnType("numeric(15,2)")
            .IsRequired();

        // Depreciation & Fixed Asset Valuation
        builder.Property(a => a.DepreciationMethod)
            .IsRequired()
            .HasConversion<string>();

        builder.Property(a => a.UsefulLifeMonths)
            .IsRequired()
            .HasDefaultValue(36);

        builder.Property(a => a.SalvageValueTzs)
            .HasColumnType("numeric(15,2)")
            .IsRequired()
            .HasDefaultValue(0.0m);

        builder.Property(a => a.AccumulatedDepreciationTzs)
            .HasColumnType("numeric(15,2)")
            .IsRequired()
            .HasDefaultValue(0.0m);

        builder.Property(a => a.CurrentBookValueTzs)
            .HasColumnType("numeric(15,2)")
            .IsRequired()
            .HasDefaultValue(0.0m);

        builder.Property(a => a.ClassAttributesJson)
            .HasColumnType("jsonb");

        builder.Property(a => a.TotalQuantity)
            .IsRequired()
            .HasDefaultValue(1);

        builder.Property(a => a.AvailableQuantity)
            .IsRequired()
            .HasDefaultValue(1);

        builder.Property(a => a.MasterPhotoUrl)
            .HasMaxLength(1024);

        builder.Property(a => a.MasterPhotoSha256)
            .HasMaxLength(64);

        builder.Property(a => a.StorageLocationNote)
            .HasMaxLength(256);

        builder.Property(a => a.CurrentAssignedUserName)
            .HasMaxLength(128);

        builder.Property(a => a.CurrentPurpose)
            .HasConversion<string>();

        builder.Property(a => a.CurrentProjectName)
            .HasMaxLength(256);

        builder.Property(a => a.ConditionNotes)
            .HasMaxLength(2048);

        builder.Property(a => a.PendingRepairNotes)
            .HasMaxLength(2048);

        builder.Property(a => a.PendingRepairPhotoUrl)
            .HasMaxLength(1024);

        builder.Property(a => a.LastRepairCostTzs)
            .HasColumnType("numeric(15,2)");

        builder.Property(a => a.LastRepairInvoiceRef)
            .HasMaxLength(128);

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(a => a.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<Location>()
            .WithMany()
            .HasForeignKey(a => a.LocationId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<AssetCategory>()
            .WithMany()
            .HasForeignKey(a => a.CategoryId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}
