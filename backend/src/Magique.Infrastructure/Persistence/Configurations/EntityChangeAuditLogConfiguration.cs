using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class EntityChangeAuditLogConfiguration : IEntityTypeConfiguration<EntityChangeAuditLog>
{
    public void Configure(EntityTypeBuilder<EntityChangeAuditLog> builder)
    {
        builder.ToTable("entity_change_audit_logs", DbSchemas.Audit);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.CorrelationId).HasMaxLength(80);
        builder.Property(x => x.ActorEmployeeCode).IsRequired().HasMaxLength(40);
        builder.Property(x => x.ActorName).IsRequired().HasMaxLength(160);
        builder.Property(x => x.Module).IsRequired().HasMaxLength(40);
        builder.Property(x => x.EntityName).IsRequired().HasMaxLength(120);
        builder.Property(x => x.EntityId).IsRequired().HasMaxLength(80);
        builder.Property(x => x.Operation).IsRequired().HasMaxLength(20);
        builder.Property(x => x.ChangedColumns).HasMaxLength(1000);
        builder.HasIndex(x => x.Timestamp);
        builder.HasIndex(x => new { x.Module, x.Timestamp });
        builder.HasIndex(x => new { x.EntityName, x.EntityId });
        builder.HasIndex(x => x.ActorUserId);
    }
}
