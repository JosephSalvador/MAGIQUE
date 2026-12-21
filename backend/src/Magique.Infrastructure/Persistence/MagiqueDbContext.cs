using Magique.Application.Common.Interfaces;
using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace Magique.Infrastructure.Persistence;

public class MagiqueDbContext : DbContext, IMagiqueDbContext
{
    public MagiqueDbContext(DbContextOptions<MagiqueDbContext> options) : base(options)
    {
    }

    // Organization & HR (org)
    public DbSet<BusinessUnit> BusinessUnits => Set<BusinessUnit>();
    public DbSet<Location> Locations => Set<Location>();
    public DbSet<Department> Departments => Set<Department>();
    public DbSet<EmployeeProfile> EmployeeProfiles => Set<EmployeeProfile>();
    public DbSet<IdentityCodeSequence> IdentityCodeSequences => Set<IdentityCodeSequence>();
    public DbSet<SystemSetting> SystemSettings => Set<SystemSetting>();
    public DbSet<BarTerminalStockAllocation> BarTerminalStockAllocations => Set<BarTerminalStockAllocation>();
    public DbSet<HardwareDevice> HardwareDevices => Set<HardwareDevice>();

    // Identity & Access Management (iam)
    public DbSet<EmployeeUser> Users => Set<EmployeeUser>();
    public DbSet<RoleDefinition> Roles => Set<RoleDefinition>();
    public DbSet<PermissionDefinition> Permissions => Set<PermissionDefinition>();
    public DbSet<RolePermissionGrant> RolePermissions => Set<RolePermissionGrant>();
    public DbSet<UserBusinessUnitRole> UserBusinessUnitRoles => Set<UserBusinessUnitRole>();
    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();

    // Fixed Assets & Maintenance (assets)
    public DbSet<AssetCategory> AssetCategories => Set<AssetCategory>();
    public DbSet<AssetItem> Assets => Set<AssetItem>();
    public DbSet<AssetRequest> AssetRequests => Set<AssetRequest>();
    public DbSet<AssetCheckoutLog> AssetCheckoutLogs => Set<AssetCheckoutLog>();
    public DbSet<AssetMaintenanceIncident> AssetMaintenanceIncidents => Set<AssetMaintenanceIncident>();
    public DbSet<AssetDepreciationLedger> AssetDepreciationLedgers => Set<AssetDepreciationLedger>();
    public DbSet<PreventiveMaintenanceSchedule> PreventiveMaintenanceSchedules => Set<PreventiveMaintenanceSchedule>();

    // Finance, Clients & Vendors (finance)
    public DbSet<ClientProfile> ClientProfiles => Set<ClientProfile>();
    public DbSet<Vendor> Vendors => Set<Vendor>();
    public DbSet<Invoice> Invoices => Set<Invoice>();
    public DbSet<InvoiceLineItem> InvoiceLineItems => Set<InvoiceLineItem>();
    public DbSet<PaymentRecord> PaymentRecords => Set<PaymentRecord>();
    public DbSet<InvoiceSequence> InvoiceSequences => Set<InvoiceSequence>();
    public DbSet<ChartOfAccount> ChartOfAccounts => Set<ChartOfAccount>();
    public DbSet<FiscalPeriod> FiscalPeriods => Set<FiscalPeriod>();
    public DbSet<TaxCode> TaxCodes => Set<TaxCode>();
    public DbSet<FinancialAccount> FinancialAccounts => Set<FinancialAccount>();
    public DbSet<JournalEntry> JournalEntries => Set<JournalEntry>();
    public DbSet<JournalLine> JournalLines => Set<JournalLine>();
    public DbSet<FinanceRequest> FinanceRequests => Set<FinanceRequest>();
    public DbSet<ImprestRetirementLine> ImprestRetirementLines => Set<ImprestRetirementLine>();
    public DbSet<CashTransfer> CashTransfers => Set<CashTransfer>();
    public DbSet<BankReconciliation> BankReconciliations => Set<BankReconciliation>();
    public DbSet<BankReconciliationLine> BankReconciliationLines => Set<BankReconciliationLine>();
    public DbSet<PurchaseOrder> PurchaseOrders => Set<PurchaseOrder>();
    public DbSet<PurchaseOrderLine> PurchaseOrderLines => Set<PurchaseOrderLine>();
    public DbSet<VendorBill> VendorBills => Set<VendorBill>();
    public DbSet<VendorBillLine> VendorBillLines => Set<VendorBillLine>();
    public DbSet<VendorPayment> VendorPayments => Set<VendorPayment>();
    public DbSet<EmployeeCompensationProfile> EmployeeCompensationProfiles => Set<EmployeeCompensationProfile>();
    public DbSet<PayrollRun> PayrollRuns => Set<PayrollRun>();
    public DbSet<PayrollPayslip> PayrollPayslips => Set<PayrollPayslip>();
    public DbSet<Budget> Budgets => Set<Budget>();
    public DbSet<BudgetLine> BudgetLines => Set<BudgetLine>();

    // Hospitality, Bar POS & Stock Ledger (hospitality)
    public DbSet<BarStation> BarStations => Set<BarStation>();
    public DbSet<VenueZone> VenueZones => Set<VenueZone>();
    public DbSet<VenueTable> VenueTables => Set<VenueTable>();
    public DbSet<BarProduct> BarProducts => Set<BarProduct>();
    public DbSet<BarSplitBill> BarSplitBills => Set<BarSplitBill>();
    public DbSet<KitchenBatch> KitchenBatches => Set<KitchenBatch>();
    public DbSet<KitchenPortionAllocation> KitchenPortionAllocations => Set<KitchenPortionAllocation>();
    public DbSet<StationStockBalance> StationStockBalances => Set<StationStockBalance>();
    public DbSet<BarGrnReceipt> BarGrnReceipts => Set<BarGrnReceipt>();
    public DbSet<BarRestockTransfer> BarRestockTransfers => Set<BarRestockTransfer>();
    public DbSet<BarStockMovement> BarStockMovements => Set<BarStockMovement>();
    public DbSet<BarOrder> BarOrders => Set<BarOrder>();
    public DbSet<BarOrderItem> BarOrderItems => Set<BarOrderItem>();
    public DbSet<BarStationTicket> BarStationTickets => Set<BarStationTicket>();
    public DbSet<BarCashCustody> BarCashCustodies => Set<BarCashCustody>();
    public DbSet<BarDuty> BarDuties => Set<BarDuty>();
    public DbSet<BarCounterPolicy> BarCounterPolicies => Set<BarCounterPolicy>();
    public DbSet<BarOrderPayment> BarOrderPayments => Set<BarOrderPayment>();
    public DbSet<BarBreakageRecord> BarBreakageRecords => Set<BarBreakageRecord>();
    public DbSet<BarShift> BarShifts => Set<BarShift>();
    public DbSet<BarShiftCountLine> BarShiftCountLines => Set<BarShiftCountLine>();
    public DbSet<DrinkRecipe> DrinkRecipes => Set<DrinkRecipe>();
    public DbSet<DrinkRecipeIngredient> DrinkRecipeIngredients => Set<DrinkRecipeIngredient>();
    public DbSet<BarVenueGuestConfig> BarVenueGuestConfigs => Set<BarVenueGuestConfig>();
    public DbSet<BarGuestProfile> BarGuestProfiles => Set<BarGuestProfile>();
    public DbSet<BarGuestFeedback> BarGuestFeedbacks => Set<BarGuestFeedback>();
    public DbSet<BarOfferVoucher> BarOfferVouchers => Set<BarOfferVoucher>();
    public DbSet<BarRevenueProtectionConfig> BarRevenueProtectionConfigs => Set<BarRevenueProtectionConfig>();
    public DbSet<BarRevenueInvestigation> BarRevenueInvestigations => Set<BarRevenueInvestigation>();
    public DbSet<BarDailyReportSignOff> BarDailyReportSignOffs => Set<BarDailyReportSignOff>();
    public DbSet<BarInterVenueTransfer> BarInterVenueTransfers => Set<BarInterVenueTransfer>();
    public DbSet<BarStockAdjustment> BarStockAdjustments => Set<BarStockAdjustment>();
    public DbSet<BarOfflineSyncRecord> BarOfflineSyncRecords => Set<BarOfflineSyncRecord>();
    public DbSet<PosTerminal> PosTerminals => Set<PosTerminal>();

    // Security Audit & Notifications (audit)
    public DbSet<SecurityAuditLog> SecurityAuditLogs => Set<SecurityAuditLog>();
    public DbSet<EntityChangeAuditLog> EntityChangeAuditLogs => Set<EntityChangeAuditLog>();
    public DbSet<Notification> Notifications => Set<Notification>();
    public DbSet<UserDeviceToken> UserDeviceTokens => Set<UserDeviceToken>();

    // Two-Way Synchronization (sync)
    public DbSet<SyncNode> SyncNodes => Set<SyncNode>();
    public DbSet<SyncOutboxEvent> SyncOutboxEvents => Set<SyncOutboxEvent>();
    public DbSet<SyncInboxEvent> SyncInboxEvents => Set<SyncInboxEvent>();
    public DbSet<SyncCheckpoint> SyncCheckpoints => Set<SyncCheckpoint>();
    public DbSet<SyncConflictRecord> SyncConflictRecords => Set<SyncConflictRecord>();
    public DbSet<SyncAttachmentTransfer> SyncAttachmentTransfers => Set<SyncAttachmentTransfer>();

    public override async Task<int> SaveChangesAsync(CancellationToken cancellationToken = default)
    {
        foreach (var entry in ChangeTracker.Entries<StationStockBalance>().Where(e => e.State is EntityState.Added or EntityState.Modified))
            if (entry.Entity.ReservedUnits < 0)
                throw new InvalidOperationException("Reserved stock cannot be negative.");
        foreach (var entry in ChangeTracker.Entries<KitchenBatch>().Where(e => e.State is EntityState.Added or EntityState.Modified))
            if (entry.Entity.ReservedPortions < 0)
                throw new InvalidOperationException("Reserved portions cannot be negative.");
        foreach (var entry in ChangeTracker.Entries<BarTerminalStockAllocation>().Where(e => e.State is EntityState.Added or EntityState.Modified))
            if (entry.Entity.RemainingUnits < 0) throw new InvalidOperationException("POS allocation cannot be negative.");
        foreach (var entry in ChangeTracker.Entries<BarProduct>().Where(e => e.State == EntityState.Modified))
        {
            var reducesLegacyStock = entry.Entity.FrontBarUnits < entry.OriginalValues.GetValue<int>(nameof(BarProduct.FrontBarUnits)) ||
                entry.Entity.FrontBarOpenMl < entry.OriginalValues.GetValue<int>(nameof(BarProduct.FrontBarOpenMl));
            var updatesStation = ChangeTracker.Entries<StationStockBalance>().Any(b => b.Entity.BarProductId == entry.Entity.Id &&
                b.State is EntityState.Modified or EntityState.Added);
            if (reducesLegacyStock && !updatesStation && await StationStockBalances.AnyAsync(b => b.BarProductId == entry.Entity.Id && b.ReservedUnits > 0, cancellationToken))
                throw new InvalidOperationException("Use station stock accounting for products allocated to offline terminals.");
        }
        var ids = ChangeTracker.Entries().Where(e => e.State is EntityState.Added or EntityState.Modified or EntityState.Deleted)
            .Where(e => e.Entity is not EmployeeUser && !e.Metadata.ClrType.Name.Contains("Audit"))
            .SelectMany(e => e.Properties.Where(p => p.Metadata.Name.EndsWith("BusinessUnitId") || p.Metadata.Name.EndsWith("VenueId")))
            .Select(p => p.CurrentValue).OfType<Guid>().Distinct().ToList();
        if (ids.Count > 0 && await BusinessUnits.AnyAsync(b => ids.Contains(b.Id) && (!b.IsActive || b.IsDeleted), cancellationToken))
            throw new InvalidOperationException("Kampuni imefungwa. Company locked or archived.");
        return await base.SaveChangesAsync(cancellationToken);
    }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(MagiqueDbContext).Assembly);
        modelBuilder.Entity<BarTerminalStockAllocation>(b =>
        {
            b.ToTable("bar_terminal_stock_allocations", DbSchemas.Hospitality);
            b.HasKey(x => x.Id);
            b.Property(x => x.DeviceId).HasMaxLength(80);
            b.Property(x => x.RemainingUnits).HasPrecision(18, 4).IsConcurrencyToken();
            b.HasIndex(x => new { x.BusinessUnitId, x.DeviceId });
            b.HasOne<StationStockBalance>().WithMany().HasForeignKey(x => x.StationStockBalanceId).OnDelete(DeleteBehavior.Restrict);
            b.HasOne<KitchenBatch>().WithMany().HasForeignKey(x => x.KitchenBatchId).OnDelete(DeleteBehavior.Restrict);
        });
        modelBuilder.Entity<StationStockBalance>().Property(x => x.SealedUnits).IsConcurrencyToken();
        modelBuilder.Entity<StationStockBalance>().Property(x => x.OpenFraction).IsConcurrencyToken();
        modelBuilder.Entity<StationStockBalance>().Property(x => x.ReservedUnits).HasPrecision(18, 4).IsConcurrencyToken();
        modelBuilder.Entity<KitchenBatch>().Property(x => x.ReservedPortions).IsConcurrencyToken();
        modelBuilder.Entity<BarSplitBill>(b =>
        {
            b.ToTable("bar_split_bills", DbSchemas.Hospitality);
            b.HasKey(x => x.Id);
            b.Property(x => x.Label).HasMaxLength(80);
            b.Property(x => x.AmountTzs).HasPrecision(18, 2);
            b.Property(x => x.Paid).IsConcurrencyToken();
            b.HasIndex(x => x.BarOrderId);
            b.HasOne<BarOrder>().WithMany().HasForeignKey(x => x.BarOrderId).OnDelete(DeleteBehavior.Restrict);
        });
        modelBuilder.Entity<KitchenBatch>(b =>
        {
            b.ToTable("kitchen_batches", DbSchemas.Hospitality);
            b.HasKey(x => x.Id);
            b.Property(x => x.InputQuantity).HasPrecision(18, 4);
            b.Property(x => x.InputUnit).HasMaxLength(32);
            b.Property(x => x.RemainingPortions).IsConcurrencyToken();
            b.HasIndex(x => new { x.BusinessUnitId, x.BarProductId, x.CreatedAt });
        });
        modelBuilder.Entity<KitchenPortionAllocation>(b =>
        {
            b.ToTable("kitchen_portion_allocations", DbSchemas.Hospitality);
            b.HasKey(x => x.Id);
            b.HasIndex(x => x.OrderItemId);
            b.HasOne<KitchenBatch>().WithMany().HasForeignKey(x => x.KitchenBatchId).OnDelete(DeleteBehavior.Restrict);
        });

        // PostgreSQL native optimistic concurrency (xmin system column) on high-contention tables
        if (Database.IsNpgsql())
        {
            modelBuilder.Entity<AssetItem>().Property<uint>("xmin").IsRowVersion();
            modelBuilder.Entity<BarProduct>().Property<uint>("xmin").IsRowVersion();
            modelBuilder.Entity<StationStockBalance>().Property<uint>("xmin").IsRowVersion();
            modelBuilder.Entity<Invoice>().Property<uint>("xmin").IsRowVersion();
            modelBuilder.Entity<IdentityCodeSequence>().Property<uint>("xmin").IsRowVersion();
            modelBuilder.Entity<FinancialAccount>().Property<uint>("xmin").IsRowVersion();
            modelBuilder.Entity<FinanceRequest>().Property<uint>("xmin").IsRowVersion();
            modelBuilder.Entity<BarOrder>().Property<uint>("xmin").IsRowVersion();
            modelBuilder.Entity<BarCashCustody>().Property<uint>("xmin").IsRowVersion();
        }
    }
}
