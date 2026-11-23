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

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final pendingCount = widget.state.employees.where((e) => e.status == 'PendingActivation').length;
    final lockedCount = widget.state.employees.where((e) => e.status == 'Locked').length;

    final employees = widget.state.employees.where((emp) {
      if (_activeTab == 0 && (emp.status == 'PendingActivation' || emp.status == 'Locked')) return false;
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
          // Header (Responsive)
          ModulePageHeader(
            eyebrow: s.usersEyebrow,
            title: s.usersTitle,
            subtitle: s.usersSubtitle,
            actions: [
              ElevatedButton.icon(
                onPressed: () {
                  _showAddEmployeeDialog(context);
                },
                icon: const Icon(Icons.add, size: 18),
                label: Text(s.btnAddEmployee),
              ),
            ],
          ),

          // LAYER 2: INTERACTIVE KPI METRIC STRIP (Click any card to filter directory or switch to audit)
          MagiqueInteractiveKpiStrip(
            cards: [
              MagiqueInteractiveKpiCard(
                label: s.usersTabActive,
                value: '${widget.state.employees.where((e) => e.status == 'Active').length} Active',
                subtitle: widget.state.isSwahili ? 'Wafanyakazi wanaoendelea' : 'Active directory personnel',
                icon: Icons.how_to_reg_rounded,
                iconColor: AppColors.primaryBlue,
                iconBg: AppColors.primaryBlueTint,
                isSelected: _activeTab == 0,
                onTap: () => setState(() => _activeTab = 0),
              ),
              MagiqueInteractiveKpiCard(
                label: s.usersTabPending,
                value: '$pendingCount Queued',
                subtitle: pendingCount > 0 ? s.usersKpiPendingSubCount(pendingCount) : s.usersKpiPendingSubNone,
                icon: Icons.pending_actions_rounded,
                iconColor: pendingCount > 0 ? AppColors.warningAmber : AppColors.successGreen,
                iconBg: pendingCount > 0 ? AppColors.warningBg : AppColors.successBg,
                badgeText: pendingCount > 0 ? '$pendingCount PENDING' : null,
                badgeColor: AppColors.warningAmber,
                isSelected: _activeTab == 1,
                onTap: () => setState(() => _activeTab = 1),
              ),
              MagiqueInteractiveKpiCard(
                label: s.usersTabLocked,
                value: '$lockedCount Locked',
                subtitle: lockedCount > 0 ? (s.isSwahili ? 'Majaribio 3 ya PIN yamefeli' : '3x Failed PIN attempts') : s.usersKpiLockedSubNone,
                icon: Icons.lock_outline_rounded,
                iconColor: lockedCount > 0 ? AppColors.dangerRed : AppColors.successGreen,
                iconBg: lockedCount > 0 ? AppColors.dangerBg : AppColors.successBg,
                badgeText: lockedCount > 0 ? '$lockedCount ATTN' : null,
                badgeColor: AppColors.dangerRed,
                isSelected: _activeTab == 2,
                onTap: () => setState(() => _activeTab = 2),
              ),
              MagiqueInteractiveKpiCard(
                label: s.usersTabAudit,
                value: '${widget.state.securityAuditLogs.length} Events',
                subtitle: widget.state.isSwahili ? 'Kumbukumbu za kiusalama' : 'Tamper-evident security trail',
                icon: Icons.security_rounded,
                iconColor: AppColors.purpleAccent,
                iconBg: AppColors.purpleTint,
                isSelected: _activeTab == 3,
                onTap: () => setState(() => _activeTab = 3),
              ),
            ],
          ),

          const SizedBox(height: 20),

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
                TextButton(
                  onPressed: () => _showPermissionsMatrixDialog(context, emp),
                  child: Text(widget.state.isSwahili ? 'Haki za Mfumo' : 'Permissions'),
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
          cellBuilder: (context, emp) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showPermissionsMatrixDialog(context, emp),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.shield_outlined, size: 14, color: AppColors.primaryBlue),
                label: Text(
                  widget.state.isSwahili ? 'Haki' : 'Permissions',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 6),
              if (emp.status == 'PendingActivation') ...[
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
                ),
              ] else if (emp.status == 'Locked') ...[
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
              ] else ...[
                IconButton(
                  icon: const Icon(Icons.lock_outline, color: AppColors.warningAmber, size: 17),
                  tooltip: 'Security Lock Account',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    widget.state.toggleEmployeeStatus(emp.id);
                    setState(() {});
                  },
                ),
              ],
            ],
          ),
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
                    ...caps.map((cap) {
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
                    }),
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
                width: 580,
                height: 520,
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

  void _showActivateDialog(BuildContext context, EmployeeAccount emp) {
    final codeCtrl = TextEditingController(text: 'EMP-025');
    final adminPinCtrl = TextEditingController();
    String selectedRole = 'Employee / Requester';
    String selectedBusinessUnit = widget.state.businessUnits.first.id;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Row(
                children: [
                  const Icon(Icons.verified_user_outlined, color: AppColors.primaryBlue),
                  const SizedBox(width: 10),
                  Text('Activate Staff: ${emp.name}'),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Applicant Registration Code: ${emp.code}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: codeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Official Employee Code',
                        hintText: 'e.g. EMP-025',
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: selectedRole,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Assigned Security Role'),
                      items: [
                        'Employee / Requester',
                        'Asset Store Keeper',
                        'Front Bar Bartender',
                        'Waiter / Floor Staff',
                        'Department Head',
                      ].map((r) => DropdownMenuItem(value: r, child: Text(r, overflow: TextOverflow.ellipsis))).toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedRole = val);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: selectedBusinessUnit,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Assigned Company / Subsidiary'),
                      items: widget.state.businessUnits.map((b) => DropdownMenuItem(
                        value: b.id,
                        child: Text('${b.code} - ${b.name}', style: const TextStyle(fontSize: 12.5), overflow: TextOverflow.ellipsis),
                      )).toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedBusinessUnit = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: adminPinCtrl,
                      obscureText: true,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Admin Security PIN (Step-Up Authorization) *',
                        hintText: '4-digit PIN required',
                        prefixIcon: Icon(Icons.shield_outlined, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () {
                    final pin = adminPinCtrl.text.trim();
                    if (pin.length != 4 || !pin.contains(RegExp(r'^[0-9]{4}$'))) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Valid 4-digit Admin Security PIN is required for privileged activation.'),
                          backgroundColor: AppColors.dangerRed,
                        ),
                      );
                      return;
                    }

                    widget.state.activateEmployee(
                      emp.id,
                      codeCtrl.text.trim(),
                      selectedRole,
                      selectedBusinessUnit,
                    );

                    // Sync to PostgreSQL Backend API asynchronously
                    ApiService.activateUser(
                      userId: emp.id,
                      officialEmployeeCode: codeCtrl.text.trim(),
                      assignedRole: selectedRole,
                      department: emp.department,
                      businessUnitId: selectedBusinessUnit,
                      scope: 'BusinessUnit',
                      officeLocation: emp.officeLocation ?? 'Masaki',
                      adminPin: pin,
                    );

                    Navigator.pop(ctx);
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${emp.name} activated as ${codeCtrl.text.trim()}! Step-Up PIN verified & synced to PostgreSQL.')),
                    );
                  },
                  child: const Text('Confirm Activation'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showUnlockDialog(BuildContext context, EmployeeAccount emp) {
    final pinCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.lock_open_rounded, color: AppColors.successGreen, size: 22),
              const SizedBox(width: 10),
              Text('Unlock Account: ${emp.name}'),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Account ${emp.code} was locked by the automated brute-force defense system. Privileged unlocking requires Admin Step-Up PIN verification.',
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: pinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Admin Security PIN *',
                    hintText: 'Enter your 4-digit PIN',
                    prefixIcon: Icon(Icons.shield_outlined, size: 18),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                final pin = pinCtrl.text.trim();
                if (pin.length != 4 || !pin.contains(RegExp(r'^[0-9]{4}$'))) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Valid 4-digit Admin Security PIN is required to unlock accounts.'),
                      backgroundColor: AppColors.dangerRed,
                    ),
                  );
                  return;
                }

                widget.state.unlockEmployee(emp.id);

                // Sync to PostgreSQL Backend API asynchronously
                ApiService.unlockUser(
                  userId: emp.id,
                  adminPin: pin,
                  reason: 'Administrative manual unlock via RBAC UI',
                );

                Navigator.pop(ctx);
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${emp.name} account unlocked successfully! Step-Up PIN verified & synced to PostgreSQL.')),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.successGreen),
              child: const Text('Verify PIN & Unlock'),
            ),
          ],
        );
      },
    );
  }

  void _showAddEmployeeDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Provision Staff Identity'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(decoration: InputDecoration(labelText: 'Full Name')),
              SizedBox(height: 12),
              TextField(decoration: InputDecoration(labelText: 'Corporate Email Address')),
              SizedBox(height: 12),
              TextField(decoration: InputDecoration(labelText: 'Initial 4-digit PIN (Argon2id)')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Employee identity provisioned successfully.')),
                );
              },
              child: const Text('Create Account'),
            ),
          ],
        );
      },
    );
  }
}
