using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

// ─── ORG SCHEMA ───────────────────────────────────────────────────────────────

public class LocationConfiguration : IEntityTypeConfiguration<Location>
{
    public void Configure(EntityTypeBuilder<Location> builder)
    {
        builder.ToTable("locations", DbSchemas.Org);

        builder.HasKey(l => l.Id);
        builder.Property(l => l.Code).IsRequired().HasMaxLength(32);
        builder.Property(l => l.Name).IsRequired().HasMaxLength(160);
        builder.Property(l => l.LocationType).IsRequired().HasConversion<string>().HasMaxLength(32);
        builder.Property(l => l.Address).HasMaxLength(300);

        builder.HasIndex(l => new { l.BusinessUnitId, l.Code }).IsUnique();
        builder.HasIndex(l => new { l.BusinessUnitId, l.IsActive });

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(l => l.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}

public class SystemSettingConfiguration : IEntityTypeConfiguration<SystemSetting>
{
    public void Configure(EntityTypeBuilder<SystemSetting> builder)
    {
        builder.ToTable("system_settings", DbSchemas.Org);

        builder.HasKey(s => s.Id);
        builder.Property(s => s.Category).IsRequired().HasMaxLength(48);
        builder.Property(s => s.Key).IsRequired().HasMaxLength(120);
        builder.Property(s => s.Value).IsRequired().HasColumnType("text");
        builder.Property(s => s.DataType).IsRequired().HasMaxLength(24);

        builder.HasIndex(s => new { s.BusinessUnitId, s.Key }).IsUnique();
        builder.HasIndex(s => s.Category);

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(s => s.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<EmployeeUser>()
            .WithMany()
            .HasForeignKey(s => s.UpdatedByUserId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}

public class HardwareDeviceConfiguration : IEntityTypeConfiguration<HardwareDevice>
{
    public void Configure(EntityTypeBuilder<HardwareDevice> builder)
    {
        builder.ToTable("hardware_devices", DbSchemas.Org);

        builder.HasKey(d => d.Id);
        builder.Property(d => d.DeviceCode).IsRequired().HasMaxLength(32);
        builder.Property(d => d.Name).IsRequired().HasMaxLength(160);
        builder.Property(d => d.DeviceType).IsRequired().HasConversion<string>().HasMaxLength(32);
        builder.Property(d => d.ConnectionType).IsRequired().HasConversion<string>().HasMaxLength(32);
        builder.Property(d => d.ConnectionTarget).IsRequired().HasMaxLength(200);
        builder.Property(d => d.Protocol).IsRequired().HasConversion<string>().HasMaxLength(32);
        builder.Property(d => d.LastTestStatus).HasMaxLength(300);
        builder.Property(d => d.Notes).HasMaxLength(500);

        builder.HasIndex(d => d.DeviceCode).IsUnique();
        builder.HasIndex(d => new { d.BusinessUnitId, d.DeviceType, d.IsActive });

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(d => d.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<Location>()
            .WithMany()
            .HasForeignKey(d => d.LocationId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<EmployeeUser>()
            .WithMany()
            .HasForeignKey(d => d.CreatedByUserId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}

// ─── IAM SCHEMA (RBAC) ────────────────────────────────────────────────────────

public class RoleDefinitionConfiguration : IEntityTypeConfiguration<RoleDefinition>
{
    public void Configure(EntityTypeBuilder<RoleDefinition> builder)
    {
        builder.ToTable("roles", DbSchemas.Iam);

        builder.HasKey(r => r.Id);
        builder.Property(r => r.RoleEnum).IsRequired().HasConversion<string>().HasMaxLength(64);
        builder.Property(r => r.Code).IsRequired().HasMaxLength(64);
        builder.Property(r => r.DisplayName).IsRequired().HasMaxLength(120);
        builder.Property(r => r.Description).HasMaxLength(400);

        builder.HasIndex(r => r.RoleEnum).IsUnique();
        builder.HasIndex(r => r.Code).IsUnique();
    }
}

public class PermissionDefinitionConfiguration : IEntityTypeConfiguration<PermissionDefinition>
{
    public void Configure(EntityTypeBuilder<PermissionDefinition> builder)
    {
        builder.ToTable("permissions", DbSchemas.Iam);

        builder.HasKey(p => p.Id);
        builder.Property(p => p.Code).IsRequired().HasMaxLength(100);
        builder.Property(p => p.Module).IsRequired().HasConversion<string>().HasMaxLength(64);
        builder.Property(p => p.DisplayName).IsRequired().HasMaxLength(140);
        builder.Property(p => p.Description).HasMaxLength(400);

        builder.HasIndex(p => p.Code).IsUnique();
    }
}

public class RolePermissionGrantConfiguration : IEntityTypeConfiguration<RolePermissionGrant>
{
    public void Configure(EntityTypeBuilder<RolePermissionGrant> builder)
    {
        builder.ToTable("role_permissions", DbSchemas.Iam);

        builder.HasKey(rp => rp.Id);
        builder.HasIndex(rp => new { rp.RoleId, rp.PermissionId }).IsUnique();

        builder.HasOne<RoleDefinition>()
            .WithMany()
            .HasForeignKey(rp => rp.RoleId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasOne<PermissionDefinition>()
            .WithMany()
            .HasForeignKey(rp => rp.PermissionId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}

public class UserBusinessUnitRoleConfiguration : IEntityTypeConfiguration<UserBusinessUnitRole>
{
    public void Configure(EntityTypeBuilder<UserBusinessUnitRole> builder)
    {
        builder.ToTable("user_business_unit_roles", DbSchemas.Iam);

        builder.HasKey(ubr => ubr.Id);
        builder.Property(ubr => ubr.Role).IsRequired().HasConversion<string>().HasMaxLength(64);

        builder.HasIndex(ubr => new { ubr.UserId, ubr.BusinessUnitId, ubr.Role });
        builder.HasIndex(ubr => new { ubr.BusinessUnitId, ubr.IsActive });

        builder.HasOne<EmployeeUser>()
            .WithMany()
            .HasForeignKey(ubr => ubr.UserId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(ubr => ubr.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<Department>()
            .WithMany()
            .HasForeignKey(ubr => ubr.DepartmentId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<RoleDefinition>()
            .WithMany()
            .HasForeignKey(ubr => ubr.RoleId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}

// ─── ASSETS SCHEMA ────────────────────────────────────────────────────────────

public class AssetCategoryConfiguration : IEntityTypeConfiguration<AssetCategory>
{
    public void Configure(EntityTypeBuilder<AssetCategory> builder)
    {
        builder.ToTable("asset_categories", DbSchemas.Assets);

        builder.HasKey(c => c.Id);
        builder.Property(c => c.Code).IsRequired().HasMaxLength(32);
        builder.Property(c => c.Name).IsRequired().HasMaxLength(100);
        builder.Property(c => c.AssetClass).IsRequired().HasConversion<string>().HasMaxLength(64);
        builder.Property(c => c.DefaultDepreciationMethod).IsRequired().HasConversion<string>().HasMaxLength(64);

        builder.HasIndex(c => c.Code).IsUnique();
        builder.HasIndex(c => c.Name).IsUnique();
    }
}

public class AssetMaintenanceIncidentConfiguration : IEntityTypeConfiguration<AssetMaintenanceIncident>
{
    public void Configure(EntityTypeBuilder<AssetMaintenanceIncident> builder)
    {
        builder.ToTable("asset_maintenance_incidents", DbSchemas.Assets);

        builder.HasKey(m => m.Id);
        builder.Property(m => m.IncidentCode).IsRequired().HasMaxLength(40);
        builder.Property(m => m.Status).IsRequired().HasConversion<string>().HasMaxLength(32);
        builder.Property(m => m.DamageDescription).IsRequired().HasMaxLength(2048);
        builder.Property(m => m.DamagePhotoUrl).HasMaxLength(1024);
        builder.Property(m => m.DamagePhotoSha256).HasMaxLength(64);
        builder.Property(m => m.EstimatedRepairCostTzs).HasColumnType("numeric(15,2)");
        builder.Property(m => m.ActualRepairCostTzs).HasColumnType("numeric(15,2)");
        builder.Property(m => m.RepairInvoiceRef).HasMaxLength(128);
        builder.Property(m => m.ResolutionNotes).HasMaxLength(1024);

        builder.HasIndex(m => m.IncidentCode).IsUnique();
        builder.HasIndex(m => new { m.AssetItemId, m.Status });
        builder.HasIndex(m => new { m.BusinessUnitId, m.ReportedAt });

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(m => m.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AssetItem>()
            .WithMany()
            .HasForeignKey(m => m.AssetItemId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AssetCheckoutLog>()
            .WithMany()
            .HasForeignKey(m => m.CheckoutLogId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<Vendor>()
            .WithMany()
            .HasForeignKey(m => m.VendorId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}

// ─── FINANCE SCHEMA (VENDORS) ─────────────────────────────────────────────────

public class VendorConfiguration : IEntityTypeConfiguration<Vendor>
{
    public void Configure(EntityTypeBuilder<Vendor> builder)
    {
        builder.ToTable("vendors", DbSchemas.Finance);

        builder.HasKey(v => v.Id);
        builder.Property(v => v.VendorCode).IsRequired().HasMaxLength(32);
        builder.Property(v => v.Name).IsRequired().HasMaxLength(200);
        builder.Property(v => v.Category).IsRequired().HasConversion<string>().HasMaxLength(48);
        builder.Property(v => v.TinNumber).HasMaxLength(64);
        builder.Property(v => v.VrnNumber).HasMaxLength(64);
        builder.Property(v => v.ContactPerson).HasMaxLength(160);
        builder.Property(v => v.Email).HasMaxLength(200);
        builder.Property(v => v.Phone).HasMaxLength(64);
        builder.Property(v => v.Address).HasMaxLength(300);

        builder.HasIndex(v => v.VendorCode).IsUnique();
        builder.HasIndex(v => new { v.Category, v.IsActive });

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(v => v.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}

// ─── HOSPITALITY SCHEMA (STOCK LEDGER & POS ORDERS) ───────────────────────────

public class BarStockMovementConfiguration : IEntityTypeConfiguration<BarStockMovement>
{
    public void Configure(EntityTypeBuilder<BarStockMovement> builder)
    {
        builder.ToTable("bar_stock_movements", DbSchemas.Hospitality);

        builder.HasKey(m => m.Id);
        builder.Property(m => m.MovementType).IsRequired().HasConversion<string>().HasMaxLength(48);
        builder.Property(m => m.UnitCostTzs).HasColumnType("numeric(18,2)");
        builder.Property(m => m.ReferenceCode).HasMaxLength(80);
        builder.Property(m => m.Notes).HasMaxLength(500);

        builder.HasIndex(m => new { m.BarProductId, m.CreatedAt });
        builder.HasIndex(m => new { m.BusinessUnitId, m.MovementType, m.CreatedAt });

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(m => m.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<BarProduct>()
            .WithMany()
            .HasForeignKey(m => m.BarProductId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<Location>()
            .WithMany()
            .HasForeignKey(m => m.LocationId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}

public class BarOrderConfiguration : IEntityTypeConfiguration<BarOrder>
{
    public void Configure(EntityTypeBuilder<BarOrder> builder)
    {
        builder.ToTable("bar_orders", DbSchemas.Hospitality);

        builder.HasKey(o => o.Id);
        builder.Property(o => o.ReceiptNumber).ValueGeneratedOnAdd();
        builder.Property(o => o.OrderNumber).IsRequired().HasMaxLength(64);
        builder.Property(o => o.TableOrTabLabel).HasMaxLength(80);
        builder.Property(o => o.AppliedVoucherCode).HasMaxLength(40);
        builder.Property(o => o.WaiterName).HasMaxLength(160);
        builder.Property(o => o.PaymentMode).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(o => o.PaymentStatus).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(o => o.PaymentMethod).IsRequired().HasMaxLength(64);
        builder.Property(o => o.Status).IsRequired().HasConversion<string>().HasMaxLength(32);
        builder.Property(o => o.TotalAmountTzs).IsConcurrencyToken().HasColumnType("numeric(18,2)");
        builder.Property(o => o.CashInTransitTzs).IsConcurrencyToken().HasPrecision(18, 2);
        builder.Property(o => o.PaidAmountTzs).IsConcurrencyToken().HasColumnType("numeric(18,2)").HasDefaultValue(0m);
        builder.Property(o => o.DiscountTzs).IsConcurrencyToken().HasColumnType("numeric(18,2)").HasDefaultValue(0m);
        builder.Property(o => o.VoidReason).HasMaxLength(300);

        builder.HasIndex(o => o.OrderNumber).IsUnique();
        builder.HasIndex(o => new { o.BusinessUnitId, o.CreatedAt });

        builder.HasOne<BusinessUnit>()
            .WithMany()
            .HasForeignKey(o => o.BusinessUnitId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<Location>()
            .WithMany()
            .HasForeignKey(o => o.LocationId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<Invoice>()
            .WithMany()
            .HasForeignKey(o => o.InvoiceId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasMany(o => o.Items)
            .WithOne(i => i.BarOrder)
            .HasForeignKey(i => i.BarOrderId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}

public class BarOrderItemConfiguration : IEntityTypeConfiguration<BarOrderItem>
{
    public void Configure(EntityTypeBuilder<BarOrderItem> builder)
    {
        builder.ToTable("bar_order_items", DbSchemas.Hospitality);

        builder.HasKey(i => i.Id);
        builder.Property(i => i.ItemName).IsRequired().HasMaxLength(200);
        builder.Property(i => i.SaleMode).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(i => i.UnitPriceTzs).HasColumnType("numeric(18,2)");
        builder.Property(i => i.LineTotalTzs).HasColumnType("numeric(18,2)");
        builder.Property(i => i.VoidReason).HasMaxLength(300);

        builder.HasOne<DrinkRecipe>()
            .WithMany()
            .HasForeignKey(i => i.DrinkRecipeId)
            .OnDelete(DeleteBehavior.SetNull);

        builder.HasOne<BarProduct>()
            .WithMany()
            .HasForeignKey(i => i.BarProductId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}
