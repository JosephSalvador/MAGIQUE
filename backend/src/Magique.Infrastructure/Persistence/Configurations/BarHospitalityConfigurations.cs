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
        builder.Property(z => z.ZoneMode).IsRequired().HasConversion<string>().HasMaxLength(24);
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
        builder.Property(t => t.FloorStatus).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(t => t.QrToken).IsRequired().HasMaxLength(32);
        builder.HasIndex(t => new { t.BusinessUnitId, t.Label }).IsUnique();
        builder.HasIndex(t => t.QrToken).IsUnique();
    }
}

public class StationStockBalanceConfiguration : IEntityTypeConfiguration<StationStockBalance>
{
    public void Configure(EntityTypeBuilder<StationStockBalance> builder)
    {
        builder.ToTable("station_stock_balances", DbSchemas.Hospitality);
        builder.HasKey(b => b.Id);
        builder.Property(b => b.SealedUnits).IsConcurrencyToken();
        builder.Property(b => b.OpenFraction).IsConcurrencyToken().HasColumnType("numeric(6,4)").HasDefaultValue(0m);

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
        builder.Property(g => g.Status).IsConcurrencyToken().IsRequired().HasConversion<string>().HasMaxLength(24);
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
        builder.Property(r => r.Status).IsConcurrencyToken().IsRequired().HasConversion<string>().HasMaxLength(24);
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
        builder.Property(t => t.RequiredPaymentTzs).HasPrecision(18, 2);
        builder.HasKey(t => t.Id);
        builder.Property(t => t.TicketNumber).IsRequired().HasMaxLength(48);
        builder.Property(t => t.Status).IsConcurrencyToken().IsRequired().HasConversion<string>().HasMaxLength(32);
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
        builder.Property(b => b.Status).IsConcurrencyToken().IsRequired().HasConversion<string>().HasMaxLength(24);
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
        builder.Property(s => s.Status).IsConcurrencyToken().IsRequired().HasConversion<string>().HasMaxLength(32);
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

public class BarVenueGuestConfigConfiguration : IEntityTypeConfiguration<BarVenueGuestConfig>
{
    public void Configure(EntityTypeBuilder<BarVenueGuestConfig> builder)
    {
        builder.ToTable("bar_venue_guest_configs", DbSchemas.Hospitality);
        builder.HasKey(c => c.Id);
        builder.Property(c => c.VenueDisplayName).IsRequired().HasMaxLength(160);
        builder.Property(c => c.VenueQrToken).IsRequired().HasMaxLength(32);
        builder.Property(c => c.WifiSsid).HasMaxLength(100);
        builder.Property(c => c.WifiPassword).HasMaxLength(100);
        builder.Property(c => c.LipaNambaCode).HasMaxLength(40);
        builder.Property(c => c.LipaNambaName).HasMaxLength(120);
        builder.Property(c => c.GoogleReviewUrl).HasMaxLength(500);
        builder.Property(c => c.LoyaltyRewardTitle).IsRequired().HasMaxLength(160);

        builder.HasIndex(c => c.BusinessUnitId).IsUnique();
        builder.HasIndex(c => c.VenueQrToken).IsUnique();
    }
}

public class BarGuestProfileConfiguration : IEntityTypeConfiguration<BarGuestProfile>
{
    public void Configure(EntityTypeBuilder<BarGuestProfile> builder)
    {
        builder.ToTable("bar_guest_profiles", DbSchemas.Hospitality);
        builder.HasKey(g => g.Id);
        builder.Property(g => g.FullName).IsRequired().HasMaxLength(160);
        builder.Property(g => g.PhoneNumber).IsRequired().HasMaxLength(40);
        builder.Property(g => g.Email).HasMaxLength(160);
        builder.Property(g => g.FavoriteCategory).HasMaxLength(80);
        builder.Property(g => g.TotalSpentTzs).HasColumnType("numeric(18,2)").HasDefaultValue(0m);
        builder.Property(g => g.Notes).HasMaxLength(400);

        builder.HasIndex(g => new { g.BusinessUnitId, g.PhoneNumber }).IsUnique();
        builder.HasIndex(g => new { g.BusinessUnitId, g.BirthdayMonth, g.BirthdayDay });
    }
}

public class BarGuestFeedbackConfiguration : IEntityTypeConfiguration<BarGuestFeedback>
{
    public void Configure(EntityTypeBuilder<BarGuestFeedback> builder)
    {
        builder.ToTable("bar_guest_feedback", DbSchemas.Hospitality);
        builder.HasKey(f => f.Id);
        builder.Property(f => f.TableLabel).HasMaxLength(60);
        builder.Property(f => f.OrderNumber).HasMaxLength(64);
        builder.Property(f => f.Comment).HasMaxLength(600);
        builder.HasIndex(f => new { f.BusinessUnitId, f.CreatedAt });
    }
}

public class BarOfferVoucherConfiguration : IEntityTypeConfiguration<BarOfferVoucher>
{
    public void Configure(EntityTypeBuilder<BarOfferVoucher> builder)
    {
        builder.ToTable("bar_offer_vouchers", DbSchemas.Hospitality);
        builder.HasKey(v => v.Id);
        builder.Property(v => v.VoucherCode).IsRequired().HasMaxLength(40);
        builder.Property(v => v.Title).IsRequired().HasMaxLength(160);
        builder.Property(v => v.DiscountType).IsRequired().HasConversion<string>().HasMaxLength(24);
        builder.Property(v => v.DiscountValue).HasColumnType("numeric(18,2)");

        builder.HasIndex(v => new { v.BusinessUnitId, v.VoucherCode }).IsUnique();
        builder.HasOne(v => v.BarGuestProfile)
            .WithMany()
            .HasForeignKey(v => v.BarGuestProfileId)
            .OnDelete(DeleteBehavior.SetNull);
    }
}

public class BarControlConfiguration : IEntityTypeConfiguration<BarCashCustody>,
    IEntityTypeConfiguration<BarDuty>, IEntityTypeConfiguration<BarCounterPolicy>,
    IEntityTypeConfiguration<BarRevenueProtectionConfig>, IEntityTypeConfiguration<BarRevenueInvestigation>,
    IEntityTypeConfiguration<BarDailyReportSignOff>, IEntityTypeConfiguration<BarInterVenueTransfer>,
    IEntityTypeConfiguration<BarStockAdjustment>, IEntityTypeConfiguration<BarOfflineSyncRecord>
{
    public void Configure(EntityTypeBuilder<BarCashCustody> b)
    {
        b.ToTable("bar_cash_custody", DbSchemas.Hospitality);
        b.HasOne<BarOrder>().WithMany().HasForeignKey(x => x.OrderId).OnDelete(DeleteBehavior.Restrict);
        b.HasIndex(x => new { x.BusinessUnitId, x.CollectorId, x.ReceivedAt });
        b.HasIndex(x => x.BatchId);
        b.HasIndex(x => x.ClientRequestId).IsUnique().HasFilter("\"ClientRequestId\" IS NOT NULL");
        b.Property(x => x.BatchId).IsConcurrencyToken();
        b.Property(x => x.ReceivedAt).IsConcurrencyToken();
        b.Property(x => x.Status).IsRequired().HasConversion<string>().HasMaxLength(32);
        b.Property(x => x.PaymentMethod).IsRequired().HasMaxLength(48);
        b.Property(x => x.ReferenceCode).HasMaxLength(120);
        b.Property(x => x.ReversalReason).HasMaxLength(500);
        b.Property(x => x.ClientRequestId).HasMaxLength(120);
        b.Property(x => x.Amount).HasPrecision(18, 2);
        b.Property(x => x.Received).HasPrecision(18, 2);
        b.Property(x => x.DiscrepancyAmount).HasPrecision(18, 2);
    }

    public void Configure(EntityTypeBuilder<BarDuty> b)
    {
        b.ToTable("bar_duties", DbSchemas.Hospitality);
        b.HasIndex(x => new { x.EmployeeId, x.StationId, x.UntilUtc });
        b.HasIndex(x => new { x.BusinessUnitId, x.IsEmergency, x.FromUtc });
        b.Property(x => x.ShiftType).IsRequired().HasConversion<string>().HasMaxLength(32);
        b.Property(x => x.AssignedRole).HasConversion<string>().HasMaxLength(48);
        b.Property(x => x.ExtensionReason).HasMaxLength(500);
        b.Property(x => x.AcceptedAt).IsConcurrencyToken();
    }

    public void Configure(EntityTypeBuilder<BarCounterPolicy> b)
    {
        b.ToTable("bar_counter_policies", DbSchemas.Hospitality);
        b.HasIndex(x => new { x.StationId, x.FromUtc });
        b.HasIndex(x => new { x.BusinessUnitId, x.Scope, x.FromUtc });
        b.Property(x => x.Scope).IsRequired().HasConversion<string>().HasMaxLength(32);
        b.Property(x => x.Preset).HasMaxLength(40);
        b.Property(x => x.DepositMinPercent).HasPrecision(5, 2);
    }

    public void Configure(EntityTypeBuilder<BarRevenueProtectionConfig> b)
    {
        b.ToTable("bar_revenue_protection_configs", DbSchemas.Hospitality);
        b.HasKey(x => x.Id);
        b.HasIndex(x => x.BusinessUnitId).IsUnique();
        b.Property(x => x.MaxCashHoldTzs).HasPrecision(18, 2);
    }

    public void Configure(EntityTypeBuilder<BarRevenueInvestigation> b)
    {
        b.ToTable("bar_revenue_investigations", DbSchemas.Hospitality);
        b.HasKey(x => x.Id);
        b.Property(x => x.CaseCode).IsRequired().HasMaxLength(48);
        b.Property(x => x.RuleCode).IsRequired().HasMaxLength(64);
        b.Property(x => x.Severity).IsRequired().HasConversion<string>().HasMaxLength(24);
        b.Property(x => x.Status).IsRequired().HasConversion<string>().HasMaxLength(24);
        b.Property(x => x.Title).IsRequired().HasMaxLength(200);
        b.Property(x => x.Description).IsRequired().HasMaxLength(1000);
        b.Property(x => x.AmountImpactTzs).HasPrecision(18, 2);
        b.Property(x => x.SubjectUserName).HasMaxLength(160);
        b.Property(x => x.RelatedEntityType).HasMaxLength(64);
        b.Property(x => x.ResolutionNotes).HasMaxLength(1000);
        b.HasIndex(x => x.CaseCode).IsUnique();
        b.HasIndex(x => new { x.BusinessUnitId, x.Status, x.CreatedAtUtc });
    }

    public void Configure(EntityTypeBuilder<BarDailyReportSignOff> b)
    {
        b.ToTable("bar_daily_report_signoffs", DbSchemas.Hospitality);
        b.HasKey(x => x.Id);
        b.Property(x => x.SignedByName).IsRequired().HasMaxLength(160);
        b.Property(x => x.TotalSalesTzs).HasPrecision(18, 2);
        b.Property(x => x.CashConfirmedTzs).HasPrecision(18, 2);
        b.Property(x => x.MobileConfirmedTzs).HasPrecision(18, 2);
        b.Property(x => x.CashWithStaffTzs).HasPrecision(18, 2);
        b.Property(x => x.OutstandingBillsTzs).HasPrecision(18, 2);
        b.Property(x => x.StockShortageCostTzs).HasPrecision(18, 2);
        b.Property(x => x.CashDiscrepancyTzs).HasPrecision(18, 2);
        b.Property(x => x.Notes).HasMaxLength(1000);
        b.HasIndex(x => new { x.BusinessUnitId, x.ReportDateUtc }).IsUnique();
    }

    public void Configure(EntityTypeBuilder<BarInterVenueTransfer> b)
    {
        b.ToTable("bar_inter_venue_transfers", DbSchemas.Hospitality);
        b.HasKey(x => x.Id);
        b.Property(x => x.TransferCode).IsRequired().HasMaxLength(48);
        b.Property(x => x.ProductCode).IsRequired().HasMaxLength(64);
        b.Property(x => x.ProductName).IsRequired().HasMaxLength(200);
        b.Property(x => x.Status).IsConcurrencyToken().IsRequired().HasConversion<string>().HasMaxLength(24);
        b.Property(x => x.RequestedByName).HasMaxLength(160);
        b.Property(x => x.DispatchedByName).HasMaxLength(160);
        b.Property(x => x.ReceivedByName).HasMaxLength(160);
        b.Property(x => x.Notes).HasMaxLength(500);
        b.HasIndex(x => x.TransferCode).IsUnique();
        b.HasIndex(x => new { x.FromBusinessUnitId, x.ToBusinessUnitId, x.Status });
    }

    public void Configure(EntityTypeBuilder<BarStockAdjustment> b)
    {
        b.ToTable("bar_stock_adjustments", DbSchemas.Hospitality);
        b.HasKey(x => x.Id);
        b.Property(x => x.AdjustmentCode).IsRequired().HasMaxLength(48);
        b.Property(x => x.CostImpactTzs).HasPrecision(18, 2);
        b.Property(x => x.Reason).IsRequired().HasMaxLength(500);
        b.Property(x => x.ApprovedByName).IsRequired().HasMaxLength(160);
        b.HasIndex(x => x.AdjustmentCode).IsUnique();
        b.HasIndex(x => new { x.BusinessUnitId, x.CreatedAtUtc });
    }

    public void Configure(EntityTypeBuilder<BarOfflineSyncRecord> b)
    {
        b.ToTable("bar_offline_sync_records", DbSchemas.Hospitality);
        b.HasKey(x => x.Id);
        b.Property(x => x.DeviceId).IsRequired().HasMaxLength(120);
        b.Property(x => x.ClientTransactionId).IsRequired().HasMaxLength(120);
        b.Property(x => x.OperationType).IsRequired().HasMaxLength(64);
        b.Property(x => x.Status).IsRequired().HasMaxLength(32);
        b.Property(x => x.ErrorMessage).HasMaxLength(500);
        b.HasIndex(x => x.ClientTransactionId).IsUnique();
        b.HasIndex(x => new { x.BusinessUnitId, x.ProcessedAtUtc });
    }
}
