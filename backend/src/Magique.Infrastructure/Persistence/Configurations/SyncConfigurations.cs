using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class SyncNodeConfiguration : IEntityTypeConfiguration<SyncNode>
{
    public void Configure(EntityTypeBuilder<SyncNode> builder)
    {
        builder.ToTable("sync_nodes", DbSchemas.Sync);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.NodeId).IsRequired().HasMaxLength(80);
        builder.Property(x => x.DisplayName).IsRequired().HasMaxLength(160);
        builder.Property(x => x.NodeRole).IsRequired().HasMaxLength(32);
        builder.Property(x => x.AllowedBusinessUnitIdsCsv).HasMaxLength(2000);
        builder.Property(x => x.SecretHash).IsRequired().HasMaxLength(128);
        builder.Property(x => x.SigningSecret).IsRequired().HasMaxLength(256);
        builder.HasIndex(x => x.NodeId).IsUnique();
    }
}

public class SyncOutboxEventConfiguration : IEntityTypeConfiguration<SyncOutboxEvent>
{
    public void Configure(EntityTypeBuilder<SyncOutboxEvent> builder)
    {
        builder.ToTable("sync_outbox_events", DbSchemas.Sync);
        builder.HasKey(x => x.SequenceNumber);
        builder.Property(x => x.SequenceNumber).ValueGeneratedOnAdd();
        builder.Property(x => x.OriginNodeId).IsRequired().HasMaxLength(80);
        builder.Property(x => x.EntityName).IsRequired().HasMaxLength(120);
        builder.Property(x => x.EntityId).IsRequired().HasMaxLength(120);
        builder.Property(x => x.Operation).IsRequired().HasMaxLength(24);
        builder.Property(x => x.DeliveryState).IsRequired().HasMaxLength(24);
        builder.Property(x => x.LastError).HasMaxLength(1000);
        builder.HasIndex(x => x.EventId).IsUnique();
        builder.HasIndex(x => new { x.DeliveryState, x.NextRetryAtUtc, x.Priority, x.SequenceNumber });
        builder.HasIndex(x => new { x.BusinessUnitId, x.SequenceNumber });
    }
}

public class SyncInboxEventConfiguration : IEntityTypeConfiguration<SyncInboxEvent>
{
    public void Configure(EntityTypeBuilder<SyncInboxEvent> builder)
    {
        builder.ToTable("sync_inbox_events", DbSchemas.Sync);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.SourceNodeId).IsRequired().HasMaxLength(80);
        builder.Property(x => x.EntityName).IsRequired().HasMaxLength(120);
        builder.Property(x => x.EntityId).IsRequired().HasMaxLength(120);
        builder.Property(x => x.Operation).IsRequired().HasMaxLength(24);
        builder.Property(x => x.Status).IsRequired().HasMaxLength(32);
        builder.Property(x => x.ConflictResolution).HasMaxLength(500);
        builder.Property(x => x.ErrorMessage).HasMaxLength(1000);
        builder.HasIndex(x => x.EventId).IsUnique();
        builder.HasIndex(x => new { x.SourceNodeId, x.SourceSequence });
        builder.HasIndex(x => new { x.Status, x.ReceivedAtUtc });
    }
}

public class SyncCheckpointConfiguration : IEntityTypeConfiguration<SyncCheckpoint>
{
    public void Configure(EntityTypeBuilder<SyncCheckpoint> builder)
    {
        builder.ToTable("sync_checkpoints", DbSchemas.Sync);
        builder.HasKey(x => x.PeerNodeId);
        builder.Property(x => x.PeerNodeId).HasMaxLength(80);
        builder.Property(x => x.Status).IsRequired().HasMaxLength(32);
        builder.Property(x => x.LastError).HasMaxLength(1000);
    }
}

public class SyncConflictRecordConfiguration : IEntityTypeConfiguration<SyncConflictRecord>
{
    public void Configure(EntityTypeBuilder<SyncConflictRecord> builder)
    {
        builder.ToTable("sync_conflicts", DbSchemas.Sync);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.SourceNodeId).IsRequired().HasMaxLength(80);
        builder.Property(x => x.EntityName).IsRequired().HasMaxLength(120);
        builder.Property(x => x.EntityId).IsRequired().HasMaxLength(120);
        builder.Property(x => x.Policy).IsRequired().HasMaxLength(64);
        builder.Property(x => x.WinningSide).IsRequired().HasMaxLength(64);
        builder.Property(x => x.Summary).IsRequired().HasMaxLength(500);
        builder.HasIndex(x => x.EventId);
        builder.HasIndex(x => x.ResolvedAtUtc);
    }
}

public class SyncAttachmentTransferConfiguration : IEntityTypeConfiguration<SyncAttachmentTransfer>
{
    public void Configure(EntityTypeBuilder<SyncAttachmentTransfer> builder)
    {
        builder.ToTable("sync_attachments", DbSchemas.Sync);
        builder.HasKey(x => x.Id);
        builder.Property(x => x.StorageKey).IsRequired().HasMaxLength(256);
        builder.Property(x => x.StorageArea).IsRequired().HasMaxLength(32);
        builder.Property(x => x.Sha256Hash).IsRequired().HasMaxLength(64);
        builder.Property(x => x.ContentType).IsRequired().HasMaxLength(120);
        builder.Property(x => x.Direction).IsRequired().HasMaxLength(16);
        builder.Property(x => x.Status).IsRequired().HasMaxLength(24);
        builder.Property(x => x.LastError).HasMaxLength(1000);
        builder.HasIndex(x => new { x.StorageKey, x.Direction }).IsUnique();
        builder.HasIndex(x => new { x.Status, x.NextRetryAtUtc });
    }
}
