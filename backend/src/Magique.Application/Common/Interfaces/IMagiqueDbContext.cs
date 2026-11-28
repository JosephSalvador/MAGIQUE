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

    // Hospitality, Bar POS & Stock Ledger (hospitality)
    DbSet<BarStation> BarStations { get; }
    DbSet<VenueZone> VenueZones { get; }
    DbSet<VenueTable> VenueTables { get; }
    DbSet<BarProduct> BarProducts { get; }
    DbSet<StationStockBalance> StationStockBalances { get; }
    DbSet<BarGrnReceipt> BarGrnReceipts { get; }
    DbSet<BarRestockTransfer> BarRestockTransfers { get; }
    DbSet<BarStockMovement> BarStockMovements { get; }
    DbSet<BarOrder> BarOrders { get; }
    DbSet<BarOrderItem> BarOrderItems { get; }
    DbSet<BarStationTicket> BarStationTickets { get; }
    DbSet<BarOrderPayment> BarOrderPayments { get; }
    DbSet<BarBreakageRecord> BarBreakageRecords { get; }
    DbSet<BarShift> BarShifts { get; }
    DbSet<BarShiftCountLine> BarShiftCountLines { get; }
    DbSet<DrinkRecipe> DrinkRecipes { get; }
    DbSet<DrinkRecipeIngredient> DrinkRecipeIngredients { get; }

    // Security Audit & Notifications (audit)
    DbSet<SecurityAuditLog> SecurityAuditLogs { get; }
    DbSet<Notification> Notifications { get; }
    DbSet<UserDeviceToken> UserDeviceTokens { get; }

    Task<int> SaveChangesAsync(CancellationToken cancellationToken = default);
}
