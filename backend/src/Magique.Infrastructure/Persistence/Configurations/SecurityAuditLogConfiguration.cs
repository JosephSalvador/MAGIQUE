using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class SecurityAuditLogConfiguration : IEntityTypeConfiguration<SecurityAuditLog>
{
    public void Configure(EntityTypeBuilder<SecurityAuditLog> builder)
    {
        builder.ToTable("security_audit_logs", DbSchemas.Audit);

        builder.HasKey(a => a.Id);

        builder.Property(a => a.SequenceNumber)
            .IsRequired();

        builder.HasIndex(a => a.SequenceNumber)
            .IsUnique();

        builder.Property(a => a.PreviousHash)
            .IsRequired()
            .HasMaxLength(64);

        builder.Property(a => a.CurrentHash)
            .IsRequired()
            .HasMaxLength(64);

        builder.HasIndex(a => a.CurrentHash)
            .IsUnique();

        builder.Property(a => a.Timestamp)
            .IsRequired();

        builder.HasIndex(a => a.Timestamp);

        builder.Property(a => a.ActorEmployeeCode)
            .HasMaxLength(32);

        builder.Property(a => a.ActorName)
            .HasMaxLength(128);

        builder.Property(a => a.Action)
            .IsRequired()
            .HasMaxLength(64);

        builder.HasIndex(a => a.Action);

        builder.Property(a => a.Category)
            .IsRequired()
            .HasMaxLength(32);

        builder.Property(a => a.Resource)
            .IsRequired()
            .HasMaxLength(64);

        builder.Property(a => a.ResourceId)
            .HasMaxLength(64);

        builder.Property(a => a.BusinessUnitName)
            .HasMaxLength(128);

        builder.Property(a => a.IpAddress)
            .HasMaxLength(64);

        builder.Property(a => a.UserAgent)
            .HasMaxLength(512);

        builder.Property(a => a.FailureReason)
            .HasMaxLength(512);

        builder.Property(a => a.MetadataJson)
            .HasColumnType("text");
    }
}
