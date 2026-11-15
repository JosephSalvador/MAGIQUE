using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class EmployeeUserConfiguration : IEntityTypeConfiguration<EmployeeUser>
{
    public void Configure(EntityTypeBuilder<EmployeeUser> builder)
    {
        builder.ToTable("employee_users");

        builder.HasKey(u => u.Id);

        builder.Property(u => u.EmployeeCode)
            .IsRequired()
            .HasMaxLength(32);

        builder.HasIndex(u => u.EmployeeCode)
            .IsUnique();

        builder.Property(u => u.Email)
            .IsRequired()
            .HasMaxLength(256);

        builder.HasIndex(u => u.Email)
            .IsUnique();

        builder.Property(u => u.FullName)
            .IsRequired()
            .HasMaxLength(128);

        builder.Property(u => u.Initials)
            .IsRequired()
            .HasMaxLength(8);

        builder.Property(u => u.PhoneNumber)
            .HasMaxLength(32);

        builder.Property(u => u.Department)
            .IsRequired()
            .HasMaxLength(64);

        builder.Property(u => u.Role)
            .IsRequired()
            .HasConversion<string>();

        builder.Property(u => u.AccountStatus)
            .IsRequired()
            .HasConversion<string>();

        builder.Property(u => u.Scope)
            .IsRequired()
            .HasConversion<string>();

        builder.Property(u => u.BusinessUnitName)
            .HasMaxLength(128);

        builder.Property(u => u.OfficeLocation)
            .HasMaxLength(128);

        builder.Property(u => u.PasswordHash)
            .HasMaxLength(256);

        builder.Property(u => u.PasswordSalt)
            .HasMaxLength(128);

        builder.Property(u => u.PinHash)
            .HasMaxLength(256);

        builder.Property(u => u.PinSalt)
            .HasMaxLength(128);

        builder.Property(u => u.RejectionReason)
            .HasMaxLength(512);
    }
}
