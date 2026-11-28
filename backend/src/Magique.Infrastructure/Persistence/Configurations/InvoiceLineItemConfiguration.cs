using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class InvoiceLineItemConfiguration : IEntityTypeConfiguration<InvoiceLineItem>
{
    public void Configure(EntityTypeBuilder<InvoiceLineItem> builder)
    {
        builder.ToTable("invoice_line_items", DbSchemas.Finance);

        builder.HasKey(li => li.Id);

        builder.Property(li => li.Description).IsRequired().HasMaxLength(500);
        builder.Property(li => li.SourceType).HasMaxLength(48);

        // Critical: Financial precision
        builder.Property(li => li.UnitPrice).HasColumnType("decimal(18,2)");
        builder.Property(li => li.Discount).HasColumnType("decimal(18,2)");
        builder.Property(li => li.DiscountPercentage).HasColumnType("decimal(5,2)");

        // Ignore calculated properties
        builder.Ignore(li => li.CalculatedDiscount);
        builder.Ignore(li => li.Subtotal);
        builder.Ignore(li => li.VatAmount);
        builder.Ignore(li => li.Total);
    }
}
