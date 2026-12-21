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
            AppModule.FinanceAccounting,
            AppModule.AuditLogs,
            AppModule.UsersAccess,
            AppModule.Settings
        },
        [UserRole.EmployeeRequester] = new()
        {
            AppModule.SystemHub,
            AppModule.AssetManagement,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.DepartmentHead] = new()
        {
            AppModule.SystemHub,
            AppModule.AssetManagement,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.AssetStoreKeeper] = new()
        {
            AppModule.SystemHub,
            AppModule.AssetManagement,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.MainStoreManager] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.BarOperationsManager] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.WaiterFloorStaff] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.FrontBarBartender] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.AccountantBilling] = new()
        {
            AppModule.SystemHub,
            AppModule.InvoiceManagement,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.InventoryAuditor] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.AuditLogs,
            AppModule.Settings
        },
        [UserRole.SystemAdministrator] = new()
        {
            AppModule.SystemHub,
            AppModule.FinanceAccounting,
            AppModule.AuditLogs,
            AppModule.UsersAccess,
            AppModule.Settings
        },
        [UserRole.BarCashier] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.KitchenChef] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.BarSupervisor] = new()
        {
            AppModule.SystemHub,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.Settings
        },
        [UserRole.ExecutiveOwner] = new()
        {
            AppModule.SystemHub,
            AppModule.ExecutiveDashboard,
            AppModule.AssetManagement,
            AppModule.BarInventory,
            AppModule.InvoiceManagement,
            AppModule.FinanceAccounting,
            AppModule.AuditLogs,
            AppModule.UsersAccess,
            AppModule.Settings
        },
        [UserRole.DirectorOfOperations] = new()
        {
            AppModule.SystemHub,
            AppModule.ExecutiveDashboard,
            AppModule.AssetManagement,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.AuditLogs,
            AppModule.UsersAccess,
            AppModule.Settings
        },
        [UserRole.GroupBarManager] = new()
        {
            AppModule.SystemHub,
            AppModule.ExecutiveDashboard,
            AppModule.BarInventory,
            AppModule.FinanceAccounting,
            AppModule.AuditLogs,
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
            Permissions.BarRead, Permissions.BarOrderCreate, Permissions.BarDispense, Permissions.BarGrnManage, Permissions.BarAudit, Permissions.BarShiftOperate,
            Permissions.InvoicesRead, Permissions.InvoicesCreate, Permissions.InvoicesApprove,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceRequestReadDept,
            Permissions.FinanceRequestApproveFinal, Permissions.FinanceJournalRead, Permissions.FinancePeriodClose,
            Permissions.FinanceCreditNoteCreate, Permissions.FinanceArAgingRead, Permissions.FinanceReportsRead,
            Permissions.FinanceBudgetsManage, Permissions.FinanceApRead, Permissions.FinanceApApprove,
            Permissions.FinanceTaxRead, Permissions.FinancePayrollRead, Permissions.FinancePayrollApprove,
            Permissions.AuditRead,
            Permissions.SettingsRead, Permissions.SettingsOrgManage, Permissions.SettingsSecurityManage, Permissions.SettingsFinanceManage, Permissions.SettingsNotificationsManage,
            Permissions.HardwareBindLocal, Permissions.HardwareRegistryManage
        },
        [UserRole.SystemAdministrator] = new()
        {
            Permissions.UsersRead, Permissions.UsersActivate, Permissions.UsersReject, Permissions.UsersDeactivate, Permissions.UsersUnlock, Permissions.UsersManageRoles,
            Permissions.BusinessUnitsRead, Permissions.BusinessUnitsManage,
            Permissions.AssetsRead, Permissions.AssetsReadAll, Permissions.AssetsCreate,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceImprestRetire,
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
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceImprestRetire,
            Permissions.FinanceJournalRead, Permissions.FinanceReportsRead,
            Permissions.AuditRead,
            Permissions.SettingsRead
        },
        [UserRole.DepartmentHead] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.AssetsRead, Permissions.AssetsRequest, Permissions.AssetsApprove,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceRequestReadDept,
            Permissions.FinanceRequestApproveDept, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead
        },
        [UserRole.AssetStoreKeeper] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.AssetsRead, Permissions.AssetsCreate, Permissions.AssetsRequest, Permissions.AssetsApprove, Permissions.AssetsCheckout, Permissions.AssetsCheckin,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead, Permissions.HardwareBindLocal, Permissions.HardwareRegistryManage
        },
        [UserRole.EmployeeRequester] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.AssetsRead, Permissions.AssetsRequest,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead
        },
        [UserRole.BarOperationsManager] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarOrderCreate, Permissions.BarDispense, Permissions.BarGrnManage, Permissions.BarAudit, Permissions.BarShiftOperate,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceRequestReadDept,
            Permissions.FinanceRequestApproveDept, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead, Permissions.HardwareBindLocal, Permissions.HardwareRegistryManage
        },
        [UserRole.MainStoreManager] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarGrnManage, Permissions.BarShiftOperate,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead, Permissions.HardwareBindLocal
        },
        [UserRole.FrontBarBartender] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarOrderCreate, Permissions.BarDispense, Permissions.BarShiftOperate,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead, Permissions.HardwareBindLocal
        },
        [UserRole.WaiterFloorStaff] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarOrderCreate,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead
        },
        [UserRole.AccountantBilling] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.InvoicesRead, Permissions.InvoicesCreate, Permissions.InvoicesApprove,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceRequestVerify,
            Permissions.FinanceVoucherDisburse, Permissions.FinanceImprestRetire,
            Permissions.FinanceCoaManage, Permissions.FinanceJournalRead, Permissions.FinanceJournalPost,
            Permissions.FinanceReconcile, Permissions.FinanceTaxRead, Permissions.FinanceCreditNoteCreate,
            Permissions.FinancePaymentVoid, Permissions.FinanceArAgingRead, Permissions.FinanceReportsRead,
            Permissions.FinanceApRead, Permissions.FinanceApManage, Permissions.FinanceApPay,
            Permissions.FinanceTreasuryManage, Permissions.FinancePayrollRead, Permissions.FinancePayrollRun,
            Permissions.SettingsRead, Permissions.SettingsFinanceManage, Permissions.HardwareBindLocal
        },
        [UserRole.BarCashier] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarOrderCreate, Permissions.BarShiftOperate,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead, Permissions.HardwareBindLocal
        },
        [UserRole.KitchenChef] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarDispense,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead
        },
        [UserRole.BarSupervisor] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarOrderCreate, Permissions.BarDispense, Permissions.BarAudit, Permissions.BarShiftOperate,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceRequestReadDept,
            Permissions.FinanceRequestApproveDept, Permissions.FinanceImprestRetire,
            Permissions.SettingsRead, Permissions.HardwareBindLocal
        },
        [UserRole.ExecutiveOwner] = new()
        {
            Permissions.UsersRead, Permissions.UsersActivate, Permissions.UsersReject, Permissions.UsersDeactivate, Permissions.UsersUnlock, Permissions.UsersManageRoles,
            Permissions.BusinessUnitsRead, Permissions.BusinessUnitsManage,
            Permissions.AssetsRead, Permissions.AssetsReadAll, Permissions.AssetsCreate, Permissions.AssetsRequest, Permissions.AssetsApprove, Permissions.AssetsCheckout, Permissions.AssetsCheckin, Permissions.AssetsTransfer,
            Permissions.BarRead, Permissions.BarOrderCreate, Permissions.BarDispense, Permissions.BarGrnManage, Permissions.BarAudit, Permissions.BarShiftOperate,
            Permissions.InvoicesRead, Permissions.InvoicesCreate, Permissions.InvoicesApprove,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceRequestReadDept,
            Permissions.FinanceRequestApproveFinal, Permissions.FinanceJournalRead, Permissions.FinancePeriodClose,
            Permissions.FinanceCreditNoteCreate, Permissions.FinanceArAgingRead, Permissions.FinanceReportsRead,
            Permissions.FinanceBudgetsManage, Permissions.FinanceApRead, Permissions.FinanceApApprove,
            Permissions.FinanceTaxRead, Permissions.FinancePayrollRead, Permissions.FinancePayrollApprove,
            Permissions.AuditRead,
            Permissions.SettingsRead, Permissions.SettingsOrgManage, Permissions.SettingsSecurityManage, Permissions.SettingsFinanceManage, Permissions.SettingsNotificationsManage,
            Permissions.HardwareBindLocal, Permissions.HardwareRegistryManage
        },
        [UserRole.DirectorOfOperations] = new()
        {
            Permissions.UsersRead, Permissions.UsersActivate, Permissions.UsersUnlock,
            Permissions.BusinessUnitsRead, Permissions.BusinessUnitsManage,
            Permissions.AssetsRead, Permissions.AssetsReadAll, Permissions.AssetsApprove, Permissions.AssetsTransfer,
            Permissions.BarRead, Permissions.BarGrnManage, Permissions.BarAudit, Permissions.BarShiftOperate,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceRequestReadDept,
            Permissions.FinanceRequestApproveDept, Permissions.FinanceReportsRead, Permissions.FinanceBudgetsManage,
            Permissions.AuditRead,
            Permissions.SettingsRead, Permissions.SettingsOrgManage
        },
        [UserRole.GroupBarManager] = new()
        {
            Permissions.UsersRead,
            Permissions.BusinessUnitsRead,
            Permissions.BarRead, Permissions.BarGrnManage, Permissions.BarAudit, Permissions.BarShiftOperate,
            Permissions.FinanceRequestCreate, Permissions.FinanceRequestReadOwn, Permissions.FinanceRequestReadDept,
            Permissions.FinanceRequestApproveDept, Permissions.FinanceReportsRead,
            Permissions.AuditRead,
            Permissions.SettingsRead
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
