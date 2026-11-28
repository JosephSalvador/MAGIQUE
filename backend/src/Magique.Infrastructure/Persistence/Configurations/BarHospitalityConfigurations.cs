using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Magique.Infrastructure.Persistence.Configurations;

public class BarStationConfiguration : IEntityTypeConfiguration<BarStation>
{
    public void Configure(EntityTypeBuilder<BarStation> builder)
    {
        builder.ToTable("bar_stations", DbSchemas.Hospitality);
        builder.HasKey(s => s.Id);
        builder.Property(s => s.Code).IsRequired().HasMaxLength(32);
        builder.Property(s => s.Name).IsRequired().HasMaxLength(160);
        builder.Property(s => s.StationType).IsRequired().HasConversion<string>().HasMaxLength(40);
        builder.Property(s => s.DefaultPaymentMode).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(s => s.OperatorOrVendorName).HasMaxLength(160);

        builder.HasIndex(s => new { s.BusinessUnitId, s.Code }).IsUnique();
        builder.HasOne<BusinessUnit>().WithMany().HasForeignKey(s => s.BusinessUnitId).OnDelete(DeleteBehavior.Restrict);
    }
}

public class VenueZoneConfiguration : IEntityTypeConfiguration<VenueZone>
{
    public void Configure(EntityTypeBuilder<VenueZone> builder)
    {
        builder.ToTable("venue_zones", DbSchemas.Hospitality);
        builder.HasKey(z => z.Id);
        builder.Property(z => z.Code).IsRequired().HasMaxLength(32);
        builder.Property(z => z.Name).IsRequired().HasMaxLength(120);
        builder.Property(z => z.PaymentMode).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(z => z.MaxTabLimitTzs).HasColumnType("numeric(18,2)");

        builder.HasIndex(z => new { z.BusinessUnitId, z.Code }).IsUnique();
        builder.HasMany(z => z.Tables).WithOne(t => t.VenueZone).HasForeignKey(t => t.VenueZoneId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class VenueTableConfiguration : IEntityTypeConfiguration<VenueTable>
{
    public void Configure(EntityTypeBuilder<VenueTable> builder)
    {
        builder.ToTable("venue_tables", DbSchemas.Hospitality);
        builder.HasKey(t => t.Id);
        builder.Property(t => t.Label).IsRequired().HasMaxLength(40);
        builder.HasIndex(t => new { t.BusinessUnitId, t.Label }).IsUnique();
    }
}

public class StationStockBalanceConfiguration : IEntityTypeConfiguration<StationStockBalance>
{
    public void Configure(EntityTypeBuilder<StationStockBalance> builder)
    {
        builder.ToTable("station_stock_balances", DbSchemas.Hospitality);
        builder.HasKey(b => b.Id);
        builder.Property(b => b.OpenFraction).HasColumnType("numeric(6,4)").HasDefaultValue(0m);

        builder.HasIndex(b => new { b.BarStationId, b.BarProductId }).IsUnique();

        builder.HasOne(b => b.BarStation)
            .WithMany()
            .HasForeignKey(b => b.BarStationId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasOne(b => b.BarProduct)
            .WithMany()
            .HasForeignKey(b => b.BarProductId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}

public class BarGrnReceiptConfiguration : IEntityTypeConfiguration<BarGrnReceipt>
{
    public void Configure(EntityTypeBuilder<BarGrnReceipt> builder)
    {
        builder.ToTable("bar_grn_receipts", DbSchemas.Hospitality);
        builder.HasKey(g => g.Id);
        builder.Property(g => g.GrnNumber).IsRequired().HasMaxLength(48);
        builder.Property(g => g.SupplierName).IsRequired().HasMaxLength(160);
        builder.Property(g => g.SupplierInvoiceRef).HasMaxLength(80);
        builder.Property(g => g.UnitCostTzs).HasColumnType("numeric(18,2)");
        builder.Property(g => g.TotalCostTzs).HasColumnType("numeric(18,2)");
        builder.Property(g => g.Status).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(g => g.SubmittedByName).HasMaxLength(160);
        builder.Property(g => g.ApprovedByName).HasMaxLength(160);
        builder.Property(g => g.Notes).HasMaxLength(500);

        builder.HasIndex(g => g.GrnNumber).IsUnique();
        builder.HasIndex(g => new { g.BusinessUnitId, g.Status, g.CreatedAt });

        builder.HasOne(g => g.BarProduct)
            .WithMany()
            .HasForeignKey(g => g.BarProductId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}

public class BarRestockTransferConfiguration : IEntityTypeConfiguration<BarRestockTransfer>
{
    public void Configure(EntityTypeBuilder<BarRestockTransfer> builder)
    {
        builder.ToTable("bar_restock_transfers", DbSchemas.Hospitality);
        builder.HasKey(r => r.Id);
        builder.Property(r => r.TransferCode).IsRequired().HasMaxLength(48);
        builder.Property(r => r.Status).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(r => r.RequestedByName).HasMaxLength(160);
        builder.Property(r => r.DispatchedByName).HasMaxLength(160);
        builder.Property(r => r.ReceivedByName).HasMaxLength(160);
        builder.Property(r => r.Notes).HasMaxLength(500);

        builder.HasIndex(r => r.TransferCode).IsUnique();
        builder.HasIndex(r => new { r.BusinessUnitId, r.Status, r.CreatedAt });

        builder.HasOne(r => r.BarStation).WithMany().HasForeignKey(r => r.BarStationId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(r => r.BarProduct).WithMany().HasForeignKey(r => r.BarProductId).OnDelete(DeleteBehavior.Restrict);
    }
}

public class BarStationTicketConfiguration : IEntityTypeConfiguration<BarStationTicket>
{
    public void Configure(EntityTypeBuilder<BarStationTicket> builder)
    {
        builder.ToTable("bar_station_tickets", DbSchemas.Hospitality);
        builder.HasKey(t => t.Id);
        builder.Property(t => t.TicketNumber).IsRequired().HasMaxLength(48);
        builder.Property(t => t.Status).IsRequired().HasConversion<string>().HasMaxLength(32);
        builder.Property(t => t.IssuedByName).HasMaxLength(160);

        builder.HasIndex(t => t.TicketNumber).IsUnique();
        builder.HasIndex(t => new { t.BarStationId, t.Status, t.CreatedAt });

        builder.HasOne(t => t.BarOrder)
            .WithMany(o => o.Tickets)
            .HasForeignKey(t => t.BarOrderId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasOne(t => t.BarStation)
            .WithMany()
            .HasForeignKey(t => t.BarStationId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}

public class BarOrderPaymentConfiguration : IEntityTypeConfiguration<BarOrderPayment>
{
    public void Configure(EntityTypeBuilder<BarOrderPayment> builder)
    {
        builder.ToTable("bar_order_payments", DbSchemas.Hospitality);
        builder.HasKey(p => p.Id);
        builder.Property(p => p.PaymentMethod).IsRequired().HasMaxLength(48);
        builder.Property(p => p.ReferenceCode).HasMaxLength(120);
        builder.Property(p => p.AmountTzs).HasColumnType("numeric(18,2)");
        builder.Property(p => p.CashierName).HasMaxLength(160);

        builder.HasIndex(p => new { p.BusinessUnitId, p.PaidAt });

        builder.HasOne(p => p.BarOrder)
            .WithMany(o => o.Payments)
            .HasForeignKey(p => p.BarOrderId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}

public class BarBreakageRecordConfiguration : IEntityTypeConfiguration<BarBreakageRecord>
{
    public void Configure(EntityTypeBuilder<BarBreakageRecord> builder)
    {
        builder.ToTable("bar_breakage_records", DbSchemas.Hospitality);
        builder.HasKey(b => b.Id);
        builder.Property(b => b.BreakageCode).IsRequired().HasMaxLength(48);
        builder.Property(b => b.CostImpactTzs).HasColumnType("numeric(18,2)");
        builder.Property(b => b.Reason).IsRequired().HasMaxLength(500);
        builder.Property(b => b.PhotoUrl).HasMaxLength(1024);
        builder.Property(b => b.Status).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(b => b.ReportedByName).HasMaxLength(160);
        builder.Property(b => b.ApprovedByName).HasMaxLength(160);

        builder.HasIndex(b => b.BreakageCode).IsUnique();
        builder.HasIndex(b => new { b.BusinessUnitId, b.Status, b.CreatedAt });

        builder.HasOne(b => b.BarStation).WithMany().HasForeignKey(b => b.BarStationId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(b => b.BarProduct).WithMany().HasForeignKey(b => b.BarProductId).OnDelete(DeleteBehavior.Restrict);
    }
}

public class BarShiftConfiguration : IEntityTypeConfiguration<BarShift>
{
    public void Configure(EntityTypeBuilder<BarShift> builder)
    {
        builder.ToTable("bar_shifts", DbSchemas.Hospitality);
        builder.HasKey(s => s.Id);
        builder.Property(s => s.ShiftCode).IsRequired().HasMaxLength(48);
        builder.Property(s => s.OutgoingUserName).HasMaxLength(160);
        builder.Property(s => s.IncomingUserName).HasMaxLength(160);
        builder.Property(s => s.Status).IsRequired().HasConversion<string>().HasMaxLength(32);
        builder.Property(s => s.TotalVarianceCostTzs).HasColumnType("numeric(18,2)");
        builder.Property(s => s.TotalVarianceRetailTzs).HasColumnType("numeric(18,2)");
        builder.Property(s => s.Notes).HasMaxLength(500);

        builder.HasIndex(s => s.ShiftCode).IsUnique();
        builder.HasIndex(s => new { s.BarStationId, s.Status, s.OpenedAt });

        builder.HasOne(s => s.BarStation).WithMany().HasForeignKey(s => s.BarStationId).OnDelete(DeleteBehavior.Restrict);
        builder.HasMany(s => s.CountLines).WithOne(l => l.BarShift).HasForeignKey(l => l.BarShiftId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class BarShiftCountLineConfiguration : IEntityTypeConfiguration<BarShiftCountLine>
{
    public void Configure(EntityTypeBuilder<BarShiftCountLine> builder)
    {
        builder.ToTable("bar_shift_count_lines", DbSchemas.Hospitality);
        builder.HasKey(l => l.Id);
        builder.Property(l => l.ProductName).IsRequired().HasMaxLength(200);
        builder.Property(l => l.ExpectedOpenFraction).HasColumnType("numeric(6,4)");
        builder.Property(l => l.CountedOpenFraction).HasColumnType("numeric(6,4)");
        builder.Property(l => l.MeasureMethod).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(l => l.VarianceUnits).HasColumnType("numeric(10,4)");
        builder.Property(l => l.VarianceCostTzs).HasColumnType("numeric(18,2)");
        builder.Property(l => l.VarianceRetailTzs).HasColumnType("numeric(18,2)");

        builder.HasOne(l => l.BarProduct).WithMany().HasForeignKey(l => l.BarProductId).OnDelete(DeleteBehavior.Restrict);
    }
}
