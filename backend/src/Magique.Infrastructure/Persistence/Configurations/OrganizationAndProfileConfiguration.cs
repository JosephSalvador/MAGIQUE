using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class DepartmentConfiguration : IEntityTypeConfiguration<Department>
{
    public void Configure(EntityTypeBuilder<Department> builder)
    {
        builder.ToTable("departments", DbSchemas.Org);

        builder.HasKey(d => d.Id);

        builder.Property(d => d.Code).IsRequired().HasMaxLength(32);
        builder.Property(d => d.Name).IsRequired().HasMaxLength(120);
        builder.Property(d => d.Description).HasMaxLength(300);

        builder.HasIndex(d => new { d.BusinessUnitId, d.Code }).IsUnique();
        builder.HasIndex(d => new { d.BusinessUnitId, d.Name }).IsUnique();

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(d => d.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<Department>()
            .WithMany()
            .HasForeignKey(d => d.ParentDepartmentId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<EmployeeUser>()
            .WithMany()
            .HasForeignKey(d => d.ManagerUserId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}

public class EmployeeProfileConfiguration : IEntityTypeConfiguration<EmployeeProfile>
{
    public void Configure(EntityTypeBuilder<EmployeeProfile> builder)
    {
        builder.ToTable("employee_profiles", DbSchemas.Org);

        builder.HasKey(p => p.Id);

        builder.Property(p => p.EmployeeCode).IsRequired().HasMaxLength(32);
        builder.Property(p => p.DepartmentName).IsRequired().HasMaxLength(120);
        builder.Property(p => p.JobTitle).IsRequired().HasMaxLength(120);
        builder.Property(p => p.OfficeLocation).HasMaxLength(200);

        // Filtered unique index allows future non-login HR staff (UserId = NULL) while keeping 1:0..1 for active users
        builder.HasIndex(p => p.UserId)
            .IsUnique()
            .HasFilter("\"UserId\" IS NOT NULL");

        builder.HasIndex(p => p.EmployeeCode).IsUnique();
        builder.HasIndex(p => new { p.BusinessUnitId, p.DepartmentId });

        builder.HasOne<EmployeeUser>()
            .WithOne(u => u.EmployeeProfile)
            .HasForeignKey<EmployeeProfile>(p => p.UserId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(p => p.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<Department>()
            .WithMany()
            .HasForeignKey(p => p.DepartmentId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<Location>()
            .WithMany()
            .HasForeignKey(p => p.LocationId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<EmployeeProfile>()
            .WithMany()
            .HasForeignKey(p => p.ManagerProfileId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}

public class IdentityCodeSequenceConfiguration : IEntityTypeConfiguration<IdentityCodeSequence>
{
    public void Configure(EntityTypeBuilder<IdentityCodeSequence> builder)
    {
        builder.ToTable("identity_code_sequences", DbSchemas.Org);

        builder.HasKey(s => s.Id);

        builder.Property(s => s.Prefix).IsRequired().HasMaxLength(16);
        builder.HasIndex(s => s.Prefix).IsUnique();
    }
}
