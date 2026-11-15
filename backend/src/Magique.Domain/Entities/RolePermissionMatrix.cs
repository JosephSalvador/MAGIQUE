using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

public static class RolePermissionMatrix
{
    private static readonly Dictionary<UserRole, List<AppModule>> RoleModules = new()
    {
        [UserRole.ManagingDirector] = new()
        {
            AppModule.SystemHub,
            AppModule.ExecutiveDashboard,
            AppModule.AssetManagement,
            AppModule.BarInventory,
            AppModule.InvoiceManagement,
            AppModule.UsersAccess,
            AppModule.Settings
        },
        [UserRole.EmployeeRequester] = new()
        {
            AppModule.SystemHub,
            AppModule.AssetManagement,
            AppModule.Settings
        },
        [UserRole.DepartmentHead] = new()
        {
            AppModule.SystemHub,
            AppModule.AssetManagement,
            AppModule.Settings
        },
        [UserRole.AssetStoreKeeper] = new()
        {
            AppModule.SystemHub,
            AppModule.AssetManagement,
            AppModule.Settings
        },
        [UserRole.MainStoreManager] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.Settings
        },
        [UserRole.BarOperationsManager] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.Settings
        },
        [UserRole.WaiterFloorStaff] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.Settings
        },
        [UserRole.FrontBarBartender] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.Settings
        },
        [UserRole.AccountantBilling] = new()
        {
            AppModule.SystemHub,
            AppModule.InvoiceManagement,
            AppModule.Settings
        },
        [UserRole.InventoryAuditor] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.Settings
        },
        [UserRole.SystemAdministrator] = new()
        {
            AppModule.SystemHub,
            AppModule.UsersAccess,
            AppModule.Settings
        }
    };

    public static IReadOnlyList<AppModule> GetAuthorizedModules(UserRole role, AccountStatus status = AccountStatus.Active)
    {
        // Zero-Trust: If staff is unactivated, locked, rejected, or deactivated, they retain NOTHING (0 modules).
        if (status != AccountStatus.Active)
        {
            return Array.Empty<AppModule>();
        }

        return RoleModules.TryGetValue(role, out var modules) ? modules : Array.Empty<AppModule>();
    }

    public static bool HasAccessToModule(UserRole role, AccountStatus status, AppModule module)
    {
        if (status != AccountStatus.Active)
        {
            return false;
        }

        return GetAuthorizedModules(role, status).Contains(module);
    }
}
