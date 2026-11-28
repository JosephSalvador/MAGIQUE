using Magique.Domain.Constants;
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

    private static readonly Dictionary<UserRole, List<string>> RolePermissions = new()
    {
        [UserRole.ManagingDirector] = new()
        {
            Permissions.UsersRead, Permissions.UsersActivate, Permissions.UsersReject, Permissions.UsersDeactivate, Permissions.UsersUnlock, Permissions.UsersManageRoles,
            Permissions.BusinessUnitsRead, Permissions.BusinessUnitsManage,
            Permissions.AssetsRead, Permissions.AssetsReadAll, Permissions.AssetsCreate, Permissions.AssetsRequest, Permissions.AssetsApprove, Permissions.AssetsCheckout, Permissions.AssetsCheckin, Permissions.AssetsTransfer,
            Permissions.BarRead, Permissions.BarOrderCreate, Permissions.BarDispense, Permissions.BarGrnManage, Permissions.BarAudit,
            Permissions.InvoicesRead, Permissions.InvoicesCreate, Permissions.InvoicesApprove,
            Permissions.AuditRead,
            Permissions.SettingsRead, Permissions.SettingsOrgManage, Permissions.SettingsSecurityManage, Permissions.SettingsFinanceManage, Permissions.SettingsNotificationsManage,
            Permissions.HardwareBindLocal, Permissions.HardwareRegistryManage
        },
        [UserRole.SystemAdministrator] = new()
        {
            Permissions.UsersRead, Permissions.UsersActivate, Permissions.UsersReject, Permissions.UsersDeactivate, Permissions.UsersUnlock, Permissions.UsersManageRoles,
            Permissions.BusinessUnitsRead, Permissions.BusinessUnitsManage,
            Permissions.AssetsRead, Permissions.AssetsReadAll, Permissions.AssetsCreate,
            Permissions.AuditRead,
            Permissions.SettingsRead, Permissions.SettingsOrgManage, Permissions.SettingsSecurityManage, Permissions.SettingsNotificationsManage,
            Permissions.HardwareBindLocal, Permissions.HardwareRegistryManage
        },
        [UserRole.InventoryAuditor] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.AssetsRead, Permissions.AssetsReadAll,
            Permissions.BarRead, Permissions.BarAudit,
            Permissions.AuditRead,
            Permissions.SettingsRead
        },
        [UserRole.DepartmentHead] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.AssetsRead, Permissions.AssetsRequest, Permissions.AssetsApprove,
            Permissions.SettingsRead
        },
        [UserRole.AssetStoreKeeper] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.AssetsRead, Permissions.AssetsCreate, Permissions.AssetsRequest, Permissions.AssetsApprove, Permissions.AssetsCheckout, Permissions.AssetsCheckin,
            Permissions.SettingsRead, Permissions.HardwareBindLocal, Permissions.HardwareRegistryManage
        },
        [UserRole.EmployeeRequester] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.AssetsRead, Permissions.AssetsRequest,
            Permissions.SettingsRead
        },
        [UserRole.BarOperationsManager] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarOrderCreate, Permissions.BarDispense, Permissions.BarGrnManage, Permissions.BarAudit,
            Permissions.SettingsRead, Permissions.HardwareBindLocal, Permissions.HardwareRegistryManage
        },
        [UserRole.MainStoreManager] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarGrnManage,
            Permissions.SettingsRead, Permissions.HardwareBindLocal
        },
        [UserRole.FrontBarBartender] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarDispense,
            Permissions.SettingsRead, Permissions.HardwareBindLocal
        },
        [UserRole.WaiterFloorStaff] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarOrderCreate,
            Permissions.SettingsRead
        },
        [UserRole.AccountantBilling] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.InvoicesRead, Permissions.InvoicesCreate, Permissions.InvoicesApprove,
            Permissions.SettingsRead, Permissions.SettingsFinanceManage, Permissions.HardwareBindLocal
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

    public static IReadOnlyList<string> GetPermissions(UserRole role, AccountStatus status = AccountStatus.Active)
    {
        // Zero-Trust: If not active, grant 0 permissions.
        if (status != AccountStatus.Active)
        {
            return Array.Empty<string>();
        }

        return RolePermissions.TryGetValue(role, out var perms) ? perms : Array.Empty<string>();
    }

    public static bool HasPermission(UserRole role, AccountStatus status, string permission)
    {
        if (status != AccountStatus.Active)
        {
            return false;
        }

        return GetPermissions(role, status).Contains(permission);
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
