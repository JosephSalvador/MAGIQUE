using Magique.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace Magique.Application.Common.Interfaces;

public interface IMagiqueDbContext
{
    // Organization & HR (org)
    DbSet<BusinessUnit> BusinessUnits { get; }
    DbSet<Location> Locations { get; }
    DbSet<Department> Departments { get; }
    DbSet<EmployeeProfile> EmployeeProfiles { get; }
    DbSet<IdentityCodeSequence> IdentityCodeSequences { get; }
    DbSet<SystemSetting> SystemSettings { get; }
    DbSet<HardwareDevice> HardwareDevices { get; }

    // Identity & Access Management (iam)
    DbSet<EmployeeUser> Users { get; }
    DbSet<RoleDefinition> Roles { get; }
    DbSet<PermissionDefinition> Permissions { get; }
    DbSet<RolePermissionGrant> RolePermissions { get; }
    DbSet<UserBusinessUnitRole> UserBusinessUnitRoles { get; }
    DbSet<RefreshToken> RefreshTokens { get; }

    // Fixed Assets & Maintenance (assets)
    DbSet<AssetCategory> AssetCategories { get; }
    DbSet<AssetItem> Assets { get; }
    DbSet<AssetRequest> AssetRequests { get; }
    DbSet<AssetCheckoutLog> AssetCheckoutLogs { get; }
    DbSet<AssetMaintenanceIncident> AssetMaintenanceIncidents { get; }
    DbSet<AssetDepreciationLedger> AssetDepreciationLedgers { get; }
    DbSet<PreventiveMaintenanceSchedule> PreventiveMaintenanceSchedules { get; }

    // Finance, Clients & Vendors (finance)
    DbSet<ClientProfile> ClientProfiles { get; }
    DbSet<Vendor> Vendors { get; }
    DbSet<Invoice> Invoices { get; }
    DbSet<InvoiceLineItem> InvoiceLineItems { get; }
    DbSet<PaymentRecord> PaymentRecords { get; }
    DbSet<InvoiceSequence> InvoiceSequences { get; }
    DbSet<ChartOfAccount> ChartOfAccounts { get; }
    DbSet<FiscalPeriod> FiscalPeriods { get; }
    DbSet<TaxCode> TaxCodes { get; }
    DbSet<FinancialAccount> FinancialAccounts { get; }
    DbSet<JournalEntry> JournalEntries { get; }
    DbSet<JournalLine> JournalLines { get; }
    DbSet<FinanceRequest> FinanceRequests { get; }
    DbSet<ImprestRetirementLine> ImprestRetirementLines { get; }
    DbSet<CashTransfer> CashTransfers { get; }
    DbSet<BankReconciliation> BankReconciliations { get; }
    DbSet<BankReconciliationLine> BankReconciliationLines { get; }
    DbSet<PurchaseOrder> PurchaseOrders { get; }
    DbSet<PurchaseOrderLine> PurchaseOrderLines { get; }
    DbSet<VendorBill> VendorBills { get; }
    DbSet<VendorBillLine> VendorBillLines { get; }
    DbSet<VendorPayment> VendorPayments { get; }
    DbSet<EmployeeCompensationProfile> EmployeeCompensationProfiles { get; }
    DbSet<PayrollRun> PayrollRuns { get; }
    DbSet<PayrollPayslip> PayrollPayslips { get; }
    DbSet<Budget> Budgets { get; }
    DbSet<BudgetLine> BudgetLines { get; }

    // Hospitality, Bar POS & Stock Ledger (hospitality)
    DbSet<BarStation> BarStations { get; }
    DbSet<VenueZone> VenueZones { get; }
    DbSet<VenueTable> VenueTables { get; }
    DbSet<BarProduct> BarProducts { get; }
    DbSet<KitchenBatch> KitchenBatches { get; }
    DbSet<KitchenPortionAllocation> KitchenPortionAllocations { get; }
    DbSet<StationStockBalance> StationStockBalances { get; }
    DbSet<BarGrnReceipt> BarGrnReceipts { get; }
    DbSet<BarRestockTransfer> BarRestockTransfers { get; }
    DbSet<BarStockMovement> BarStockMovements { get; }
    DbSet<BarOrder> BarOrders { get; }
    DbSet<BarSplitBill> BarSplitBills { get; }
    DbSet<BarOrderItem> BarOrderItems { get; }
    DbSet<BarStationTicket> BarStationTickets { get; }
    DbSet<BarCashCustody> BarCashCustodies { get; }
    DbSet<BarDuty> BarDuties { get; }
    DbSet<BarCounterPolicy> BarCounterPolicies { get; }
    DbSet<BarOrderPayment> BarOrderPayments { get; }
    DbSet<BarBreakageRecord> BarBreakageRecords { get; }
    DbSet<BarShift> BarShifts { get; }
    DbSet<BarShiftCountLine> BarShiftCountLines { get; }
    DbSet<DrinkRecipe> DrinkRecipes { get; }
    DbSet<DrinkRecipeIngredient> DrinkRecipeIngredients { get; }
    DbSet<BarVenueGuestConfig> BarVenueGuestConfigs { get; }
    DbSet<BarGuestProfile> BarGuestProfiles { get; }
    DbSet<BarGuestFeedback> BarGuestFeedbacks { get; }
    DbSet<BarOfferVoucher> BarOfferVouchers { get; }
    DbSet<BarRevenueProtectionConfig> BarRevenueProtectionConfigs { get; }
    DbSet<BarRevenueInvestigation> BarRevenueInvestigations { get; }
    DbSet<BarDailyReportSignOff> BarDailyReportSignOffs { get; }
    DbSet<BarInterVenueTransfer> BarInterVenueTransfers { get; }
    DbSet<BarStockAdjustment> BarStockAdjustments { get; }
    DbSet<BarOfflineSyncRecord> BarOfflineSyncRecords { get; }
    DbSet<BarTerminalStockAllocation> BarTerminalStockAllocations { get; }
    DbSet<PosTerminal> PosTerminals { get; }

    // Security Audit & Notifications (audit)
    DbSet<SecurityAuditLog> SecurityAuditLogs { get; }
    DbSet<EntityChangeAuditLog> EntityChangeAuditLogs { get; }
    DbSet<Notification> Notifications { get; }
    DbSet<UserDeviceToken> UserDeviceTokens { get; }

    // Two-Way Synchronization (sync)
    DbSet<SyncNode> SyncNodes { get; }
    DbSet<SyncOutboxEvent> SyncOutboxEvents { get; }
    DbSet<SyncInboxEvent> SyncInboxEvents { get; }
    DbSet<SyncCheckpoint> SyncCheckpoints { get; }
    DbSet<SyncConflictRecord> SyncConflictRecords { get; }
    DbSet<SyncAttachmentTransfer> SyncAttachmentTransfers { get; }

    Task<int> SaveChangesAsync(CancellationToken cancellationToken = default);
}
