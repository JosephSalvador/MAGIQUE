using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class PreventiveMaintenanceScheduleConfiguration : IEntityTypeConfiguration<PreventiveMaintenanceSchedule>
{
    public void Configure(EntityTypeBuilder<PreventiveMaintenanceSchedule> builder)
    {
        builder.ToTable("preventive_maintenance_schedules", DbSchemas.Assets);

        builder.HasKey(s => s.Id);

        builder.HasIndex(s => s.AssetItemId);
        builder.HasIndex(s => s.NextDueDate);

        builder.Property(s => s.TaskTitle)
            .IsRequired()
            .HasMaxLength(256);

        builder.Property(s => s.EstimatedCostTzs)
            .HasColumnType("numeric(15,2)");

        builder.Property(s => s.AssignedFundiName)
            .HasMaxLength(128);

        builder.Property(s => s.AssignedFundiPhone)
            .HasMaxLength(64);

        builder.HasOne<AssetItem>()
            .WithMany()
            .HasForeignKey(s => s.AssetItemId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}
