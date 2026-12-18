using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class PosTerminalConfiguration : IEntityTypeConfiguration<PosTerminal>
{
    public void Configure(EntityTypeBuilder<PosTerminal> builder)
    {
        builder.ToTable("pos_terminals", DbSchemas.Hospitality);
        builder.HasKey(t => t.Id);

        builder.Property(t => t.TerminalCode)
            .IsRequired()
            .HasMaxLength(64);

        builder.Property(t => t.Name)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(t => t.DeviceToken)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(t => t.PairingCode)
            .HasMaxLength(16);

        builder.HasIndex(t => t.BusinessUnitId);
        builder.HasIndex(t => t.DeviceToken).IsUnique();
        builder.HasIndex(t => t.PairingCode);
    }
}
