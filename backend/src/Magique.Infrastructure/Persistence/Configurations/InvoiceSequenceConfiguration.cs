using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class InvoiceSequenceConfiguration : IEntityTypeConfiguration<InvoiceSequence>
{
    public void Configure(EntityTypeBuilder<InvoiceSequence> builder)
    {
        builder.ToTable("invoice_sequences", DbSchemas.Finance);

        builder.HasKey(s => s.Id);

        // A sequence is unique per BU, DocumentType, and YearMonth
        builder.HasIndex(s => new { s.BusinessUnitId, s.DocumentType, s.YearMonth }).IsUnique();

        builder.Property(s => s.DocumentType).IsRequired().HasMaxLength(10);
        builder.Property(s => s.YearMonth).IsRequired().HasMaxLength(10);

        // Concurrency token for gapless generation
        builder.Property(s => s.RowVersion).IsRowVersion();

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(s => s.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}
