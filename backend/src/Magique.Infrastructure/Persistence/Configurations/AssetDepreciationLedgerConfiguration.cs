using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class AssetDepreciationLedgerConfiguration : IEntityTypeConfiguration<AssetDepreciationLedger>
{
    public void Configure(EntityTypeBuilder<AssetDepreciationLedger> builder)
    {
        builder.ToTable("asset_depreciation_ledgers", DbSchemas.Assets);

        builder.HasKey(l => l.Id);

        builder.HasIndex(l => new { l.AssetItemId, l.PeriodYear, l.PeriodMonth })
            .IsUnique();

        builder.Property(l => l.OpeningBookValueTzs)
            .HasColumnType("numeric(15,2)")
            .IsRequired();

        builder.Property(l => l.DepreciationAmountTzs)
            .HasColumnType("numeric(15,2)")
            .IsRequired();

        builder.Property(l => l.ClosingBookValueTzs)
            .HasColumnType("numeric(15,2)")
            .IsRequired();

        builder.HasOne<AssetItem>()
            .WithMany()
            .HasForeignKey(l => l.AssetItemId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}
