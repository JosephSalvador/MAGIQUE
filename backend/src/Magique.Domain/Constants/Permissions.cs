namespace Magique.Domain.Constants;

public static class Permissions
{
    // Identity & Access Management (IAM)
    public const string UsersRead = "users:read";
    public const string UsersRegister = "users:register";
    public const string UsersActivate = "users:activate";
    public const string UsersReject = "users:reject";
    public const string UsersDeactivate = "users:deactivate";
    public const string UsersUnlock = "users:unlock";
    public const string UsersManageRoles = "users:manage-roles";

    // Business Units / Subsidiaries
    public const string BusinessUnitsRead = "business-units:read";
    public const string BusinessUnitsManage = "business-units:manage";

    // Assets & Equipment Management
    public const string AssetsRead = "assets:read";
    public const string AssetsReadAll = "assets:read-all"; // Cross-subsidiary global view
    public const string AssetsCreate = "assets:create";
    public const string AssetsRequest = "assets:request";
    public const string AssetsApprove = "assets:approve";
    public const string AssetsCheckout = "assets:checkout"; // Dual-PIN Digital Handshake
    public const string AssetsCheckin = "assets:checkin";   // Damage exception capture & billing
    public const string AssetsTransfer = "assets:transfer"; // Inter-company asset transfer

    // Bar Inventory & Dispensing
    public const string BarRead = "bar:read";
    public const string BarOrderCreate = "bar:order-create";
    public const string BarDispense = "bar:dispense";
    public const string BarGrnManage = "bar:grn-manage";
    public const string BarAudit = "bar:audit";

    // Invoicing & Billing
    public const string InvoicesRead = "invoices:read";
    public const string InvoicesCreate = "invoices:create";
    public const string InvoicesApprove = "invoices:approve";

    // Security & Compliance Audit
    public const string AuditRead = "audit:read";

    // Enterprise Settings & Hardware Management
    public const string SettingsRead = "settings:read";
    public const string SettingsOrgManage = "settings:org-manage";
    public const string SettingsSecurityManage = "settings:security-manage";
    public const string SettingsFinanceManage = "settings:finance-manage";
    public const string SettingsNotificationsManage = "settings:notifications-manage";
    public const string HardwareBindLocal = "hardware:bind-local";
    public const string HardwareRegistryManage = "hardware:registry-manage";

    // External Client Portal (Strictly scoped to ClientProfile.PortalUserId)
    public const string ClientPortalRead = "client-portal:read";
}
