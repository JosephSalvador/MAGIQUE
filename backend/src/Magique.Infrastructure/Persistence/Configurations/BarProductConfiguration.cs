using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class BarProductConfiguration : IEntityTypeConfiguration<BarProduct>
{
    public void Configure(EntityTypeBuilder<BarProduct> builder)
    {
        builder.ToTable("bar_products", DbSchemas.Hospitality);

        builder.Property(p => p.MainStoreUnits).IsConcurrencyToken();
        builder.Property(p => p.FrontBarUnits).IsConcurrencyToken();
        builder.HasKey(b => b.Id);

        builder.Property(b => b.Code).IsRequired().HasMaxLength(64);
        builder.HasIndex(b => new { b.BusinessUnitId, b.Code }).IsUnique();

        builder.Property(b => b.Name).IsRequired().HasMaxLength(200);
        builder.Property(b => b.Category).IsRequired().HasMaxLength(80);
        builder.Property(b => b.UnitType).IsRequired().HasMaxLength(32);
        builder.Property(b => b.TrackingMode).IsRequired().HasConversion<string>().HasMaxLength(32);
        builder.Property(b => b.BusinessUnitName).HasMaxLength(200);
        builder.Property(b => b.OfficeLocation).HasMaxLength(200);
        builder.Property(b => b.CostPriceTzs).HasColumnType("numeric(18,2)").HasDefaultValue(0m);
        builder.Property(b => b.PriceTzs).HasColumnType("numeric(18,2)");
        builder.Property(b => b.TotSellingPriceTzs).HasColumnType("numeric(18,2)").HasDefaultValue(0m);
        builder.Property(b => b.PourToleranceTots).HasColumnType("numeric(6,2)").HasDefaultValue(2.0m);
        builder.Property(b => b.ImageUrl).HasMaxLength(1024);
        builder.Property(b => b.AllergenTags).HasMaxLength(240);

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(b => b.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<Location>()
            .WithMany()
            .HasForeignKey(b => b.LocationId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<Vendor>()
            .WithMany()
            .HasForeignKey(b => b.SupplierVendorId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<BarStation>()
            .WithMany()
            .HasForeignKey(b => b.DefaultStationId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}
