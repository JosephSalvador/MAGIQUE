using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class RefreshTokenConfiguration : IEntityTypeConfiguration<RefreshToken>
{
    public void Configure(EntityTypeBuilder<RefreshToken> builder)
    {
        builder.ToTable("refresh_tokens", DbSchemas.Iam);

        builder.HasKey(r => r.Id);

        builder.Property(r => r.TokenHash)
            .IsRequired()
            .HasMaxLength(64);

        builder.HasIndex(r => r.TokenHash)
            .IsUnique();

        builder.Property(r => r.UserId)
            .IsRequired();

        builder.HasIndex(r => r.UserId);

        builder.Property(r => r.CreatedByIp)
            .HasMaxLength(64);

        builder.Property(r => r.RevokedReason)
            .HasMaxLength(256);

        builder.Property(r => r.ReplacedByTokenHash)
            .HasMaxLength(64);

        builder.HasOne<EmployeeUser>()
            .WithMany()
            .HasForeignKey(r => r.UserId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}
