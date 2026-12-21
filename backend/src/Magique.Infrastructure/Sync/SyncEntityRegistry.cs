using Magique.Domain.Entities;

namespace Magique.Infrastructure.Sync;

public enum SyncOwnershipPolicy
{
    PortalAuthoritative,
    OfficeLedger,
    StockDeltaReconciled,
    AppendOnly
}

public sealed record SyncEntityDescriptor(
    string EntityName,
    Type ClrType,
    SyncOwnershipPolicy Policy,
    int Priority,
    bool BroadcastToPosOnApply = false,
    bool SupportsSoftDelete = false
);

public static class SyncEntityRegistry
{
    private static readonly IReadOnlyList<SyncEntityDescriptor> AllDescriptors =
    [
        // Priority 1 — IAM / Security / Terminal Authorization (must propagate immediately)
        new(nameof(EmployeeUser), typeof(EmployeeUser), SyncOwnershipPolicy.PortalAuthoritative, 1, BroadcastToPosOnApply: true),
        new(nameof(EmployeeProfile), typeof(EmployeeProfile), SyncOwnershipPolicy.PortalAuthoritative, 1),
        new(nameof(RoleDefinition), typeof(RoleDefinition), SyncOwnershipPolicy.PortalAuthoritative, 1),
        new(nameof(PermissionDefinition), typeof(PermissionDefinition), SyncOwnershipPolicy.PortalAuthoritative, 1),
        new(nameof(RolePermissionGrant), typeof(RolePermissionGrant), SyncOwnershipPolicy.PortalAuthoritative, 1),
        new(nameof(UserBusinessUnitRole), typeof(UserBusinessUnitRole), SyncOwnershipPolicy.PortalAuthoritative, 1, BroadcastToPosOnApply: true),
        new(nameof(PosTerminal), typeof(PosTerminal), SyncOwnershipPolicy.PortalAuthoritative, 1, BroadcastToPosOnApply: true),

        // Priority 2 — Organization, Catalog, Pricing, Venue Setup & Settings
        new(nameof(BusinessUnit), typeof(BusinessUnit), SyncOwnershipPolicy.PortalAuthoritative, 2, BroadcastToPosOnApply: true, SupportsSoftDelete: true),
        new(nameof(Location), typeof(Location), SyncOwnershipPolicy.PortalAuthoritative, 2),
        new(nameof(Department), typeof(Department), SyncOwnershipPolicy.PortalAuthoritative, 2),
        new(nameof(IdentityCodeSequence), typeof(IdentityCodeSequence), SyncOwnershipPolicy.PortalAuthoritative, 2),
        new(nameof(SystemSetting), typeof(SystemSetting), SyncOwnershipPolicy.PortalAuthoritative, 2, BroadcastToPosOnApply: true),
        new(nameof(HardwareDevice), typeof(HardwareDevice), SyncOwnershipPolicy.PortalAuthoritative, 2, BroadcastToPosOnApply: true, SupportsSoftDelete: true),
        new(nameof(BarStation), typeof(BarStation), SyncOwnershipPolicy.PortalAuthoritative, 2, BroadcastToPosOnApply: true),
        new(nameof(VenueZone), typeof(VenueZone), SyncOwnershipPolicy.PortalAuthoritative, 2, BroadcastToPosOnApply: true),
        new(nameof(VenueTable), typeof(VenueTable), SyncOwnershipPolicy.PortalAuthoritative, 2, BroadcastToPosOnApply: true),
        new(nameof(BarProduct), typeof(BarProduct), SyncOwnershipPolicy.StockDeltaReconciled, 2, BroadcastToPosOnApply: true, SupportsSoftDelete: true),
        new(nameof(DrinkRecipe), typeof(DrinkRecipe), SyncOwnershipPolicy.PortalAuthoritative, 2, BroadcastToPosOnApply: true),
        new(nameof(DrinkRecipeIngredient), typeof(DrinkRecipeIngredient), SyncOwnershipPolicy.PortalAuthoritative, 2),
        new(nameof(BarCounterPolicy), typeof(BarCounterPolicy), SyncOwnershipPolicy.PortalAuthoritative, 2, BroadcastToPosOnApply: true),
        new(nameof(BarVenueGuestConfig), typeof(BarVenueGuestConfig), SyncOwnershipPolicy.PortalAuthoritative, 2),
        new(nameof(BarRevenueProtectionConfig), typeof(BarRevenueProtectionConfig), SyncOwnershipPolicy.PortalAuthoritative, 2),
        new(nameof(BarTerminalStockAllocation), typeof(BarTerminalStockAllocation), SyncOwnershipPolicy.OfficeLedger, 2),

        // Priority 3 — Hospitality Transactions, Stock Deltas, Finance & Assets
        new(nameof(StationStockBalance), typeof(StationStockBalance), SyncOwnershipPolicy.StockDeltaReconciled, 3, BroadcastToPosOnApply: true),
        new(nameof(BarOrder), typeof(BarOrder), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarOrderItem), typeof(BarOrderItem), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarStationTicket), typeof(BarStationTicket), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarSplitBill), typeof(BarSplitBill), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarOrderPayment), typeof(BarOrderPayment), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarCashCustody), typeof(BarCashCustody), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarDuty), typeof(BarDuty), SyncOwnershipPolicy.OfficeLedger, 3, BroadcastToPosOnApply: true),
        new(nameof(BarShift), typeof(BarShift), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarShiftCountLine), typeof(BarShiftCountLine), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarGrnReceipt), typeof(BarGrnReceipt), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarRestockTransfer), typeof(BarRestockTransfer), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarBreakageRecord), typeof(BarBreakageRecord), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarDailyReportSignOff), typeof(BarDailyReportSignOff), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarInterVenueTransfer), typeof(BarInterVenueTransfer), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarRevenueInvestigation), typeof(BarRevenueInvestigation), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarGuestProfile), typeof(BarGuestProfile), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarGuestFeedback), typeof(BarGuestFeedback), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(BarOfferVoucher), typeof(BarOfferVoucher), SyncOwnershipPolicy.OfficeLedger, 3),
        new(nameof(KitchenBatch), typeof(KitchenBatch), SyncOwnershipPolicy.OfficeLedger, 3),

        // Append-only Hospitality Ledgers
        new(nameof(BarStockMovement), typeof(BarStockMovement), SyncOwnershipPolicy.AppendOnly, 3),
        new(nameof(BarStockAdjustment), typeof(BarStockAdjustment), SyncOwnershipPolicy.AppendOnly, 3),
        new(nameof(BarOfflineSyncRecord), typeof(BarOfflineSyncRecord), SyncOwnershipPolicy.AppendOnly, 3),
        new(nameof(KitchenPortionAllocation), typeof(KitchenPortionAllocation), SyncOwnershipPolicy.AppendOnly, 3),

        // Assets (Portal-authoritative master & operational records)
        new(nameof(AssetCategory), typeof(AssetCategory), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(AssetItem), typeof(AssetItem), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(AssetRequest), typeof(AssetRequest), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(AssetCheckoutLog), typeof(AssetCheckoutLog), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(AssetMaintenanceIncident), typeof(AssetMaintenanceIncident), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(AssetDepreciationLedger), typeof(AssetDepreciationLedger), SyncOwnershipPolicy.AppendOnly, 3),
        new(nameof(PreventiveMaintenanceSchedule), typeof(PreventiveMaintenanceSchedule), SyncOwnershipPolicy.PortalAuthoritative, 3),

        // Finance & Invoicing (Portal-authoritative)
        new(nameof(ClientProfile), typeof(ClientProfile), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(Vendor), typeof(Vendor), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(Invoice), typeof(Invoice), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(InvoiceLineItem), typeof(InvoiceLineItem), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(PaymentRecord), typeof(PaymentRecord), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(InvoiceSequence), typeof(InvoiceSequence), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(ChartOfAccount), typeof(ChartOfAccount), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(FiscalPeriod), typeof(FiscalPeriod), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(TaxCode), typeof(TaxCode), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(FinancialAccount), typeof(FinancialAccount), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(JournalEntry), typeof(JournalEntry), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(JournalLine), typeof(JournalLine), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(FinanceRequest), typeof(FinanceRequest), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(ImprestRetirementLine), typeof(ImprestRetirementLine), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(CashTransfer), typeof(CashTransfer), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(BankReconciliation), typeof(BankReconciliation), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(BankReconciliationLine), typeof(BankReconciliationLine), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(PurchaseOrder), typeof(PurchaseOrder), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(PurchaseOrderLine), typeof(PurchaseOrderLine), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(VendorBill), typeof(VendorBill), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(VendorBillLine), typeof(VendorBillLine), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(VendorPayment), typeof(VendorPayment), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(EmployeeCompensationProfile), typeof(EmployeeCompensationProfile), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(PayrollRun), typeof(PayrollRun), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(PayrollPayslip), typeof(PayrollPayslip), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(Budget), typeof(Budget), SyncOwnershipPolicy.PortalAuthoritative, 3),
        new(nameof(BudgetLine), typeof(BudgetLine), SyncOwnershipPolicy.PortalAuthoritative, 3),

        // Priority 4 — Append-only Audit & Notifications
        new(nameof(EntityChangeAuditLog), typeof(EntityChangeAuditLog), SyncOwnershipPolicy.AppendOnly, 4),
        new(nameof(Notification), typeof(Notification), SyncOwnershipPolicy.AppendOnly, 4),
    ];

    private static readonly Dictionary<string, SyncEntityDescriptor> ByName =
        AllDescriptors.ToDictionary(d => d.EntityName, StringComparer.OrdinalIgnoreCase);

    private static readonly Dictionary<Type, SyncEntityDescriptor> ByType =
        AllDescriptors.ToDictionary(d => d.ClrType);

    public static bool TryGetByName(string entityName, out SyncEntityDescriptor descriptor) =>
        ByName.TryGetValue(entityName, out descriptor!);

    public static bool TryGetByType(Type clrType, out SyncEntityDescriptor descriptor) =>
        ByType.TryGetValue(clrType, out descriptor!);

    public static bool IsSyncable(Type clrType) => ByType.ContainsKey(clrType);
}
