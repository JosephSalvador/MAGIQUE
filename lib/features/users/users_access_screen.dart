import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

class UsersAccessScreen extends StatefulWidget {
  final AppState state;

  const UsersAccessScreen({super.key, required this.state});

  @override
  State<UsersAccessScreen> createState() => _UsersAccessScreenState();
}

class _UsersAccessScreenState extends State<UsersAccessScreen> {
  String _departmentFilter = 'All departments';
  String _statusFilter = 'All statuses';
  String _businessFilter = 'All businesses';
  int _activeTab = 0; // 0: Active Directory, 1: Holding Queue (Pending Activation)

  @override
  Widget build(BuildContext context) {
    final pendingCount = widget.state.employees.where((e) => e.status == 'PendingActivation').length;

    final employees = widget.state.employees.where((emp) {
      if (_activeTab == 0 && emp.status == 'PendingActivation') return false;
      if (_activeTab == 1 && emp.status != 'PendingActivation') return false;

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
          // Header
          ModulePageHeader(
            eyebrow: 'ENTERPRISE RBAC & IAM',
            title: 'Users, Companies & Identity Governance',
            subtitle: 'Multi-business scoping, staff self-registration holding queue, and Argon2id PIN lifecycle',
            trailing: ElevatedButton.icon(
              onPressed: () {
                _showAddEmployeeDialog(context);
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Provision Employee'),
            ),
          ),

          // Top KPIs
          ResponsiveGrid(
            desktopColumns: 4,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: 16,
            runSpacing: 16,
            children: [
              KpiMetricCard(
                icon: Icons.business_rounded,
                iconColor: AppColors.primaryBlue,
                iconBg: AppColors.primaryBlueTint,
                label: 'Holding Companies',
                value: '${widget.state.businessUnits.length}',
                subtitle: 'Media, Lounge & Events',
              ),
              KpiMetricCard(
                icon: Icons.how_to_reg_rounded,
                iconColor: pendingCount > 0 ? AppColors.warningAmber : AppColors.successGreen,
                iconBg: pendingCount > 0 ? AppColors.warningBg : AppColors.successBg,
                label: 'Pending Activations',
                value: '$pendingCount',
                subtitle: pendingCount > 0 ? 'Holding queue: 0 modules' : 'All staff active',
                subtitleColor: pendingCount > 0 ? AppColors.warningAmber : AppColors.successGreen,
              ),
              KpiMetricCard(
                icon: Icons.pin_outlined,
                iconColor: AppColors.primaryBlue,
                iconBg: AppColors.primaryBlueTint,
                label: 'Argon2id PINs',
                value: '${widget.state.employees.where((e) => e.status == 'Active').length}',
                subtitle: 'Digital Handshake ready',
              ),
              KpiMetricCard(
                icon: Icons.lock_outline_rounded,
                iconColor: AppColors.dangerRed,
                iconBg: AppColors.dangerBg,
                label: 'Locked Accounts',
                value: '${widget.state.employees.where((e) => e.status == 'Locked').length}',
                subtitle: '3x Failed PIN attempts',
                subtitleColor: AppColors.dangerRed,
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Sub-Navigation Tabs: Directory vs Holding Queue
          ModuleScreensBar(
            screens: [
              'Active Directory (${widget.state.employees.where((e) => e.status != 'PendingActivation').length})',
              'Pending Activations Queue ($pendingCount)',
            ],
            selectedIndex: _activeTab,
            onSelected: (idx) => setState(() => _activeTab = idx),
          ),

          const SizedBox(height: 16),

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

          // Employees Directory Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _activeTab == 0 ? 'Staff Identities & Multi-Business Scoping' : 'Holding Queue (Awaiting Activation)',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Wrap(
                        spacing: 10,
                        children: [
                          DropdownButton<String>(
                            value: _businessFilter,
                            items: [
                              'All businesses',
                              'Holding HQ',
                              'Magique Media & Film Studios Ltd',
                              'Magique Luxury Lounge Ltd',
                              'Magique Events & Sound Ltd',
                            ].map((b) => DropdownMenuItem(value: b, child: Text(b, style: const TextStyle(fontSize: 12.5)))).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _businessFilter = val);
                            },
                          ),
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
                    ],
                  ),
                  const SizedBox(height: 18),

                  if (employees.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Text(
                          'No records match the active filter criteria.',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                        ),
                      ),
                    ),

                  // Table of Employees
                  for (final emp in employees) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: emp.status == 'PendingActivation'
                                ? AppColors.warningBg
                                : AppColors.primaryBlueTint,
                            child: Text(
                              emp.name.split(' ').map((e) => e[0]).take(2).join(),
                              style: TextStyle(
                                color: emp.status == 'PendingActivation'
                                    ? AppColors.warningAmber
                                    : AppColors.primaryBlue,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      emp.name,
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                    ),
                                    const SizedBox(width: 8),
                                    _buildBusinessBadge(emp),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${emp.code} · ${emp.department} · ${emp.officeLocation ?? "Group HQ"}',
                                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              emp.roleTitle,
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              emp.lastLogin,
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                            ),
                          ),
                          _buildStatusBadge(emp.status),
                          const SizedBox(width: 12),

                          if (emp.status == 'PendingActivation') ...[
                            ElevatedButton.icon(
                              onPressed: () => _showActivateDialog(context, emp),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryBlue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              icon: const Icon(Icons.check_circle_outline, size: 16),
                              label: const Text('Activate Staff'),
                            ),
                          ] else ...[
                            IconButton(
                              icon: Icon(
                                emp.status == 'Active' ? Icons.lock_outline : Icons.lock_open,
                                color: emp.status == 'Active' ? AppColors.warningAmber : AppColors.successGreen,
                                size: 18,
                              ),
                              tooltip: emp.status == 'Active' ? 'Lock Account' : 'Unlock Account',
                              onPressed: () {
                                if (emp.status == 'Locked') {
                                  widget.state.unlockEmployee(emp.id);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('${emp.name} account unlocked successfully.')),
                                  );
                                } else {
                                  widget.state.toggleEmployeeStatus(emp.id);
                                }
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Divider(color: AppColors.borderLight, height: 1),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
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
    return StatusBadge(status: status);
  }

  void _showActivateDialog(BuildContext context, EmployeeAccount emp) {
    final codeCtrl = TextEditingController(text: 'EMP-025');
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
                      decoration: const InputDecoration(labelText: 'Assigned Security Role'),
                      items: [
                        'Employee / Requester',
                        'Asset Store Keeper',
                        'Front Bar Bartender',
                        'Waiter / Floor Staff',
                        'Department Head',
                      ].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedRole = val);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: selectedBusinessUnit,
                      decoration: const InputDecoration(labelText: 'Assigned Company / Subsidiary'),
                      items: widget.state.businessUnits.map((b) => DropdownMenuItem(
                        value: b.id,
                        child: Text('${b.code} - ${b.name}', style: const TextStyle(fontSize: 12.5)),
                      )).toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedBusinessUnit = val);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () {
                    widget.state.activateEmployee(
                      emp.id,
                      codeCtrl.text.trim(),
                      selectedRole,
                      selectedBusinessUnit,
                    );
                    Navigator.pop(ctx);
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${emp.name} successfully activated as ${codeCtrl.text.trim()}! Access granted.')),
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
