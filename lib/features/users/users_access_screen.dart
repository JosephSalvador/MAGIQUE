import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/csv_export_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';
import '../../shared/design_system/magique_ui_components.dart';
import '../../shared/widgets/common_widgets.dart';

class UsersAccessScreen extends StatefulWidget {
  final AppState state;

  const UsersAccessScreen({super.key, required this.state});

  @override
  State<UsersAccessScreen> createState() => _UsersAccessScreenState();
}

class _UsersAccessScreenState extends State<UsersAccessScreen> {
  String _departmentFilter = 'All departments';
  final String _statusFilter = 'All statuses';
  String _businessFilter = 'All businesses';
  int _activeTab = 0; // 0: Active Directory, 1: Holding Queue, 2: Locked Accounts, 3: Security Audit Log
  bool _isSyncing = false;

  static const Map<String, String> _roleDisplayToApiEnum = {
    'Employee / Requester': 'EmployeeRequester',
    'Asset Store Keeper': 'AssetStoreKeeper',
    'Front Bar Bartender': 'FrontBarBartender',
    'Waiter / Floor Staff': 'WaiterFloorStaff',
    'Department Head': 'DepartmentHead',
    'Accountant / Billing': 'AccountantBilling',
    'Bar Operations Manager': 'BarOperationsManager',
    'Main Store Manager': 'MainStoreManager',
    'Inventory Auditor': 'InventoryAuditor',
    'System Administrator': 'SystemAdministrator',
  };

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
      if (target == 1 && !(persona.hasCapability(UserCapability.activateStaff) || persona.hasCapability(UserCapability.provisionStaff) || persona.isGroupOwner)) {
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

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);

    final employees = widget.state.employees.where((emp) {
      if (_activeTab == 0 && emp.status != 'Active') return false;
      if (_activeTab == 1 && emp.status != 'PendingActivation') return false;
      if (_activeTab == 2 && emp.status != 'Locked') return false;

      if (_departmentFilter != 'All departments' && emp.department != _departmentFilter) {
        return false;
      }
      if (_statusFilter != 'All statuses' && emp.status != _statusFilter) {
        return false;
      }
      if (_businessFilter != 'All businesses') {
        if (_businessFilter == 'Holding HQ' && emp.scope != UserScope.global) return false;
        if (_businessFilter != 'Holding HQ' && emp.businessUnitName != _businessFilter) return false;
      }
      return true;
    }).toList();

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Actions Toolbar
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (ApiService.hasActiveSession)
                  OutlinedButton.icon(
                    onPressed: _isSyncing ? null : _syncLiveUsersFromApi,
                    icon: _isSyncing
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Sync'),
                  ),
                if (widget.state.currentPersona.hasCapability(UserCapability.provisionStaff) || widget.state.currentPersona.isGroupOwner)
                  ElevatedButton.icon(
                    onPressed: () {
                      _showAddEmployeeDialog(context);
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(s.btnAddEmployee),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          if (_activeTab == 1) ...[
            // Security Policy Notice for Holding Queue
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_outlined, color: Color(0xFFB45309), size: 24),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Zero-Trust Staff Activation Gate Enforced',
                          style: TextStyle(
                            color: Color(0xFF92400E),
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Self-registered staff accounts strictly retain 0 module access and cannot perform any operational actions. An Administrator or Managing Director must verify their identity, assign their official Employee Code, Security Role, and Subsidiary Business Unit to activate them.',
                          style: TextStyle(
                            color: Color(0xFFB45309),
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_activeTab == 2) ...[
            // Brute Force Defense Notice for Locked Accounts
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.dangerBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.dangerRed.withOpacity(0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.gpp_bad_outlined, color: AppColors.dangerRed, size: 24),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Brute-Force & PIN Tamper Defense Active',
                          style: TextStyle(
                            color: AppColors.dangerRed,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'These employee accounts have been automatically locked due to 3 consecutive invalid Argon2id PIN entries at checkout or login. Unlocking requires verified administrative authorization.',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_activeTab == 3) ...[
            _buildAuditLogsView(),
          ] else ...[
            _buildEmployeeAccountsTableView(employees),
          ],
        ],
      ),
    );
  }

  Widget _buildEmployeeAccountsTableView(List<EmployeeAccount> employees) {
    return MagiqueDataTable<EmployeeAccount>(
      items: employees,
      itemId: (emp) => emp.id,
      title: _getTitleForActiveTab(_activeTab),
      subtitle: widget.state.isSwahili
          ? 'Kagua haki za wafanyakazi, kufunga au kuwasha akaunti'
          : 'Inspect employee credentials, manage granular permissions, and security status',
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: true,
      searchHint: widget.state.isSwahili ? 'Tafuta jina, namba ya mfanyakazi...' : 'Search name, employee code...',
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
                'All businesses',
                'Holding HQ',
                ...widget.state.businessUnits.map((b) => b.name),
              }.map((b) => DropdownMenuItem(value: b, child: Text(b, style: const TextStyle(fontSize: 12.5)))).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _businessFilter = val);
              },
            ),
            const SizedBox(width: 14),
            DropdownButton<String>(
              value: _departmentFilter,
              items: [
                'All departments',
                'Executive Governance',
                'Production & Media',
                'Operations',
                'Hospitality',
                'Bar Dispensing',
                'Finance',
              ].map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 12.5)))).toList(),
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
                      ? AppColors.warningBg
                      : (emp.status == 'Locked' ? AppColors.dangerBg : AppColors.primaryBlueTint),
                  child: Text(
                    emp.name.split(' ').map((e) => e[0]).take(2).join(),
                    style: TextStyle(
                      color: emp.status == 'PendingActivation'
                          ? AppColors.warningAmber
                          : (emp.status == 'Locked' ? AppColors.dangerRed : AppColors.primaryBlue),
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
                      Text('${emp.code} · ${emp.department}', style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                    ],
                  ),
                ),
                _buildStatusBadge(emp.status),
              ],
            ),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(emp.roleTitle, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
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
                        label: const Text('Activate', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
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
                        label: const Text('Unlock', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    OutlinedButton(
                      onPressed: () => _showPermissionsMatrixDialog(context, emp),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(widget.state.isSwahili ? 'Haki' : 'Permissions', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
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
          label: 'EMPLOYEE',
          sortable: true,
          comparator: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          cellBuilder: (context, emp) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: emp.status == 'PendingActivation'
                    ? AppColors.warningBg
                    : (emp.status == 'Locked' ? AppColors.dangerBg : AppColors.primaryBlueTint),
                child: Text(
                  emp.name.split(' ').map((e) => e[0]).take(2).join(),
                  style: TextStyle(
                    color: emp.status == 'PendingActivation'
                        ? AppColors.warningAmber
                        : (emp.status == 'Locked' ? AppColors.dangerRed : AppColors.primaryBlue),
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
                      _buildBusinessBadge(emp),
                    ],
                  ),
                  Text('${emp.code} · ${emp.officeLocation ?? "Group HQ"}', style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                ],
              ),
            ],
          ),
        ),
        MagiqueTableColumn<EmployeeAccount>(
          id: 'department',
          label: 'DEPARTMENT',
          sortable: true,
          comparator: (a, b) => a.department.compareTo(b.department),
          cellBuilder: (context, emp) => Text(emp.department, style: const TextStyle(fontSize: 12)),
        ),
        MagiqueTableColumn<EmployeeAccount>(
          id: 'role',
          label: 'ROLE & ACCESS',
          sortable: true,
          comparator: (a, b) => a.roleTitle.compareTo(b.roleTitle),
          cellBuilder: (context, emp) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(emp.roleTitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
              if (emp.customCapabilities.isNotEmpty)
                Text(
                  '${emp.effectiveCapabilities.length} ${widget.state.isSwahili ? "haki maalum" : "custom caps"}',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                ),
            ],
          ),
        ),
        MagiqueTableColumn<EmployeeAccount>(
          id: 'lastLogin',
          label: 'LAST LOGIN',
          sortable: true,
          comparator: (a, b) => a.lastLogin.compareTo(b.lastLogin),
          cellBuilder: (context, emp) => Text(
            emp.lastLogin,
            style: AppTypography.tabularStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
        ),
        MagiqueTableColumn<EmployeeAccount>(
          id: 'status',
          label: 'STATUS',
          sortable: true,
          comparator: (a, b) => a.status.compareTo(b.status),
          cellBuilder: (context, emp) => _buildStatusBadge(emp.status),
        ),
        MagiqueTableColumn<EmployeeAccount>(
          id: 'actions',
          label: 'ACTIONS',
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
                label: const Text('Activate', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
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
                label: const Text('Unlock', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              );
            }

            return MagiqueRowActionMenu<EmployeeAccount>(
              item: emp,
              primaryAction: primary,
              actions: [
                MagiqueRowAction<EmployeeAccount>(
                  label: widget.state.isSwahili ? 'Kagua Mfanyakazi' : 'Inspect Profile',
                  icon: Icons.person_search_outlined,
                  onTap: (item) => _showEmployeeDetailDrawer(context, item),
                ),
                MagiqueRowAction<EmployeeAccount>(
                  label: widget.state.isSwahili ? 'Haki za Mfumo' : 'Permissions Matrix',
                  icon: Icons.shield_outlined,
                  color: AppColors.primaryBlue,
                  onTap: (item) => _showPermissionsMatrixDialog(context, item),
                ),
                if (emp.status != 'PendingActivation')
                  MagiqueRowAction<EmployeeAccount>(
                    label: emp.status == 'Locked'
                        ? (widget.state.isSwahili ? 'Fungua Akaunti' : 'Unlock Account')
                        : (widget.state.isSwahili ? 'Funga Akaunti' : 'Lock Account'),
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

  Widget _buildAuditLogsView() {
    final logs = widget.state.securityAuditLogs;

    return MagiqueDataTable<SecurityAuditEntry>(
      items: logs,
      itemId: (log) => log.id,
      title: 'Tamper-Evident Security & Audit Trail',
      subtitle: 'Immutable chronicle of authentications, physical checkouts, and security policy events',
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: false,
      searchHint: 'Search action, actor, resource, IP...',
      searchMatcher: (log, q) {
        return log.action.toLowerCase().contains(q) ||
            log.actorName.toLowerCase().contains(q) ||
            log.actorEmployeeCode.toLowerCase().contains(q) ||
            log.resource.toLowerCase().contains(q) ||
            log.category.toLowerCase().contains(q) ||
            log.ipAddress.contains(q);
      },
      toolbarActions: [
        OutlinedButton.icon(
          onPressed: logs.isEmpty
              ? null
              : () {
                  final timestamp = DateTime.now().toIso8601String().split('T').first;
                  CsvExportService.downloadAuditLogsCsv(
                    logs,
                    'Magique_Security_Audit_Log_$timestamp.csv',
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Exported CSV Security Audit Ledger successfully!')),
                  );
                },
          icon: const Icon(Icons.download_rounded, size: 15),
          label: const Text('Export CSV', style: TextStyle(fontSize: 12)),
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
                StatusBadge(status: log.isSuccess ? 'Approved' : 'Rejected'),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${log.actorName} (${log.actorEmployeeCode}) · ${log.timestamp.toString().split(".")[0]}',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
            const SizedBox(height: 4),
            Text(
              log.failureReason ?? 'Target: ${log.resource} · ${log.businessUnitName}',
              style: TextStyle(color: log.isSuccess ? AppColors.textSecondary : AppColors.dangerRed, fontSize: 11.5),
            ),
          ],
        ),
      ),
      columns: [
        MagiqueTableColumn<SecurityAuditEntry>(
          id: 'time',
          label: 'TIMESTAMP',
          sortable: true,
          comparator: (a, b) => a.timestamp.compareTo(b.timestamp),
          cellBuilder: (context, log) => Text(
            '${log.timestamp.hour.toString().padLeft(2, "0")}:${log.timestamp.minute.toString().padLeft(2, "0")}:${log.timestamp.second.toString().padLeft(2, "0")}',
            style: AppTypography.tabularStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
          ),
        ),
        MagiqueTableColumn<SecurityAuditEntry>(
          id: 'status',
          label: 'RESULT',
          sortable: true,
          comparator: (a, b) => a.isSuccess ? 1 : -1,
          cellBuilder: (context, log) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: log.isSuccess ? AppColors.successBg : AppColors.dangerBg,
              borderRadius: AppRadius.radiusPill,
            ),
            child: Text(
              log.isSuccess ? 'SUCCESS' : 'DENIED',
              style: TextStyle(
                color: log.isSuccess ? AppColors.successGreen : AppColors.dangerRed,
                fontWeight: FontWeight.w800,
                fontSize: 10.5,
              ),
            ),
          ),
        ),
        MagiqueTableColumn<SecurityAuditEntry>(
          id: 'action',
          label: 'ACTION & TARGET',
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
                log.failureReason ?? '${log.resource} · ${log.businessUnitName}',
                style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        MagiqueTableColumn<SecurityAuditEntry>(
          id: 'category',
          label: 'CATEGORY',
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
          label: 'ACTOR & IP',
          sortable: true,
          comparator: (a, b) => a.actorName.compareTo(b.actorName),
          cellBuilder: (context, log) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(log.actorName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Text('IP: ${log.ipAddress}', style: AppTypography.tabularStyle(fontSize: 10, color: AppColors.textMuted)),
            ],
          ),
        ),
      ],
    );
  }

  String _getTitleForActiveTab(int tab) {
    switch (tab) {
      case 0:
        return 'Active Employee Directory';
      case 1:
        return 'Holding Queue (Awaiting Administrative Activation)';
      case 2:
        return 'Locked Accounts (3x Failed PIN Attempts)';
      default:
        return 'Identity Management';
    }
  }

  Widget _buildBusinessBadge(EmployeeAccount emp) {
    if (emp.scope == UserScope.global) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFF3E8FF),
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text(
          'HOLDING GLOBAL',
          style: TextStyle(
            color: Color(0xFF7E22CE),
            fontWeight: FontWeight.w800,
            fontSize: 9.5,
          ),
        ),
      );
    }

    final name = emp.businessUnitName ?? 'Media Studios';
    String shortTag = 'MQ-MEDIA';
    Color tagBg = const Color(0xFFEFF6FF);
    Color tagColor = const Color(0xFF1D4ED8);

    if (name.contains('Lounge')) {
      shortTag = 'MQ-LOUNGE';
      tagBg = const Color(0xFFFEF3C7);
      tagColor = const Color(0xFFB45309);
    } else if (name.contains('Events')) {
      shortTag = 'MQ-EVENTS';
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

  Widget _buildStatusBadge(String status) {
    if (status == 'PendingActivation') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Text(
          'Awaiting Activation (0 Modules)',
          style: TextStyle(
            color: Color(0xFFB45309),
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      );
    }
    if (status == 'Locked') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.dangerBg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Text(
          'Locked (3x Invalid PINs)',
          style: TextStyle(
            color: AppColors.dangerRed,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      );
    }
    return StatusBadge(status: status);
  }

  void _showPermissionsMatrixDialog(BuildContext context, EmployeeAccount emp) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final selectedCaps = Set<UserCapability>.from(emp.effectiveCapabilities);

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
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Icon(groupIcon, size: 17, color: AppColors.primaryBlue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: AppColors.textPrimary,
                                letterSpacing: 0.5,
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
                              allSelected
                                  ? (widget.state.isSwahili ? 'Ondoa Zote' : 'Untick All')
                                  : (widget.state.isSwahili ? 'Chagua Zote' : 'Select All'),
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
                            subtitle: Text(
                              cap.name,
                              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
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
                      color: AppColors.primaryBlue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.shield_rounded, color: AppColors.primaryBlue, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.permissionsForStaff(emp.name),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${emp.code} · ${emp.roleTitle} · ${emp.businessUnitName ?? "Holding"}',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.normal),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: Responsive.dialogWidth(ctx, maxWidth: 580),
                height: (MediaQuery.sizeOf(ctx).height * 0.65).clamp(280.0, 520.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.permissionModalSubtitle,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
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
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    // Reset to standard role defaults
                    setDialogState(() {
                      selectedCaps.clear();
                      selectedCaps.addAll(EmployeeAccount.defaultCapabilitiesForRole(emp.roleTitle));
                    });
                  },
                  child: Text(
                    widget.state.isSwahili ? 'Rejesha Haki za Awali' : 'Reset to Default',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(widget.state.isSwahili ? 'Ghairi' : 'Cancel'),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    widget.state.updateEmployeeCapabilities(emp.id, selectedCaps);
                    Navigator.pop(ctx);
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          widget.state.isSwahili
                              ? 'Haki za ${emp.name} zimehifadhiwa (${selectedCaps.length} zimeruhusiwa).'
                              : 'Permissions for ${emp.name} updated successfully (${selectedCaps.length} active).',
                        ),
                        backgroundColor: AppColors.successGreen,
                      ),
                    );
                  },
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: Text(s.btnSavePermissions),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showEmployeeDetailDrawer(BuildContext context, EmployeeAccount emp) {
    MagiqueDetailDrawer.show(
      context,
      title: emp.name,
      subtitle: '${emp.code} · ${emp.department}',
      icon: Icons.badge_outlined,
      iconColor: emp.status == 'PendingActivation'
          ? AppColors.warningAmber
          : (emp.status == 'Locked' ? AppColors.dangerRed : AppColors.primaryBlue),
      badge: _buildStatusBadge(emp.status),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section 1: Security Profile Summary
          Container(
            padding: AppSpacing.paddingBase,
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                _buildDrawerInfoRow('Role & Access Level', emp.roleTitle),
                const Divider(height: 16),
                _buildDrawerInfoRow('Subsidiary / Company', emp.businessUnitName ?? 'Holding HQ'),
                const Divider(height: 16),
                _buildDrawerInfoRow('Office Location', emp.officeLocation ?? 'Group HQ'),
                const Divider(height: 16),
                _buildDrawerInfoRow('Last Security Login', emp.lastLogin),
                const Divider(height: 16),
                _buildDrawerInfoRow('Effective Capabilities', '${emp.effectiveCapabilities.length} permissions active'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Section 2: Zero-Trust Notice
          if (emp.status == 'PendingActivation')
            Container(
              padding: AppSpacing.paddingMd,
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.warningAmber.withValues(alpha: 0.35)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined, color: AppColors.warningAmber, size: 18),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Zero-Trust Staff Activation Gate: This provisional registration cannot perform operational transactions until administrative activation is confirmed.',
                      style: TextStyle(fontSize: 12, height: 1.35, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),

          if (emp.status == 'Locked')
            Container(
              padding: AppSpacing.paddingMd,
              decoration: BoxDecoration(
                color: AppColors.dangerBg,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.35)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_rounded, color: AppColors.dangerRed, size: 18),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Account Locked: 3 consecutive invalid Argon2id PIN entries detected. Administrator must verify identity and provide Step-Up authorization to unlock.',
                      style: TextStyle(fontSize: 12, height: 1.35, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      footerActions: [
        if (emp.status == 'PendingActivation')
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showActivateDialog(context, emp);
            },
            icon: const Icon(Icons.check_circle_outline, size: 16),
            label: const Text('Activate Account'),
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
            label: const Text('Unlock Account'),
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
            label: const Text('Lock Account'),
          ),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(context);
            _showPermissionsMatrixDialog(context, emp);
          },
          icon: const Icon(Icons.shield_outlined, size: 16),
          label: const Text('Permissions Matrix'),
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
    String selectedBusinessUnitId = widget.state.businessUnits.first.id;
    String selectedUserTypeKey = 'Employee';
    String? selectedDepartmentId;
    String? selectedDepartmentName;
    String? selectedRoleKey;
    String? selectedRoleDisplay;
    String autoCodePreview = 'EMP-1001';
    bool isLoadingOptions = ApiService.hasActiveSession;
    String? dialogError;

    List<Map<String, dynamic>> departments = [];
    List<Map<String, dynamic>> assignableRoles = [];
    List<Map<String, dynamic>> userTypes = [
      {'typeKey': 'Employee', 'displayName': 'Permanent Employee', 'prefix': 'EMP', 'nextCodePreview': 'EMP-1001'},
      {'typeKey': 'Contractor', 'displayName': 'Contractor / Freelancer', 'prefix': 'CON', 'nextCodePreview': 'CON-1001'},
      {'typeKey': 'ExternalAuditor', 'displayName': 'External Auditor / Consultant', 'prefix': 'EXT', 'nextCodePreview': 'EXT-1001'},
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
      selectedDepartmentId = null;
      selectedDepartmentName = departments.first['name'].toString();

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
          assignableRoles = rawRoles;
          if (rawTypes.isNotEmpty) {
            userTypes = rawTypes;
          }

          if (departments.isNotEmpty) {
            selectedDepartmentId = departments.first['id']?.toString();
            selectedDepartmentName = departments.first['name']?.toString();
          } else {
            selectedDepartmentId = null;
            selectedDepartmentName = null;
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

            String shortTypeLabel(String typeKey) {
              switch (typeKey) {
                case 'Contractor':
                  return 'Contractor';
                case 'ExternalAuditor':
                  return 'Auditor';
                default:
                  return 'Employee';
              }
            }

            InputDecoration cleanFieldDecoration() => InputDecoration(
                  isDense: true,
                  filled: true,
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
                        // Minimal Header: Title + Quiet Code Pill
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                'Activate ${emp.name}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  letterSpacing: -0.3,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlueTint,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                autoCodePreview,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryBlue,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // Compact Segmented Account Type Selector
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: AppColors.subtleSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Row(
                            children: userTypes.map((t) {
                              final key = t['typeKey'].toString();
                              final isSelected = key == selectedUserTypeKey;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: isLoadingOptions
                                      ? null
                                      : () {
                                          setDialogState(() {
                                            selectedUserTypeKey = key;
                                            autoCodePreview = (t['nextCodePreview'] ?? 'EMP-1001').toString();
                                          });
                                        },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected ? Colors.white : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: isSelected
                                          ? [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.06),
                                                blurRadius: 4,
                                                offset: const Offset(0, 1),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      shortTypeLabel(key),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                        color: isSelected ? AppColors.textPrimary : AppColors.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 1. Company
                        fieldLabel('Company'),
                        DropdownButtonFormField<String>(
                          value: selectedBusinessUnitId,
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
                        const SizedBox(height: 14),

                        if (isLoadingOptions)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                            ),
                          )
                        else ...[
                          // 2. Department
                          fieldLabel('Department'),
                          DropdownButtonFormField<String>(
                            value: selectedDepartmentName,
                            isExpanded: true,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.textMuted),
                            decoration: cleanFieldDecoration(),
                            items: departments
                                .map((d) => DropdownMenuItem(
                                      value: d['name'].toString(),
                                      child: Text(
                                        d['name'].toString(),
                                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                final deptObj = departments.where((d) => d['name'].toString() == val).firstOrNull;
                                setDialogState(() {
                                  selectedDepartmentName = val;
                                  final rawId = deptObj?['id']?.toString();
                                  selectedDepartmentId = (rawId != null && rawId.isNotEmpty) ? rawId : null;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 14),

                          // 3. Role
                          fieldLabel('Role'),
                          DropdownButtonFormField<String>(
                            value: selectedRoleKey,
                            isExpanded: true,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.textMuted),
                            decoration: cleanFieldDecoration(),
                            items: assignableRoles
                                .map((r) => DropdownMenuItem(
                                      value: r['roleKey'].toString(),
                                      child: Text(
                                        r['displayName'].toString(),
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
                                });
                              }
                            },
                          ),
                        ],

                        if (dialogError != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            dialogError!,
                            style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ],

                        const SizedBox(height: 22),

                        // Clean Footer Actions
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.textSecondary,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                              child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: isLoadingOptions
                                  ? null
                                  : () async {
                                      if (selectedDepartmentName == null || selectedRoleKey == null) {
                                        setDialogState(() => dialogError = 'Please select a department and role.');
                                        return;
                                      }

                                      final roleObj = assignableRoles.where((r) => r['roleKey'].toString() == selectedRoleKey).firstOrNull;
                                      final scope = (roleObj?['defaultScope'] ?? 'BusinessUnit').toString();

                                      Navigator.pop(ctx);

                                      final mintedCode = await MagiqueStepUpPinDialog.show<String>(
                                        context: context,
                                        title: 'Confirm Activation',
                                        subtitle: 'Enter your PIN to sign and activate ${emp.name}',
                                        accentColor: AppColors.primaryBlue,
                                        icon: Icons.verified_user_rounded,
                                        authorizerLabel: widget.state.currentPersona.name,
                                        summaryReceipt: {
                                          'User': emp.name,
                                          'Official ID': autoCodePreview,
                                          'Company': selectedBu?.name ?? selectedBusinessUnitId,
                                          'Department': selectedDepartmentName!,
                                          'Role': selectedRoleDisplay ?? selectedRoleKey!,
                                        },
                                        onAuthorize: (pin) async {
                                          final result = await ApiService.activateUser(
                                            userId: emp.id,
                                            officialEmployeeCode: null,
                                            assignedRole: selectedRoleKey!,
                                            department: selectedDepartmentName!,
                                            departmentId: selectedDepartmentId,
                                            businessUnitId: selectedBusinessUnitId,
                                            scope: scope,
                                            officeLocation: selectedBu?.officeLocation ?? emp.officeLocation ?? 'Masaki',
                                            adminPin: pin,
                                            userType: selectedUserTypeKey,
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
                                            error: (result['error'] ?? 'Invalid Admin PIN or insufficient authority.').toString(),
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
                                              content: Text('${emp.name} activated as $mintedCode.'),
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
                                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Continue', style: TextStyle(fontWeight: FontWeight.w600)),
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

  Future<void> _showUnlockDialog(BuildContext context, EmployeeAccount emp) async {
    final unlocked = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: 'Confirm Account Unlock',
      subtitle: 'Step-Up Authorization · Brute-Force Lockout Override',
      accentColor: AppColors.successGreen,
      icon: Icons.lock_open_rounded,
      authorizerLabel: widget.state.currentPersona.name,
      summaryReceipt: {
        'Action': 'Unlock Security-Locked Account',
        'Employee': '${emp.name} (${emp.code})',
        'Department': emp.department,
        'Lock Reason': '3x Failed Security PIN Attempts',
      },
      onAuthorize: (pin) async {
        final result = await ApiService.unlockUser(
          userId: emp.id,
          adminPin: pin,
          reason: 'Administrative manual unlock via RBAC Step-Up signature',
        );
        if (result['success'] == true || !ApiService.hasActiveSession) {
          return const StepUpAuthOutcome<bool>(success: true, data: true);
        }
        return StepUpAuthOutcome<bool>(
          success: false,
          error: (result['error'] ?? 'Server rejected unlock request. Check your Admin PIN.').toString(),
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
            content: Text('${emp.name} unlocked! Digital signature verified & synced to PostgreSQL.'),
            backgroundColor: AppColors.successGreen,
          ),
        );
      }
    }
  }

  Future<void> _showLockDialog(BuildContext context, EmployeeAccount emp) async {
    final locked = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: 'Confirm Account Lockout',
      subtitle: 'Administrative Security Override · Revoke Active Sessions',
      accentColor: AppColors.dangerRed,
      icon: Icons.lock_outline_rounded,
      authorizerLabel: widget.state.currentPersona.name,
      summaryReceipt: {
        'Action': 'Administrative Lockout',
        'Employee': '${emp.name} (${emp.code})',
        'Department': emp.department,
        'Role': emp.roleTitle,
        'Security Impact': 'Revokes tokens & blocks login',
      },
      onAuthorize: (pin) async {
        if (ApiService.hasActiveSession) {
          final result = await ApiService.verifyPin(pin: pin);
          if (result['success'] != true) {
            return StepUpAuthOutcome<bool>(
              success: false,
              error: (result['error'] ?? result['message'] ?? 'Invalid Admin Security PIN. Lockout aborted.').toString(),
            );
          }
        }
        return const StepUpAuthOutcome<bool>(success: true, data: true);
      },
    );

    if (locked == true && mounted) {
      widget.state.toggleEmployeeStatus(emp.id);
      setState(() {});
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${emp.name} locked! Security event logged.'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
    }
  }

  void _showAddEmployeeDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    String selectedBusinessUnit = widget.state.businessUnits.first.id;

    List<String> getDepartmentsForUnit(String buId) {
      final bu = widget.state.businessUnits.where((b) => b.id == buId).firstOrNull;
      if (bu != null && bu.departments.isNotEmpty) {
        return bu.departments;
      }
      final typeLower = (bu?.businessType ?? '').toLowerCase();
      if (typeLower.contains('hospitality') || (bu?.code.contains('LOUNGE') ?? false)) {
        return _fallbackDepartmentsByBusinessType['hospitality']!;
      } else if (typeLower.contains('event') || (bu?.code.contains('EVENTS') ?? false)) {
        return _fallbackDepartmentsByBusinessType['events']!;
      } else {
        return _fallbackDepartmentsByBusinessType['default']!;
      }
    }

    String selectedDepartment = getDepartmentsForUnit(selectedBusinessUnit).first;
    bool isSubmitting = false;
    String? dialogError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final availableDepartments = getDepartmentsForUnit(selectedBusinessUnit);
            if (!availableDepartments.contains(selectedDepartment)) {
              selectedDepartment = availableDepartments.first;
            }

            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header: Clean title + subtle subtitle
                      const Text(
                        'Invite Staff Member',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Fast passwordless onboarding via Google SSO & Workstation PIN.',
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 20),

                      // 1. Company / Subsidiary (Top Hierarchy)
                      DropdownButtonFormField<String>(
                        value: selectedBusinessUnit,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Subsidiary / Ministry *',
                          prefixIcon: const Icon(Icons.business_rounded, size: 18),
                          filled: true,
                          fillColor: AppColors.subtleSurface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        items: widget.state.businessUnits
                            .map((b) => DropdownMenuItem(
                                  value: b.id,
                                  child: Text('${b.code} - ${b.name}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                ))
                            .toList(),
                        onChanged: isSubmitting
                            ? null
                            : (val) {
                                if (val != null) {
                                  setDialogState(() {
                                    selectedBusinessUnit = val;
                                    selectedDepartment = getDepartmentsForUnit(val).first;
                                  });
                                }
                              },
                      ),
                      const SizedBox(height: 12),

                      // 2. Department Dropdown (Dynamically populated based on selected Subsidiary)
                      DropdownButtonFormField<String>(
                        value: selectedDepartment,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Assigned Department *',
                          prefixIcon: const Icon(Icons.work_outline_rounded, size: 18),
                          filled: true,
                          fillColor: AppColors.subtleSurface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        items: availableDepartments
                            .map((d) => DropdownMenuItem(
                                  value: d,
                                  child: Text(d, style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: isSubmitting
                            ? null
                            : (val) {
                                if (val != null) setDialogState(() => selectedDepartment = val);
                              },
                      ),
                      const SizedBox(height: 12),

                      // 3. Full Name
                      TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          labelText: 'Full Name *',
                          hintText: 'e.g. Kelvin Lema',
                          prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
                          filled: true,
                          fillColor: AppColors.subtleSurface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 4. Google Email
                      TextField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Google Email Address *',
                          hintText: 'e.g. kelvin@gmail.com',
                          prefixIcon: const Icon(Icons.alternate_email_rounded, size: 18),
                          filled: true,
                          fillColor: AppColors.subtleSurface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Subtle hint badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.12)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.bolt_rounded, size: 16, color: AppColors.primaryBlue),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'No passwords needed. User logs in instantly via Google and sets a 4-digit PIN.',
                                style: TextStyle(fontSize: 11, color: AppColors.primaryBlue, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (dialogError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          dialogError!,
                          style: const TextStyle(
                            color: AppColors.dangerRed,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Actions
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.textSecondary,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            ),
                            child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final fullName = nameCtrl.text.trim();
                                    final email = emailCtrl.text.trim();
                                    final dept = selectedDepartment.trim();

                                    if (fullName.isEmpty || !email.contains('@') || dept.isEmpty) {
                                      setDialogState(() => dialogError = 'Full name, valid email address, and department are required.');
                                      return;
                                    }

                                    setDialogState(() {
                                      isSubmitting = true;
                                      dialogError = null;
                                    });

                                    final bu = widget.state.businessUnits
                                        .where((b) => b.id == selectedBusinessUnit)
                                        .firstOrNull;

                                    Map<String, dynamic> result;
                                    if (ApiService.hasActiveSession) {
                                      result = await ApiService.inviteStaff(
                                        fullName: fullName,
                                        email: email,
                                        department: dept,
                                        businessUnitId: selectedBusinessUnit,
                                        role: 'EmployeeRequester',
                                      );
                                    } else {
                                      final fallbackCode = 'EMP-${1000 + widget.state.employees.length}';
                                      result = {
                                        'success': true,
                                        'data': {
                                          'id': DateTime.now().millisecondsSinceEpoch.toString(),
                                          'employeeCode': fallbackCode,
                                          'fullName': fullName,
                                          'department': dept,
                                        }
                                      };
                                    }

                                    if (!ctx.mounted) return;

                                    if (result['success'] == true) {
                                      final data = result['data'] as Map<String, dynamic>?;
                                      final userId = (data?['id'] ?? data?['userId'] ?? DateTime.now().millisecondsSinceEpoch).toString();
                                      final officialCode = (data?['employeeCode'] ?? 'EMP-${1000 + widget.state.employees.length}').toString();

                                      final existingIdx = widget.state.employees.indexWhere((e) => e.email?.toLowerCase() == email.toLowerCase() || e.id == userId);
                                      final newAcc = EmployeeAccount(
                                        id: userId,
                                        code: officialCode,
                                        name: fullName,
                                        email: email,
                                        roleTitle: 'Employee / Requester',
                                        department: dept,
                                        lastLogin: 'Never (Directly Invited)',
                                        status: 'Active',
                                        accountStatus: AccountStatus.active,
                                        scope: UserScope.businessUnit,
                                        businessUnitId: selectedBusinessUnit,
                                        businessUnitName: bu?.name,
                                        officeLocation: bu?.officeLocation ?? 'Masaki Creative Hub',
                                      );

                                      if (existingIdx >= 0) {
                                        widget.state.employees[existingIdx] = newAcc;
                                      } else {
                                        widget.state.employees.add(newAcc);
                                      }

                                      Navigator.pop(ctx);

                                      if (ApiService.hasActiveSession) {
                                        await _syncLiveUsersFromApi();
                                      } else {
                                        setState(() {});
                                      }

                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('$fullName ($officialCode) is now active & ready for Google SSO!'),
                                            backgroundColor: AppColors.successGreen,
                                          ),
                                        );
                                      }
                                    } else {
                                      setDialogState(() {
                                        isSubmitting = false;
                                        dialogError = (result['error'] ?? 'Failed to invite staff.').toString();
                                      });
                                    }
                                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Send Invitation', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
          },
        );
      },
    );
  }
}
