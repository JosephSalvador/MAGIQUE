import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/csv_export_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/magique_ui.dart';
import 'widgets/add_staff_dialog.dart';

class _AccessRolePreset {
  final String apiRole;
  final String roleTitle;
  final String labelEn;
  final String labelSw;
  final IconData icon;
  final String entityType; // 'hospitality' | 'operations' | 'shared'

  const _AccessRolePreset({
    required this.apiRole,
    required this.roleTitle,
    required this.labelEn,
    required this.labelSw,
    required this.icon,
    required this.entityType,
  });

  String label(bool sw) => sw ? labelSw : labelEn;
}

class UsersAccessScreen extends StatefulWidget {
  final AppState state;

  const UsersAccessScreen({super.key, required this.state});

  @override
  State<UsersAccessScreen> createState() => _UsersAccessScreenState();
}

class _UsersAccessScreenState extends State<UsersAccessScreen> {
  String _departmentFilter = 'All';
  String _businessFilter = 'All';
  int _activeTab = 0; // 0: Active, 1: Waiting, 2: Locked, 3: Audit Log
  bool _isSyncing = false;

  static const List<_AccessRolePreset> _rolePresets = [
    _AccessRolePreset(
      apiRole: 'FrontBarBartender',
      roleTitle: 'Front Bar Bartender',
      labelEn: 'Bartender',
      labelSw: 'Mhudumu Baa',
      icon: Icons.local_bar_rounded,
      entityType: 'hospitality',
    ),
    _AccessRolePreset(
      apiRole: 'WaiterFloorStaff',
      roleTitle: 'Waiter / Floor Staff',
      labelEn: 'Muhudumu',
      labelSw: 'Muhudumu',
      icon: Icons.room_service_rounded,
      entityType: 'hospitality',
    ),
    _AccessRolePreset(
      apiRole: 'BarCashier',
      roleTitle: 'Bar Cashier',
      labelEn: 'Cashier',
      labelSw: 'Keshia',
      icon: Icons.payments_outlined,
      entityType: 'hospitality',
    ),
    _AccessRolePreset(
      apiRole: 'KitchenChef',
      roleTitle: 'Kitchen Chef / Jikoni',
      labelEn: 'Cooker / Jikoni',
      labelSw: 'Mpishi / Jikoni',
      icon: Icons.soup_kitchen_outlined,
      entityType: 'hospitality',
    ),
    _AccessRolePreset(
      apiRole: 'BarSupervisor',
      roleTitle: 'Bar Supervisor',
      labelEn: 'Supervisor',
      labelSw: 'Msimamizi',
      icon: Icons.verified_user_outlined,
      entityType: 'hospitality',
    ),
    _AccessRolePreset(
      apiRole: 'BarOperationsManager',
      roleTitle: 'Bar Operations Manager',
      labelEn: 'Bar Manager',
      labelSw: 'Meneja Baa',
      icon: Icons.manage_accounts_rounded,
      entityType: 'hospitality',
    ),
    _AccessRolePreset(
      apiRole: 'AssetStoreKeeper',
      roleTitle: 'Asset Store Keeper',
      labelEn: 'Storekeeper',
      labelSw: 'Mtunza Stoo',
      icon: Icons.inventory_2_rounded,
      entityType: 'operations',
    ),
    _AccessRolePreset(
      apiRole: 'MainStoreManager',
      roleTitle: 'Main Store Manager',
      labelEn: 'Store Lead',
      labelSw: 'Mkuu Stoo',
      icon: Icons.warehouse_rounded,
      entityType: 'shared',
    ),
    _AccessRolePreset(
      apiRole: 'AccountantBilling',
      roleTitle: 'Accountant / Billing',
      labelEn: 'Accountant',
      labelSw: 'Mhasibu',
      icon: Icons.receipt_long_rounded,
      entityType: 'shared',
    ),
    _AccessRolePreset(
      apiRole: 'InventoryAuditor',
      roleTitle: 'Inventory Auditor',
      labelEn: 'Auditor',
      labelSw: 'Mkaguzi',
      icon: Icons.fact_check_rounded,
      entityType: 'shared',
    ),
    _AccessRolePreset(
      apiRole: 'EmployeeRequester',
      roleTitle: 'Employee / Requester',
      labelEn: 'Staff',
      labelSw: 'Mfanyakazi',
      icon: Icons.person_rounded,
      entityType: 'operations',
    ),
  ];

  static const Map<String, String> _roleDisplayToApiEnum = {
    'Employee / Requester': 'EmployeeRequester',
    'Asset Store Keeper': 'AssetStoreKeeper',
    'Front Bar Bartender': 'FrontBarBartender',
    'Waiter / Floor Staff': 'WaiterFloorStaff',
    'Bar Cashier': 'BarCashier',
    'Kitchen Chef / Jikoni': 'KitchenChef',
    'Bar Supervisor': 'BarSupervisor',
    'Department Head': 'DepartmentHead',
    'Accountant / Billing': 'AccountantBilling',
    'Bar Operations Manager': 'BarOperationsManager',
    'Main Store Manager': 'MainStoreManager',
    'Inventory Auditor': 'InventoryAuditor',
    'System Administrator': 'SystemAdministrator',
  };

  List<_AccessRolePreset> _presetsForEmployee(EmployeeAccount emp) {
    final buText = '${emp.businessUnitName ?? ''} ${emp.department}'.toLowerCase();
    final isHospitality = buText.contains('lounge') ||
        buText.contains('bar') ||
        buText.contains('hospitality') ||
        buText.contains('beverage') ||
        buText.contains('kitchen') ||
        buText.contains('floor') ||
        buText.contains('cashier');
    final isOperations = buText.contains('media') ||
        buText.contains('events') ||
        buText.contains('asset') ||
        buText.contains('production');
    if (isHospitality && !isOperations) {
      return _rolePresets.where((r) => r.entityType == 'hospitality' || r.entityType == 'shared').toList();
    }
    if (isOperations && !isHospitality) {
      return _rolePresets.where((r) => r.entityType == 'operations' || r.entityType == 'shared').toList();
    }
    return _rolePresets;
  }

  String _resolveApiRole(String raw) {
    final norm = raw.replaceAll(' ', '').replaceAll('/', '').toLowerCase();
    for (final p in _rolePresets) {
      if (p.apiRole.toLowerCase() == norm ||
          p.roleTitle.replaceAll(' ', '').replaceAll('/', '').toLowerCase() == norm) {
        return p.apiRole;
      }
    }
    return _roleDisplayToApiEnum[raw] ?? 'EmployeeRequester';
  }

  @override
  void initState() {
    super.initState();
    _applyPendingTab();
    if (ApiService.hasActiveSession) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _syncLiveUsersFromApi();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant UsersAccessScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _applyPendingTab();
  }

  void _applyPendingTab() {
    final persona = widget.state.currentPersona;
    final tab = widget.state.consumePendingNavigationTab();
    if (tab == 'holding_queue') {
      _activeTab = 1;
      widget.state.setSubScreen(1);
    } else if (tab == 'locked_accounts') {
      _activeTab = 2;
      widget.state.setSubScreen(2);
    } else if (tab == 'audit_logs') {
      _activeTab = 3;
      widget.state.setSubScreen(3);
    } else {
      int target = widget.state.subScreenIndex;
      if (target == 1 &&
          !(persona.hasCapability(UserCapability.activateStaff) ||
              persona.hasCapability(UserCapability.provisionStaff) ||
              persona.isGroupOwner)) {
        target = 0;
      }
      if (target == 2 && !(persona.hasCapability(UserCapability.lockUnlockStaff) || persona.isGroupOwner)) {
        target = 0;
      }
      if (target == 3 && !(persona.hasCapability(UserCapability.viewSecurityAuditLogs) || persona.isGroupOwner)) {
        target = 0;
      }
      _activeTab = target;
    }
  }

  Future<void> _syncLiveUsersFromApi() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    try {
      await widget.state.syncAllLiveDataFromApi();
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  String _getTitleForActiveTab(int tab, AppStrings s) {
    switch (tab) {
      case 0:
        return s.usersTabActive;
      case 1:
        return s.usersTabPending;
      case 2:
        return s.usersTabLocked;
      case 3:
        return s.usersTabAudit;
      default:
        return s.usersTitle;
    }
  }

  String _friendlyRoleLabel(String rawRole, bool sw) {
    final lower = rawRole.toLowerCase();
    if (lower.contains('executive') || lower.contains('owner')) return sw ? 'Mmiliki' : 'Executive Owner';
    if (lower.contains('director of operations') || lower.contains('directorofoperations')) {
      return sw ? 'Mkurugenzi Operesheni' : 'Director of Operations';
    }
    if (lower.contains('group bar') || lower.contains('groupbar')) {
      return sw ? 'Meneja Baa Zote (Group)' : 'Group Bar Manager (All Bars)';
    }
    if (lower.contains('bartender')) return sw ? 'Mhudumu Baa' : 'Bartender';
    if (lower.contains('cashier') || lower.contains('keshia')) return sw ? 'Keshia' : 'Cashier';
    if (lower.contains('kitchen') || lower.contains('chef') || lower.contains('jikoni')) {
      return sw ? 'Mpishi / Jikoni' : 'Kitchen / Chef';
    }
    if (lower.contains('supervisor')) return sw ? 'Msimamizi Baa' : 'Bar Supervisor';
    if (lower.contains('waiter') || lower.contains('floor')) return sw ? 'Mhudumu' : 'Waiter / Floor Staff';
    if (lower.contains('store keeper') || lower.contains('storekeeper')) return sw ? 'Mtunza Stoo' : 'Asset Storekeeper';
    if (lower.contains('store manager') || lower.contains('mainstore')) return sw ? 'Mkuu Stoo' : 'Main Store Manager';
    if (lower.contains('bar operations') || lower.contains('baroperations')) return sw ? 'Meneja Baa' : 'Bar Operations Manager';
    if (lower.contains('department head')) return sw ? 'Mkuu wa Idara' : 'Department Head';
    if (lower.contains('accountant') || lower.contains('billing')) return sw ? 'Mhasibu' : 'Accountant / Billing';
    if (lower.contains('auditor')) return sw ? 'Mkaguzi' : 'Inventory Auditor';
    if (lower.contains('managing director')) return sw ? 'Mkurugenzi Mkuu' : 'Managing Director';
    if (lower.contains('administrator')) return sw ? 'Msimamizi Mfumo' : 'System Admin';
    return sw ? 'Mfanyakazi' : 'Employee / Staff';
  }

  String _friendlyRolesSummary(EmployeeAccount emp, bool sw) {
    return emp.allRoles.map((r) => _friendlyRoleLabel(r, sw)).join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final sw = widget.state.isSwahili;

    final employees = widget.state.employees.where((emp) {
      if (_activeTab == 0 && emp.status != 'Active') return false;
      if (_activeTab == 1 && emp.status != 'PendingActivation') return false;
      if (_activeTab == 2 && emp.status != 'Locked') return false;

      if (_departmentFilter != 'All' && emp.department != _departmentFilter) {
        return false;
      }
      if (_businessFilter != 'All') {
        if (_businessFilter == 'HQ' && emp.scope != UserScope.global) return false;
        if (_businessFilter != 'HQ' && emp.businessUnitName != _businessFilter) return false;
      }
      return true;
    }).toList();

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _getTitleForActiveTab(_activeTab, s),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (ApiService.hasActiveSession)
                    OutlinedButton.icon(
                      onPressed: _isSyncing ? null : _syncLiveUsersFromApi,
                      icon: _isSyncing
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.refresh_rounded, size: 17),
                      label: Text(s.refreshLabel),
                    ),
                  if (widget.state.currentPersona.hasCapability(UserCapability.provisionStaff) ||
                      widget.state.currentPersona.isGroupOwner)
                    ElevatedButton.icon(
                      onPressed: () => AddStaffDialog.show(
                        context,
                        state: widget.state,
                        onStaffAdded: _syncLiveUsersFromApi,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: Text(
                        s.btnAddEmployee,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          if (_activeTab == 3) ...[
            _buildAuditLogsView(s, sw),
          ] else ...[
            _buildEmployeeAccountsTableView(employees, s, sw),
          ],
        ],
      ),
    );
  }

  Widget _buildEmployeeAccountsTableView(List<EmployeeAccount> employees, AppStrings s, bool sw) {
    final canManageAccess = widget.state.currentPersona.isGroupOwner ||
        widget.state.currentPersona.hasCapability(UserCapability.modifyPermissions);

    return MagiqueDataTable<EmployeeAccount>(
      items: employees,
      itemId: (emp) => emp.id,
      title: _getTitleForActiveTab(_activeTab, s),
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: true,
      searchHint: sw ? 'Tafuta jina au namba...' : 'Search name or ID...',
      searchMatcher: (emp, q) {
        return emp.name.toLowerCase().contains(q) ||
            emp.code.toLowerCase().contains(q) ||
            emp.department.toLowerCase().contains(q) ||
            emp.roleTitle.toLowerCase().contains(q) ||
            (emp.businessUnitName != null && emp.businessUnitName!.toLowerCase().contains(q));
      },
      filterBar: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            DropdownButton<String>(
              value: _businessFilter,
              items: {
                'All',
                'HQ',
                ...widget.state.businessUnits.map((b) => b.name),
              }.map((b) {
                final label = b == 'All'
                    ? s.allCompaniesChip
                    : (b == 'HQ' ? (sw ? 'Makao Makuu' : 'Main HQ') : b);
                return DropdownMenuItem(value: b, child: Text(label, style: const TextStyle(fontSize: 12.5)));
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _businessFilter = val);
              },
            ),
            const SizedBox(width: 14),
            DropdownButton<String>(
              value: _departmentFilter,
              items: [
                'All',
                'Executive Governance',
                'Production & Media',
                'Operations',
                'Hospitality',
                'Bar Dispensing',
                'Finance',
              ].map((d) {
                final label = d == 'All' ? (sw ? 'Idara Zote' : 'All Teams') : d;
                return DropdownMenuItem(value: d, child: Text(label, style: const TextStyle(fontSize: 12.5)));
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _departmentFilter = val);
              },
            ),
          ],
        ),
      ),
      onRowTap: (emp) => _showEmployeeDetailDrawer(context, emp),
      mobileCardBuilder: (context, emp) => Container(
        padding: AppSpacing.paddingBase,
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: AppRadius.radiusLg,
          border: Border.all(color: AppColors.borderLight),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: emp.status == 'PendingActivation'
                      ? AppColors.warningAmberBg
                      : (emp.status == 'Locked' ? AppColors.dangerRedBg : AppColors.successGreenBg),
                  child: Text(
                    emp.name.split(' ').where((e) => e.isNotEmpty).map((e) => e[0]).take(2).join(),
                    style: TextStyle(
                      color: emp.status == 'PendingActivation'
                          ? AppColors.warningAmber
                          : (emp.status == 'Locked' ? AppColors.dangerRed : AppColors.successGreen),
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(emp.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text('${emp.code} · ${_friendlyRolesSummary(emp, sw)}',
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                    ],
                  ),
                ),
                _buildStatusBadge(emp.status, sw),
              ],
            ),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(emp.department, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Wrap(
                  spacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (emp.status == 'PendingActivation')
                      ElevatedButton.icon(
                        onPressed: () => _showActivateDialog(context, emp),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.check_circle_outline, size: 14),
                        label: Text(sw ? 'Kubali' : 'Approve', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      )
                    else if (emp.status == 'Locked')
                      ElevatedButton.icon(
                        onPressed: () => _showUnlockDialog(context, emp),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.successGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.lock_open_rounded, size: 14),
                        label: Text(sw ? 'Fungua' : 'Unlock', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    if (canManageAccess)
                      OutlinedButton(
                        onPressed: () => _showPermissionsMatrixDialog(context, emp),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text(sw ? 'Ruhusa' : 'Access', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
      columns: [
        MagiqueTableColumn<EmployeeAccount>(
          id: 'employee',
          label: sw ? 'MFANYAKAZI' : 'STAFF',
          sortable: true,
          comparator: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          cellBuilder: (context, emp) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: emp.status == 'PendingActivation'
                    ? AppColors.warningAmberBg
                    : (emp.status == 'Locked' ? AppColors.dangerRedBg : AppColors.successGreenBg),
                child: Text(
                  emp.name.split(' ').where((e) => e.isNotEmpty).map((e) => e[0]).take(2).join(),
                  style: TextStyle(
                    color: emp.status == 'PendingActivation'
                        ? AppColors.warningAmber
                        : (emp.status == 'Locked' ? AppColors.dangerRed : AppColors.successGreen),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(emp.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      const SizedBox(width: 6),
                      _buildBusinessBadge(emp, sw),
                    ],
                  ),
                  Text(emp.code, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                ],
              ),
            ],
          ),
        ),
        MagiqueTableColumn<EmployeeAccount>(
          id: 'department',
          label: sw ? 'IDARA' : 'TEAM',
          sortable: true,
          comparator: (a, b) => a.department.compareTo(b.department),
          cellBuilder: (context, emp) => Text(emp.department, style: const TextStyle(fontSize: 12)),
        ),
        MagiqueTableColumn<EmployeeAccount>(
          id: 'role',
          label: sw ? 'VYEO' : 'ROLES',
          sortable: true,
          comparator: (a, b) => a.roleTitle.compareTo(b.roleTitle),
          cellBuilder: (context, emp) {
            final roles = emp.allRoles;
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (int i = 0; i < roles.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: i == 0 ? AppColors.primaryBlueTint : AppColors.subtleSurface,
                          borderRadius: AppRadius.radiusPill,
                          border: Border.all(
                            color: i == 0
                                ? AppColors.primaryBlue.withValues(alpha: 0.35)
                                : AppColors.borderLight,
                          ),
                        ),
                        child: Text(
                          _friendlyRoleLabel(roles[i], sw),
                          style: TextStyle(
                            color: i == 0 ? AppColors.primaryBlue : AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  emp.lastLogin,
                  style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                ),
              ],
            );
          },
        ),
        MagiqueTableColumn<EmployeeAccount>(
          id: 'status',
          label: sw ? 'HALI' : 'STATUS',
          sortable: true,
          comparator: (a, b) => a.status.compareTo(b.status),
          cellBuilder: (context, emp) => _buildStatusBadge(emp.status, sw),
        ),
        MagiqueTableColumn<EmployeeAccount>(
          id: 'actions',
          label: sw ? 'VITENDO' : 'ACTIONS',
          isActionColumn: true,
          cellBuilder: (context, emp) {
            Widget? primary;
            if (emp.status == 'PendingActivation') {
              primary = ElevatedButton.icon(
                onPressed: () => _showActivateDialog(context, emp),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.check_circle_outline, size: 14),
                label: Text(sw ? 'Kubali' : 'Approve', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              );
            } else if (emp.status == 'Locked') {
              primary = ElevatedButton.icon(
                onPressed: () => _showUnlockDialog(context, emp),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.successGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.lock_open_rounded, size: 14),
                label: Text(sw ? 'Fungua' : 'Unlock', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              );
            }

            return MagiqueRowActionMenu<EmployeeAccount>(
              item: emp,
              primaryAction: primary,
              actions: [
                MagiqueRowAction<EmployeeAccount>(
                  label: sw ? 'Taarifa' : 'View Profile',
                  icon: Icons.person_search_outlined,
                  onTap: (item) => _showEmployeeDetailDrawer(context, item),
                ),
                if (canManageAccess)
                  MagiqueRowAction<EmployeeAccount>(
                    label: sw ? 'Cheo & Ruhusa' : 'Role & Access',
                    icon: Icons.shield_outlined,
                    color: AppColors.primaryBlue,
                    onTap: (item) => _showPermissionsMatrixDialog(context, item),
                  ),
                if (emp.hasPendingInitialCredentials &&
                    (canManageAccess || widget.state.currentPersona.hasCapability(UserCapability.provisionStaff)))
                  MagiqueRowAction<EmployeeAccount>(
                    label: sw ? 'Nyaraka za Mwanzo' : 'Initial Credentials',
                    icon: Icons.key_rounded,
                    color: AppColors.successGreen,
                    onTap: (item) => _showInitialCredentials(context, item),
                  ),
                if (canManageAccess || widget.state.currentPersona.hasCapability(UserCapability.lockUnlockStaff))
                  MagiqueRowAction<EmployeeAccount>(
                    label: sw ? 'Weka Upya Nywila / PIN' : 'Reset Password / PIN',
                    icon: Icons.lock_reset_rounded,
                    onTap: (item) => _showResetPinDialog(context, item),
                  ),
                if (emp.status != 'PendingActivation' && canManageAccess)
                  MagiqueRowAction<EmployeeAccount>(
                    label: sw ? 'Hariri' : 'Edit',
                    icon: Icons.edit_outlined,
                    color: AppColors.primaryBlue,
                    onTap: (item) => _showEditStaffDialog(context, item),
                  ),
                if (emp.status != 'PendingActivation')
                  MagiqueRowAction<EmployeeAccount>(
                    label: emp.status == 'Locked'
                        ? (sw ? 'Fungua Akaunti' : 'Unlock')
                        : (sw ? 'Funga Akaunti' : 'Lock'),
                    icon: emp.status == 'Locked' ? Icons.lock_open_rounded : Icons.lock_outline,
                    color: AppColors.warningAmber,
                    onTap: (item) {
                      if (item.status == 'Locked') {
                        _showUnlockDialog(context, item);
                      } else {
                        _showLockDialog(context, item);
                      }
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildAuditLogsView(AppStrings s, bool sw) {
    final logs = widget.state.securityAuditLogs;

    return MagiqueDataTable<SecurityAuditEntry>(
      items: logs,
      itemId: (log) => log.id,
      title: s.usersTabAudit,
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: false,
      searchHint: sw ? 'Tafuta tukio au jina...' : 'Search action or staff...',
      searchMatcher: (log, q) {
        return log.action.toLowerCase().contains(q) ||
            log.actorName.toLowerCase().contains(q) ||
            log.actorEmployeeCode.toLowerCase().contains(q) ||
            log.resource.toLowerCase().contains(q) ||
            log.category.toLowerCase().contains(q);
      },
      toolbarActions: [
        OutlinedButton.icon(
          onPressed: logs.isEmpty
              ? null
              : () {
                  final timestamp = DateTime.now().toIso8601String().split('T').first;
                  CsvExportService.downloadAuditLogsCsv(
                    logs,
                    'Magique_Audit_Log_$timestamp.csv',
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(sw ? 'CSV imepakuliwa' : 'CSV exported')),
                  );
                },
          icon: const Icon(Icons.download_rounded, size: 15),
          label: Text(sw ? 'Pakua CSV' : 'Export CSV', style: const TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
      mobileCardBuilder: (context, log) => Container(
        padding: AppSpacing.paddingBase,
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: AppRadius.radiusLg,
          border: Border.all(color: AppColors.borderLight),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    log.action,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: log.isSuccess ? AppColors.textPrimary : AppColors.dangerRed,
                    ),
                  ),
                ),
                MagiqueStatusBadge.trafficLight(
                  status: log.isSuccess ? (sw ? 'Sawa' : 'OK') : (sw ? 'Imekataliwa' : 'Denied'),
                  tone: log.isSuccess ? TrafficLightTone.green : TrafficLightTone.red,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${log.actorName} (${log.actorEmployeeCode})',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
          ],
        ),
      ),
      columns: [
        MagiqueTableColumn<SecurityAuditEntry>(
          id: 'time',
          label: sw ? 'MUDA' : 'TIME',
          sortable: true,
          comparator: (a, b) => a.timestamp.compareTo(b.timestamp),
          cellBuilder: (context, log) => Text(
            '${log.timestamp.hour.toString().padLeft(2, "0")}:${log.timestamp.minute.toString().padLeft(2, "0")}',
            style: AppTypography.tabularStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
          ),
        ),
        MagiqueTableColumn<SecurityAuditEntry>(
          id: 'status',
          label: sw ? 'HALI' : 'STATUS',
          sortable: true,
          comparator: (a, b) => a.isSuccess ? 1 : -1,
          cellBuilder: (context, log) => MagiqueStatusBadge.trafficLight(
            status: log.isSuccess ? (sw ? 'Sawa' : 'OK') : (sw ? 'Imekataliwa' : 'Denied'),
            tone: log.isSuccess ? TrafficLightTone.green : TrafficLightTone.red,
          ),
        ),
        MagiqueTableColumn<SecurityAuditEntry>(
          id: 'action',
          label: sw ? 'TUKIO' : 'ACTION',
          sortable: true,
          comparator: (a, b) => a.action.compareTo(b.action),
          cellBuilder: (context, log) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                log.action,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: log.isSuccess ? AppColors.textPrimary : AppColors.dangerRed,
                ),
              ),
              Text(
                log.failureReason ?? log.resource,
                style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        MagiqueTableColumn<SecurityAuditEntry>(
          id: 'category',
          label: sw ? 'AINA' : 'TYPE',
          sortable: true,
          comparator: (a, b) => a.category.compareTo(b.category),
          cellBuilder: (context, log) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              log.category,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textMuted),
            ),
          ),
        ),
        MagiqueTableColumn<SecurityAuditEntry>(
          id: 'actor',
          label: sw ? 'MFANYAKAZI' : 'STAFF',
          sortable: true,
          comparator: (a, b) => a.actorName.compareTo(b.actorName),
          cellBuilder: (context, log) => Text(log.actorName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _buildBusinessBadge(EmployeeAccount emp, bool sw) {
    if (emp.scope == UserScope.global) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.primaryBlueTint,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          sw ? 'MAKAO MAKUU' : 'MAIN HQ',
          style: const TextStyle(
            color: AppColors.primaryBlue,
            fontWeight: FontWeight.w800,
            fontSize: 9.5,
          ),
        ),
      );
    }

    final name = emp.businessUnitName ?? 'Media';
    String shortTag = 'MEDIA';
    Color tagBg = const Color(0xFFEFF6FF);
    Color tagColor = const Color(0xFF1D4ED8);

    if (name.contains('Lounge')) {
      shortTag = 'LOUNGE';
      tagBg = const Color(0xFFFEF3C7);
      tagColor = const Color(0xFFB45309);
    } else if (name.contains('Events')) {
      shortTag = 'EVENTS';
      tagBg = const Color(0xFFF0FDF4);
      tagColor = const Color(0xFF15803D);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: tagBg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        shortTag,
        style: TextStyle(
          color: tagColor,
          fontWeight: FontWeight.w800,
          fontSize: 9.5,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status, bool sw) {
    if (status == 'PendingActivation') {
      return MagiqueStatusBadge.trafficLight(
        status: sw ? 'Inasubiri' : 'Waiting',
        tone: TrafficLightTone.amber,
      );
    }
    if (status == 'Locked') {
      return MagiqueStatusBadge.trafficLight(
        status: sw ? 'Imefungwa' : 'Locked',
        tone: TrafficLightTone.red,
      );
    }
    return MagiqueStatusBadge.trafficLight(
      status: sw ? 'Hai' : 'Active',
      tone: TrafficLightTone.green,
    );
  }

  void _showPermissionsMatrixDialog(BuildContext context, EmployeeAccount emp) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final sw = widget.state.isSwahili;
    final selectedCaps = Set<UserCapability>.from(emp.effectiveCapabilities);
    final entityPresets = _presetsForEmployee(emp);
    final selectedApiRoles = emp.allRoles.map(_resolveApiRole).toList();
    if (selectedApiRoles.isEmpty && entityPresets.isNotEmpty) {
      selectedApiRoles.add(entityPresets.first.apiRole);
    }
    bool showCustomMatrix = false;
    bool savingAccess = false;

    final isSystemAdmin = widget.state.currentPersona.isGroupOwner ||
        widget.state.currentPersona.hasCapability(UserCapability.modifyPermissions);

    const assetCaps = [
      UserCapability.viewAssets,
      UserCapability.createAssets,
      UserCapability.editAssets,
      UserCapability.deleteAssets,
      UserCapability.dispatchAssets,
      UserCapability.checkInAssets,
      UserCapability.sendToRepair,
      UserCapability.settleRepairPayment,
      UserCapability.printLabels,
      UserCapability.viewAssetFinancials,
    ];

    const execCaps = [
      UserCapability.viewExecutiveDashboard,
      UserCapability.switchCompanyView,
      UserCapability.registerNewCompany,
    ];

    const userCaps = [
      UserCapability.viewStaffList,
      UserCapability.provisionStaff,
      UserCapability.activateStaff,
      UserCapability.lockUnlockStaff,
      UserCapability.modifyPermissions,
      UserCapability.viewSecurityAuditLogs,
    ];

    const opsCaps = [
      UserCapability.accessBarInventory,
      UserCapability.accessInvoicing,
      UserCapability.modifyCompanySettings,
    ];

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Widget buildCapabilityGroup(String title, List<UserCapability> caps, IconData groupIcon) {
              final allSelected = caps.every(selectedCaps.contains);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          Icon(groupIcon, size: 16, color: AppColors.primaryBlue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () {
                              setDialogState(() {
                                if (allSelected) {
                                  selectedCaps.removeAll(caps);
                                } else {
                                  selectedCaps.addAll(caps);
                                }
                              });
                            },
                            child: Text(
                              allSelected ? (sw ? 'Ondoa Zote' : 'Clear') : (sw ? 'Chagua Zote' : 'All'),
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: AppColors.borderLight, height: 1),
                    Material(
                      color: Colors.transparent,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: caps.map((cap) {
                          final isChecked = selectedCaps.contains(cap);
                          return CheckboxListTile(
                            value: isChecked,
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: AppColors.primaryBlue,
                            title: Text(
                              s.capabilityLabel(cap),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: isChecked ? FontWeight.w700 : FontWeight.w500,
                                color: isChecked ? AppColors.textPrimary : AppColors.textSecondary,
                              ),
                            ),
                            onChanged: (val) {
                              setDialogState(() {
                                if (val == true) {
                                  selectedCaps.add(cap);
                                } else {
                                  selectedCaps.remove(cap);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              );
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlueTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.shield_rounded, color: AppColors.primaryBlue, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.permissionsForStaff(emp.name),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          emp.code,
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.normal),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: Responsive.dialogWidth(ctx, maxWidth: 540),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            sw ? 'Vyeo vya Kitengo (1 au zaidi)' : 'Entity Roles (tap 1 or more)',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                          ),
                          MagiqueStatusBadge.trafficLight(
                            status: sw
                                ? 'Vyeo ${selectedApiRoles.length} • Ruhusa ${selectedCaps.length}'
                                : '${selectedApiRoles.length} role(s) • ${selectedCaps.length} active',
                            tone: TrafficLightTone.green,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: entityPresets.map((preset) {
                          final isSelected = selectedApiRoles.contains(preset.apiRole);
                          return FilterChip(
                            selected: isSelected,
                            checkmarkColor: AppColors.primaryBlue,
                            avatar: Icon(
                              preset.icon,
                              size: 16,
                              color: isSelected ? AppColors.primaryBlue : AppColors.textSecondary,
                            ),
                            label: Text(
                              preset.label(sw),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? AppColors.primaryBlue : AppColors.textPrimary,
                              ),
                            ),
                            selectedColor: AppColors.primaryBlueTint,
                            backgroundColor: AppColors.subtleSurface,
                            side: BorderSide(color: isSelected ? AppColors.primaryBlue : AppColors.borderLight),
                            onSelected: (_) {
                              setDialogState(() {
                                if (isSelected) {
                                  if (selectedApiRoles.length > 1) {
                                    selectedApiRoles.remove(preset.apiRole);
                                  }
                                } else {
                                  selectedApiRoles.add(preset.apiRole);
                                }
                                selectedCaps.clear();
                                for (final api in selectedApiRoles) {
                                  final match = _rolePresets.where((r) => r.apiRole == api).firstOrNull;
                                  if (match != null) {
                                    selectedCaps.addAll(EmployeeAccount.defaultCapabilitiesForRole(match.roleTitle));
                                  }
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      if (isSystemAdmin) ...[
                        const SizedBox(height: 12),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            s.customAccess,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          value: showCustomMatrix,
                          onChanged: (v) => setDialogState(() => showCustomMatrix = v),
                        ),
                        if (showCustomMatrix) ...[
                          const SizedBox(height: 6),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: (MediaQuery.sizeOf(ctx).height * 0.45).clamp(200.0, 360.0),
                            ),
                            child: SingleChildScrollView(
                              child: Column(
                                children: [
                                  buildCapabilityGroup(s.groupAssetPermissions, assetCaps, Icons.inventory_2_outlined),
                                  buildCapabilityGroup(s.groupExecutivePermissions, execCaps, Icons.account_balance_outlined),
                                  buildCapabilityGroup(s.groupUserPermissions, userCaps, Icons.people_outline_rounded),
                                  buildCapabilityGroup(s.groupOpsPermissions, opsCaps, Icons.settings_suggest_outlined),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: savingAccess
                      ? null
                      : () {
                          setDialogState(() {
                            selectedApiRoles
                              ..clear()
                              ..addAll(emp.allRoles.map(_resolveApiRole));
                            selectedCaps
                              ..clear()
                              ..addAll(EmployeeAccount.defaultCapabilitiesForRole(emp.roleTitle));
                          });
                        },
                  child: Text(
                    sw ? 'Rejesha' : 'Reset',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: savingAccess ? null : () => Navigator.pop(ctx),
                  child: Text(s.cancelLabel),
                ),
                ElevatedButton.icon(
                  onPressed: savingAccess
                      ? null
                      : () async {
                          setDialogState(() => savingAccess = true);
                          widget.state.updateEmployeeCapabilities(emp.id, selectedCaps);
                          if (ApiService.hasActiveSession && selectedApiRoles.isNotEmpty) {
                            await ApiService.updateStaff(
                              userId: emp.id,
                              role: selectedApiRoles.first,
                              secondaryRoles: selectedApiRoles.skip(1).toList(),
                            );
                            await _syncLiveUsersFromApi();
                          }
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          if (!mounted) return;
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                sw
                                    ? 'Ruhusa za ${emp.name} zimehifadhiwa'
                                    : 'Access updated for ${emp.name}',
                              ),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                        },
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: Text(savingAccess ? '...' : s.btnSavePermissions),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showResetPinDialog(BuildContext context, EmployeeAccount emp) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final sw = widget.state.isSwahili;
    bool resetPassword = true;
    bool resetPin = true;
    String? err;
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(
            sw ? 'Weka Upya Nywila / PIN: ${emp.name}' : 'Reset Credentials: ${emp.name}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  sw
                      ? 'Mfumo utatengeneza kiotomatiki nywila mpya na/au PIN mpya ya namba 4 na kuzionyesha mara moja (kama wakati wa usajili).'
                      : 'The system will auto-generate a new initial Password and/or 4-Digit PIN and show them immediately (just like registration).',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.35),
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  value: resetPassword,
                  onChanged: saving ? null : (v) => setDlg(() => resetPassword = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(sw ? 'Weka Upya Nywila (Password)' : 'Reset Password', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                ),
                CheckboxListTile(
                  value: resetPin,
                  onChanged: saving ? null : (v) => setDlg(() => resetPin = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(sw ? 'Weka Upya PIN (Namba 4)' : 'Reset 4-Digit PIN', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: Text(s.cancelLabel),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!resetPassword && !resetPin) {
                        setDlg(() => err = sw ? 'Chagua angalau Nywila au PIN' : 'Select Password or PIN');
                        return;
                      }
                      setDlg(() {
                        saving = true;
                        err = null;
                      });
                      final navigator = Navigator.of(context);
                      if (ApiService.hasActiveSession) {
                        final res = await ApiService.adminResetStaffCredentials(
                          userId: emp.id,
                          resetPassword: resetPassword,
                          resetPin: resetPin,
                        );
                        if (!ctx.mounted) return;
                        if (res['success'] != true) {
                          setDlg(() {
                            saving = false;
                            err = (res['error'] ?? (sw ? 'Imeshindikana' : 'Failed')).toString();
                          });
                          return;
                        }
                        final data = res['data'] as Map<String, dynamic>?;
                        Navigator.pop(ctx);
                        await _syncLiveUsersFromApi();
                        if (navigator.mounted && data != null) {
                          await InitialCredentialsDialog.show(
                            navigator.context,
                            isSwahili: sw,
                            fullName: (data['fullName'] ?? emp.name).toString(),
                            employeeCode: (data['employeeCode'] ?? emp.code).toString(),
                            email: (data['email'] ?? emp.email ?? '').toString(),
                            initialPassword: data['initialPassword']?.toString(),
                            initialPin: data['initialPin']?.toString(),
                          );
                        }
                        return;
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
              child: Text(saving ? '...' : (sw ? 'Tengeneza & Weka Upya' : 'Generate & Reset')),
            ),
          ],
        ),
      ),
    );
  }

  void _showEmployeeDetailDrawer(BuildContext context, EmployeeAccount emp) {
    final sw = widget.state.isSwahili;
    final canManageAccess = widget.state.currentPersona.isGroupOwner ||
        widget.state.currentPersona.hasCapability(UserCapability.modifyPermissions);

    MagiqueDetailDrawer.show(
      context,
      title: emp.name,
      subtitle: '${emp.code} · ${emp.department}',
      icon: Icons.badge_outlined,
      iconColor: emp.status == 'PendingActivation'
          ? AppColors.warningAmber
          : (emp.status == 'Locked' ? AppColors.dangerRed : AppColors.successGreen),
      badge: _buildStatusBadge(emp.status, sw),
      body: Container(
        padding: AppSpacing.paddingBase,
        decoration: BoxDecoration(
          color: AppColors.subtleSurface,
          borderRadius: AppRadius.radiusMd,
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            _buildDrawerInfoRow(sw ? 'Vyeo' : 'Roles', _friendlyRolesSummary(emp, sw)),
            const Divider(height: 16),
            _buildDrawerInfoRow(sw ? 'Kampuni' : 'Company', emp.businessUnitName ?? (sw ? 'Makao Makuu' : 'Main HQ')),
            const Divider(height: 16),
            _buildDrawerInfoRow(sw ? 'Mahali' : 'Location', emp.officeLocation ?? (sw ? 'Makao Makuu' : 'Main HQ')),
            const Divider(height: 16),
            _buildDrawerInfoRow(sw ? 'Mwisho Kuingia' : 'Last Seen', emp.lastLogin),
            const Divider(height: 16),
            _buildDrawerInfoRow(sw ? 'Ruhusa' : 'Access', '${emp.effectiveCapabilities.length}'),
          ],
        ),
      ),
      footerActions: [
        if (emp.status == 'PendingActivation')
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showActivateDialog(context, emp);
            },
            icon: const Icon(Icons.check_circle_outline, size: 16),
            label: Text(sw ? 'Kubali' : 'Approve'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
            ),
          )
        else if (emp.status == 'Locked')
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showUnlockDialog(context, emp);
            },
            icon: const Icon(Icons.lock_open_rounded, size: 16),
            label: Text(sw ? 'Fungua' : 'Unlock'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.successGreen,
              foregroundColor: Colors.white,
            ),
          )
        else
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showLockDialog(context, emp);
            },
            icon: const Icon(Icons.lock_outline, size: 16, color: AppColors.warningAmber),
            label: Text(sw ? 'Funga' : 'Lock'),
          ),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(context);
            _showResetPinDialog(context, emp);
          },
          icon: const Icon(Icons.pin_outlined, size: 16),
          label: Text(sw ? 'Weka Upya Nywila / PIN' : 'Reset Password / PIN'),
        ),
        if (canManageAccess)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showEditStaffDialog(context, emp);
            },
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: Text(sw ? 'Hariri' : 'Edit'),
          ),
        if (canManageAccess)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showPermissionsMatrixDialog(context, emp);
            },
            icon: const Icon(Icons.shield_outlined, size: 16),
            label: Text(sw ? 'Ruhusa' : 'Access'),
          ),
      ],
    );
  }

  Widget _buildDrawerInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
        ),
      ],
    );
  }

  static const Map<String, List<String>> _fallbackDepartmentsByBusinessType = {
    'hospitality': ['Bar Dispensing', 'Floor Service', 'Hospitality Management', 'Main Store', 'Finance & Billing'],
    'events': ['Stage & Rigging', 'Sound & Lighting', 'Operations', 'Equipment Store', 'Finance & Billing'],
    'default': ['Production & Media', 'Operations', 'Equipment Store', 'Finance & Billing', 'Executive Governance'],
  };

  void _showActivateDialog(BuildContext context, EmployeeAccount emp) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final sw = widget.state.isSwahili;

    String selectedBusinessUnitId = widget.state.businessUnits.first.id;
    String selectedUserTypeKey = 'Employee';
    String? selectedRoleKey;
    String? selectedRoleDisplay;
    String autoCodePreview = 'EMP-1001';
    final String empEmail = (emp.email ?? '').trim();
    bool isLoadingOptions = ApiService.hasActiveSession;
    String? dialogError;

    List<Map<String, dynamic>> departments = [];
    List<Map<String, dynamic>> assignableRoles = [];
    List<Map<String, dynamic>> userTypes = [
      {'typeKey': 'Employee', 'displayName': 'Employee', 'prefix': 'EMP', 'nextCodePreview': 'EMP-1001'},
      {'typeKey': 'Contractor', 'displayName': 'Contractor', 'prefix': 'CON', 'nextCodePreview': 'CON-1001'},
      {'typeKey': 'ExternalAuditor', 'displayName': 'Auditor', 'prefix': 'EXT', 'nextCodePreview': 'EXT-1001'},
    ];

    void applyFallbackOptions(String buId) {
      final bu = widget.state.businessUnits.where((b) => b.id == buId).firstOrNull;
      final typeLower = (bu?.businessType ?? '').toLowerCase();
      final deptList = typeLower.contains('hospitality')
          ? _fallbackDepartmentsByBusinessType['hospitality']!
          : (typeLower.contains('event') || typeLower.contains('stage')
              ? _fallbackDepartmentsByBusinessType['events']!
              : _fallbackDepartmentsByBusinessType['default']!);

      departments = deptList.map((name) => {'id': '', 'name': name, 'code': name.substring(0, 3).toUpperCase()}).toList();

      assignableRoles = _roleDisplayToApiEnum.entries
          .map((e) => {'roleKey': e.value, 'displayName': e.key, 'defaultScope': 'BusinessUnit'})
          .toList();
      selectedRoleKey = assignableRoles.first['roleKey'].toString();
      selectedRoleDisplay = assignableRoles.first['displayName'].toString();
    }

    Future<void> loadCompanyOptions(String buId, StateSetter setDialogState) async {
      setDialogState(() {
        isLoadingOptions = true;
        dialogError = null;
      });

      final opts = ApiService.hasActiveSession ? await ApiService.fetchOnboardingOptions(buId) : null;
      if (opts != null) {
        final rawDepts = (opts['departments'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();
        final rawRoles = (opts['assignableRoles'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();
        final rawTypes = (opts['userTypes'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();

        setDialogState(() {
          departments = rawDepts;
          // Guard against empty assignableRoles so the Role dropdown is never blank
          assignableRoles = rawRoles.isNotEmpty
              ? rawRoles
              : _roleDisplayToApiEnum.entries
                  .map((e) => {'roleKey': e.value, 'displayName': e.key, 'defaultScope': 'BusinessUnit'})
                  .toList();
          if (rawTypes.isNotEmpty) {
            userTypes = rawTypes;
          }

          if (assignableRoles.isNotEmpty) {
            selectedRoleKey = assignableRoles.first['roleKey']?.toString();
            selectedRoleDisplay = assignableRoles.first['displayName']?.toString();
          } else {
            selectedRoleKey = null;
            selectedRoleDisplay = null;
          }

          final currentType = userTypes.where((t) => t['typeKey'] == selectedUserTypeKey).firstOrNull ?? userTypes.first;
          selectedUserTypeKey = currentType['typeKey'].toString();
          autoCodePreview = (currentType['nextCodePreview'] ?? 'EMP-1001').toString();
          isLoadingOptions = false;
        });
      } else {
        setDialogState(() {
          applyFallbackOptions(buId);
          isLoadingOptions = false;
        });
      }
    }

    /// Auto-derives the matching company department from the selected role so the admin
    /// doesn't have to pick a redundant Department field during approval.
    Map<String, String?> resolveDepartmentForRole(String? roleKey) {
      final r = (roleKey ?? '').toLowerCase();
      final keywords = (r.contains('bar') || r.contains('waiter'))
          ? const ['bar', 'hospitality', 'floor', 'service', 'operations']
          : (r.contains('account') || r.contains('audit'))
              ? const ['finance', 'account', 'audit', 'billing']
              : (r.contains('store') || r.contains('asset'))
                  ? const ['store', 'inventory', 'logistics', 'warehouse']
                  : (r.contains('director') || r.contains('admin') || r.contains('head'))
                      ? const ['management', 'executive', 'admin', 'operations']
                      : const ['operations', 'general'];

      for (final d in departments) {
        final name = (d['name'] ?? '').toString();
        final lower = name.toLowerCase();
        if (keywords.any((k) => lower.contains(k))) {
          final rawId = d['id']?.toString();
          return {'id': (rawId != null && rawId.isNotEmpty) ? rawId : null, 'name': name};
        }
      }
      if (departments.isNotEmpty) {
        final rawId = departments.first['id']?.toString();
        return {
          'id': (rawId != null && rawId.isNotEmpty) ? rawId : null,
          'name': departments.first['name'].toString(),
        };
      }
      return {
        'id': null,
        'name': (r.contains('bar') || r.contains('waiter'))
            ? 'Bar Operations'
            : (r.contains('account') ? 'Finance' : 'Operations'),
      };
    }

    bool isPosPinRole(String? roleKey) {
      final r = (roleKey ?? '').toLowerCase();
      return r.contains('waiter') ||
          r.contains('bartender') ||
          r.contains('baroperations') ||
          r.contains('mainstore');
    }

    bool didInitialLoad = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            if (!didInitialLoad) {
              didInitialLoad = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                loadCompanyOptions(selectedBusinessUnitId, setDialogState);
              });
            }

            final selectedBu = widget.state.businessUnits
                .where((b) => b.id == selectedBusinessUnitId)
                .firstOrNull;
            final currentRoleObj = assignableRoles
                .where((r) => r['roleKey'].toString() == selectedRoleKey)
                .firstOrNull;
            final roleIsGlobal = (currentRoleObj?['defaultScope']?.toString() ?? '') == 'Global';
            final roleUsesPosPin = isPosPinRole(selectedRoleKey);

            InputDecoration cleanFieldDecoration({String? hintText}) => InputDecoration(
                  isDense: true,
                  filled: true,
                  hintText: hintText,
                  fillColor: AppColors.subtleSurface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
                  ),
                );

            Widget fieldLabel(String text) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                );

            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          sw ? 'Kubali Ombi la Ufikiaji' : 'Approve Access Request',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryBlue,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          emp.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.3,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (empEmail.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(Icons.mail_outline_rounded, size: 14, color: AppColors.textMuted),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  empEmail,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),

                        fieldLabel(sw ? 'Kampuni' : 'Company'),
                        DropdownButtonFormField<String>(
                          key: ValueKey('bu_$selectedBusinessUnitId'),
                          initialValue: selectedBusinessUnitId,
                          isExpanded: true,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.textMuted),
                          decoration: cleanFieldDecoration(),
                          items: widget.state.businessUnits
                              .map((b) => DropdownMenuItem(
                                    value: b.id,
                                    child: Text(
                                      b.name,
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ))
                              .toList(),
                          onChanged: isLoadingOptions
                              ? null
                              : (val) {
                                  if (val != null && val != selectedBusinessUnitId) {
                                    selectedBusinessUnitId = val;
                                    loadCompanyOptions(val, setDialogState);
                                  }
                                },
                        ),
                        const SizedBox(height: 12),

                        if (isLoadingOptions)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                            ),
                          )
                        else ...[
                          fieldLabel(sw ? 'Cheo' : 'Role'),
                          DropdownButtonFormField<String>(
                            key: ValueKey('role_${selectedBusinessUnitId}_$selectedRoleKey'),
                            initialValue: assignableRoles.any((r) => r['roleKey'].toString() == selectedRoleKey)
                                ? selectedRoleKey
                                : null,
                            isExpanded: true,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.textMuted),
                            decoration: cleanFieldDecoration(
                              hintText: sw ? 'Chagua cheo...' : 'Select role...',
                            ),
                            items: assignableRoles
                                .map((r) => DropdownMenuItem(
                                      value: r['roleKey'].toString(),
                                      child: Text(
                                        _friendlyRoleLabel(r['displayName'].toString(), sw),
                                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                final roleObj = assignableRoles.where((r) => r['roleKey'].toString() == val).firstOrNull;
                                setDialogState(() {
                                  selectedRoleKey = val;
                                  selectedRoleDisplay = roleObj?['displayName']?.toString() ?? val;
                                  dialogError = null;
                                });
                              }
                            },
                          ),
                          if (selectedRoleKey != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlueTint.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.18)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    roleUsesPosPin ? Icons.point_of_sale_rounded : Icons.verified_user_outlined,
                                    size: 16,
                                    color: AppColors.primaryBlue,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      roleUsesPosPin
                                          ? (sw
                                              ? 'Ufikiaji wa POS (${selectedBu?.name ?? ''}) • PIN itatengenezwa na kubadilishwa akianza kuingia.'
                                              : 'POS access (${selectedBu?.name ?? ''}) • PIN is auto-generated and changed on first PIN login.')
                                          : roleIsGlobal
                                              ? (sw
                                                  ? 'Ufikiaji wa Kampuni Zote (Group) • Portal'
                                                  : 'All Companies (Group) access • Portal')
                                              : (sw
                                                  ? 'Ufikiaji wa Portal (${selectedBu?.name ?? ''}) • Idara itapangwa kiotomatiki.'
                                                  : 'Portal access (${selectedBu?.name ?? ''}) • Department auto-assigned from role.'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textPrimary,
                                        height: 1.35,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],

                        if (dialogError != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            dialogError!,
                            style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ],

                        const SizedBox(height: 20),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: Text(s.cancelLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: isLoadingOptions
                                  ? null
                                  : () async {
                                      if (selectedRoleKey == null) {
                                        setDialogState(() => dialogError = sw ? 'Chagua cheo kwanza' : 'Select a role first');
                                        return;
                                      }

                                      final resolvedDept = resolveDepartmentForRole(selectedRoleKey);
                                      final effectiveDeptName = resolvedDept['name'] ?? 'Operations';
                                      final effectiveDeptId = resolvedDept['id'];
                                      final roleObj = assignableRoles.where((r) => r['roleKey'].toString() == selectedRoleKey).firstOrNull;
                                      final scope = (roleObj?['defaultScope'] ?? 'BusinessUnit').toString();
                                      final effectiveUserType = selectedRoleKey == 'InventoryAuditor' ? 'ExternalAuditor' : 'Employee';

                                      Navigator.pop(ctx);

                                      final mintedCode = await MagiqueStepUpPinDialog.show<String>(
                                        context: context,
                                        title: sw ? 'Thibitisha Akaunti' : 'Approve Account',
                                        isSwahili: sw,
                                        accentColor: AppColors.primaryBlue,
                                        icon: Icons.verified_user_rounded,
                                        authorizerLabel: widget.state.currentPersona.name,
                                        summaryReceipt: {
                                          sw ? 'Mfanyakazi' : 'Staff': emp.name,
                                          if (empEmail.isNotEmpty) 'Email': empEmail,
                                          sw ? 'Kampuni' : 'Company': selectedBu?.name ?? selectedBusinessUnitId,
                                          sw ? 'Cheo' : 'Role': _friendlyRoleLabel(selectedRoleDisplay ?? selectedRoleKey!, sw),
                                        },
                                        onAuthorize: (pin) async {
                                          final result = await ApiService.activateUser(
                                            userId: emp.id,
                                            officialEmployeeCode: null,
                                            assignedRole: selectedRoleKey!,
                                            department: effectiveDeptName,
                                            departmentId: effectiveDeptId,
                                            businessUnitId: selectedBusinessUnitId,
                                            scope: scope,
                                            officeLocation: selectedBu?.officeLocation ?? emp.officeLocation ?? 'Masaki',
                                            adminPin: pin,
                                            userType: effectiveUserType,
                                          );

                                          if (result['success'] == true) {
                                            final data = result['data'] as Map<String, dynamic>?;
                                            final officialCode = (data?['employeeCode'] ?? autoCodePreview).toString();
                                            return StepUpAuthOutcome<String>(success: true, data: officialCode);
                                          }
                                          if (!ApiService.hasActiveSession) {
                                            return StepUpAuthOutcome<String>(success: true, data: autoCodePreview);
                                          }
                                          return StepUpAuthOutcome<String>(
                                            success: false,
                                            error: (result['error'] ?? s.pinInvalidMsg).toString(),
                                          );
                                        },
                                      );

                                      if (mintedCode != null && mounted) {
                                        widget.state.activateEmployee(
                                          emp.id,
                                          mintedCode,
                                          selectedRoleDisplay ?? selectedRoleKey!,
                                          selectedBusinessUnitId,
                                        );
                                        if (ApiService.hasActiveSession) {
                                          await _syncLiveUsersFromApi();
                                        } else {
                                          setState(() {});
                                        }
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(sw ? '${emp.name} amewashwa' : '${emp.name} approved'),
                                              backgroundColor: AppColors.successGreen,
                                            ),
                                          );
                                        }
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryBlue,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: Text(s.confirmLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showInitialCredentials(BuildContext context, EmployeeAccount emp) async {
    final sw = widget.state.isSwahili;
    final res = await ApiService.getInitialCredentials(userId: emp.id);
    if (!mounted || !context.mounted) return;
    if (res['success'] == true && res['data'] is Map<String, dynamic>) {
      final data = res['data'] as Map<String, dynamic>;
      await InitialCredentialsDialog.show(
        context,
        isSwahili: sw,
        fullName: (data['fullName'] ?? emp.name).toString(),
        employeeCode: (data['employeeCode'] ?? emp.code).toString(),
        email: (data['email'] ?? emp.email ?? '').toString(),
        initialPassword: data['initialPassword']?.toString(),
        initialPin: data['initialPin']?.toString(),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          (res['error'] ??
                  (sw
                      ? 'Nyaraka za mwanzo hazipatikani tena (tayari ameshaingia).'
                      : 'Initial credentials are no longer available.'))
              .toString(),
        ),
        backgroundColor: AppColors.warningAmber,
      ),
    );
    await _syncLiveUsersFromApi();
  }

  Future<void> _showUnlockDialog(BuildContext context, EmployeeAccount emp) async {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final unlocked = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: sw ? 'Fungua Akaunti' : 'Unlock Account',
      isSwahili: sw,
      accentColor: AppColors.successGreen,
      icon: Icons.lock_open_rounded,
      authorizerLabel: widget.state.currentPersona.name,
      summaryReceipt: {
        sw ? 'Mfanyakazi' : 'Staff': '${emp.name} (${emp.code})',
        sw ? 'Idara' : 'Team': emp.department,
      },
      onAuthorize: (pin) async {
        final result = await ApiService.unlockUser(
          userId: emp.id,
          adminPin: pin,
          reason: 'Admin unlock',
        );
        if (result['success'] == true || !ApiService.hasActiveSession) {
          return const StepUpAuthOutcome<bool>(success: true, data: true);
        }
        return StepUpAuthOutcome<bool>(
          success: false,
          error: (result['error'] ?? s.pinInvalidMsg).toString(),
        );
      },
    );

    if (unlocked == true && mounted) {
      widget.state.unlockEmployee(emp.id);
      if (ApiService.hasActiveSession) {
        await _syncLiveUsersFromApi();
      } else {
        setState(() {});
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(sw ? '${emp.name} amefunguliwa' : '${emp.name} unlocked'),
            backgroundColor: AppColors.successGreen,
          ),
        );
      }
    }
  }

  Future<void> _showLockDialog(BuildContext context, EmployeeAccount emp) async {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final locked = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: sw ? 'Funga Akaunti' : 'Lock Account',
      isSwahili: sw,
      accentColor: AppColors.dangerRed,
      icon: Icons.lock_outline_rounded,
      authorizerLabel: widget.state.currentPersona.name,
      summaryReceipt: {
        sw ? 'Mfanyakazi' : 'Staff': '${emp.name} (${emp.code})',
        sw ? 'Cheo' : 'Role': _friendlyRoleLabel(emp.roleTitle, sw),
      },
      onAuthorize: (pin) async {
        if (ApiService.hasActiveSession) {
          final result = await ApiService.lockUser(
            userId: emp.id,
            adminPin: pin,
          );
          if (result['success'] != true) {
            return StepUpAuthOutcome<bool>(
              success: false,
              error: (result['error'] ?? s.pinInvalidMsg).toString(),
            );
          }
        }
        return const StepUpAuthOutcome<bool>(success: true, data: true);
      },
    );

    if (locked == true && mounted) {
      widget.state.toggleEmployeeStatus(emp.id);
      if (ApiService.hasActiveSession) {
        await _syncLiveUsersFromApi();
      }
      if (mounted) setState(() {});
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(sw ? '${emp.name} amefungwa' : '${emp.name} locked'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
    }
  }

  Future<void> _showEditStaffDialog(BuildContext context, EmployeeAccount emp) async {
    final s = AppStrings.of(widget.state.currentLanguage);
    final sw = widget.state.isSwahili;
    final nameCtrl = TextEditingController(text: emp.name);
    final locationCtrl = TextEditingController(text: emp.officeLocation ?? '');
    final units = widget.state.businessUnits;
    final selectedUnitIds = <String>[
      if (emp.businessUnitId != null && emp.businessUnitId!.isNotEmpty) emp.businessUnitId!,
    ];
    if (selectedUnitIds.isEmpty && units.isNotEmpty) {
      selectedUnitIds.add(units.first.id);
    }
    var selectedScope = emp.scope;
    bool saving = false;
    String? err;

    int step = 0;
    await MagiqueFormPanel.show<void>(
      context: context,
      width: 520,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Hariri Mfanyakazi: ${emp.name}' : 'Edit Staff: ${emp.name}',
          subtitle: emp.email,
          icon: Icons.edit_rounded,
          steps: sw ? const ['Taarifa & Kampuni', 'Upeo & Tawi', 'Tayari'] : const ['Details & Units', 'Scope & Location', 'Done'],
          currentStep: step,
          errorMessage: err,
          isSubmitting: saving,
          submitLabel: s.saveLabel,
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            err = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() {
            err = null;
            step = i;
          }),
          onNext: () {
            if (nameCtrl.text.trim().length < 2) {
              setDlg(() => err = sw ? 'Weka jina kamili' : 'Enter full name');
              return;
            }
            setDlg(() {
              err = null;
              step = 1;
            });
          },
          onSubmit: () async {
            final cleanName = nameCtrl.text.trim();
            setDlg(() {
              saving = true;
              err = null;
            });
            if (ApiService.hasActiveSession) {
              final res = await ApiService.updateStaff(
                userId: emp.id,
                fullName: cleanName,
                businessUnitId: selectedUnitIds.isNotEmpty ? selectedUnitIds.first : null,
                additionalBusinessUnitIds: selectedUnitIds.skip(1).toList(),
                scope: selectedScope == UserScope.global ? 'Global' : 'BusinessUnit',
                officeLocation: locationCtrl.text.trim().isNotEmpty ? locationCtrl.text.trim() : null,
              );
              if (!ctx.mounted) return;
              if (res['success'] != true) {
                setDlg(() {
                  saving = false;
                  err = (res['error'] ?? (sw ? 'Imeshindikana' : 'Update failed')).toString();
                });
                return;
              }
              await _syncLiveUsersFromApi();
            }
            setDlg(() {
              saving = false;
              step = 2;
            });
            if (mounted) {
              setState(() {});
              ScaffoldMessenger.of(this.context).showSnackBar(
                SnackBar(
                  content: Text(sw ? 'Taarifa za $cleanName zimehifadhiwa' : 'Updated $cleanName'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Jina Kamili *' : 'Full Name *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (units.isNotEmpty) ...[
                      Text(
                        sw ? 'Vitengo / Kampuni (1 au zaidi)' : 'Business Units (1 or more)',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.subtleSurface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final bu in units)
                              CheckboxListTile(
                                value: selectedUnitIds.contains(bu.id),
                                dense: true,
                                controlAffinity: ListTileControlAffinity.leading,
                                title: Text(bu.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                onChanged: (checked) {
                                  setDlg(() {
                                    if (checked == true) {
                                      selectedUnitIds.add(bu.id);
                                    } else if (selectedUnitIds.length > 1) {
                                      selectedUnitIds.remove(bu.id);
                                    }
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<UserScope>(
                          initialValue: selectedScope,
                          decoration: InputDecoration(
                            labelText: sw ? 'Upeo wa Ruhusa' : 'Access Scope',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: UserScope.businessUnit,
                              child: Text(sw ? 'Kitengo Kimoja / Vilivyochaguliwa' : 'Business Unit'),
                            ),
                            DropdownMenuItem(
                              value: UserScope.global,
                              child: Text(sw ? 'Kundi Lote (Global)' : 'Global (All Entities)'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setDlg(() => selectedScope = v);
                          },
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: locationCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Mahali / Tawi' : 'Office / Location',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Taarifa Zimesasishwa!' : 'Staff Updated!',
                      summaryItems: [
                        MapEntry(sw ? 'Jina' : 'Name', nameCtrl.text.trim()),
                        MapEntry(sw ? 'Vitengo' : 'Units', '${selectedUnitIds.length}'),
                        MapEntry(
                          sw ? 'Upeo' : 'Scope',
                          selectedScope == UserScope.global ? 'Global' : 'Business Unit',
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}
