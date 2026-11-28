using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class AssetCheckoutLogConfiguration : IEntityTypeConfiguration<AssetCheckoutLog>
{
    public void Configure(EntityTypeBuilder<AssetCheckoutLog> builder)
    {
        builder.ToTable("asset_checkout_logs", DbSchemas.Assets);

        builder.HasKey(l => l.Id);

        builder.Property(l => l.BusinessUnitName)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(l => l.OfficeLocation)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(l => l.AssetCode)
            .IsRequired()
            .HasMaxLength(64);

        builder.Property(l => l.ShortTag)
            .HasMaxLength(32)
            .HasDefaultValue(string.Empty);

        builder.Property(l => l.AssetName)
            .IsRequired()
            .HasMaxLength(256);

        builder.Property(l => l.QuantityCheckedOut)
            .IsRequired()
            .HasDefaultValue(1);

        builder.Property(l => l.PurposeType)
            .IsRequired()
            .HasConversion<string>();

        builder.Property(l => l.ProjectOrGigName)
            .HasMaxLength(256);

        builder.Property(l => l.BorrowerName)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(l => l.StoreKeeperName)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(l => l.BaselinePhotoUrlAtCheckout)
            .HasMaxLength(1024);

        builder.Property(l => l.ReturnStoreKeeperName)
            .HasMaxLength(128);

        builder.Property(l => l.DamagePhotoUrl)
            .HasMaxLength(1024);

        builder.Property(l => l.DamagePhotoSha256)
            .HasMaxLength(64);

        builder.Property(l => l.DamageDescription)
            .HasMaxLength(2048);

        builder.Property(l => l.EstimatedRepairCostTzs)
            .HasColumnType("numeric(15,2)");

        builder.Property(l => l.ConditionAtReturn)
            .HasMaxLength(512);

        builder.Property(l => l.ActualRepairCostTzs)
            .HasColumnType("numeric(15,2)");

        builder.Property(l => l.RepairInvoiceRef)
            .HasMaxLength(128);

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(l => l.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AssetItem>()
            .WithMany()
            .HasForeignKey(l => l.AssetId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AssetRequest>()
            .WithMany()
            .HasForeignKey(l => l.RequestId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}
