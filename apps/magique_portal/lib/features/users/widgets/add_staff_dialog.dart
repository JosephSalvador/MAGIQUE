import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/magique_ui.dart';

class _RolePreset {
  final String apiRole;
  final String roleTitle;
  final String labelEn;
  final String labelSw;
  final IconData icon;
  final String defaultDept;
  final String entityType; // 'hospitality' | 'operations' | 'shared'

  const _RolePreset({
    required this.apiRole,
    required this.roleTitle,
    required this.labelEn,
    required this.labelSw,
    required this.icon,
    required this.defaultDept,
    required this.entityType,
  });

  String label(bool sw) => sw ? labelSw : labelEn;
}

/// Fast Staff Provisioning Dialog with 1-tap Role Preset Chips, 4-digit PIN,
/// and optional System-Admin-only Custom Access matrix.
class AddStaffDialog extends StatefulWidget {
  final AppState state;
  final Future<void> Function() onStaffAdded;

  const AddStaffDialog({
    super.key,
    required this.state,
    required this.onStaffAdded,
  });

  static Future<void> show(
    BuildContext context, {
    required AppState state,
    required Future<void> Function() onStaffAdded,
  }) {
    return MagiqueFormPanel.show<void>(
      context: context,
      width: 560,
      barrierDismissible: false,
      builder: (_) => AddStaffDialog(state: state, onStaffAdded: onStaffAdded),
    );
  }

  @override
  State<AddStaffDialog> createState() => _AddStaffDialogState();
}

class _AddStaffDialogState extends State<AddStaffDialog> {
  int _step = 0;
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  String _createdCode = '';
  String? _createdPassword;
  String? _createdPin;

  final List<String> _selectedBusinessUnitIds = [];
  String _selectedDepartment = 'Bar Dispensing';
  final List<String> _selectedRoleApis = ['FrontBarBartender'];
  Set<UserCapability> _selectedCapabilities = {};
  bool _showCustomAccess = false;
  bool _isSubmitting = false;
  String? _error;

  static const List<_RolePreset> _rolePresets = [
    _RolePreset(
      apiRole: 'FrontBarBartender',
      roleTitle: 'Front Bar Bartender',
      labelEn: 'Bartender',
      labelSw: 'Mhudumu Baa',
      icon: Icons.local_bar_rounded,
      defaultDept: 'Bar Dispensing',
      entityType: 'hospitality',
    ),
    _RolePreset(
      apiRole: 'WaiterFloorStaff',
      roleTitle: 'Waiter / Floor Staff',
      labelEn: 'Waiter',
      labelSw: 'Mhudumu',
      icon: Icons.room_service_rounded,
      defaultDept: 'Floor Service',
      entityType: 'hospitality',
    ),
    _RolePreset(
      apiRole: 'BarCashier',
      roleTitle: 'Bar Cashier',
      labelEn: 'Cashier',
      labelSw: 'Keshia',
      icon: Icons.payments_outlined,
      defaultDept: 'Cashier',
      entityType: 'hospitality',
    ),
    _RolePreset(
      apiRole: 'KitchenChef',
      roleTitle: 'Kitchen Chef / Jikoni',
      labelEn: 'Cooker / Jikoni',
      labelSw: 'Mpishi / Jikoni',
      icon: Icons.soup_kitchen_outlined,
      defaultDept: 'Kitchen',
      entityType: 'hospitality',
    ),
    _RolePreset(
      apiRole: 'BarSupervisor',
      roleTitle: 'Bar Supervisor',
      labelEn: 'Supervisor',
      labelSw: 'Msimamizi',
      icon: Icons.verified_user_outlined,
      defaultDept: 'Bar Floor',
      entityType: 'hospitality',
    ),
    _RolePreset(
      apiRole: 'BarOperationsManager',
      roleTitle: 'Bar Operations Manager',
      labelEn: 'Manager',
      labelSw: 'Meneja Baa',
      icon: Icons.manage_accounts_rounded,
      defaultDept: 'Hospitality Management',
      entityType: 'hospitality',
    ),
    _RolePreset(
      apiRole: 'AssetStoreKeeper',
      roleTitle: 'Asset Store Keeper',
      labelEn: 'Storekeeper',
      labelSw: 'Mtunza Stoo',
      icon: Icons.inventory_2_rounded,
      defaultDept: 'Main Store',
      entityType: 'operations',
    ),
    _RolePreset(
      apiRole: 'MainStoreManager',
      roleTitle: 'Main Store Manager',
      labelEn: 'Store Lead',
      labelSw: 'Mkuu Stoo',
      icon: Icons.warehouse_rounded,
      defaultDept: 'Main Store',
      entityType: 'shared',
    ),
    _RolePreset(
      apiRole: 'AccountantBilling',
      roleTitle: 'Accountant / Billing',
      labelEn: 'Accountant',
      labelSw: 'Mhasibu',
      icon: Icons.receipt_long_rounded,
      defaultDept: 'Finance & Billing',
      entityType: 'shared',
    ),
    _RolePreset(
      apiRole: 'InventoryAuditor',
      roleTitle: 'Inventory Auditor',
      labelEn: 'Auditor',
      labelSw: 'Mkaguzi',
      icon: Icons.fact_check_rounded,
      defaultDept: 'Operations',
      entityType: 'shared',
    ),
    _RolePreset(
      apiRole: 'EmployeeRequester',
      roleTitle: 'Employee / Requester',
      labelEn: 'Staff',
      labelSw: 'Mfanyakazi',
      icon: Icons.person_rounded,
      defaultDept: 'Operations',
      entityType: 'operations',
    ),
  ];

  @override
  void initState() {
    super.initState();
    final units = widget.state.businessUnits;
    if (units.isNotEmpty) {
      final initialId = widget.state.selectedBusinessUnitId ?? units.first.id;
      _selectedBusinessUnitIds.add(initialId);
    }
    _syncRolesWithSelectedUnits();
  }

  bool _isHospitalityUnit(BusinessUnit bu) {
    final text = '${bu.name} ${bu.businessType}'.toLowerCase();
    return text.contains('hospitality') ||
        text.contains('beverage') ||
        text.contains('lounge') ||
        text.contains('bar') ||
        text.contains('hotel') ||
        text.contains('restaurant');
  }

  List<_RolePreset> _visibleRolesForSelectedUnits() {
    return _rolePresets;
  }

  void _syncRolesWithSelectedUnits() {
    final visible = _visibleRolesForSelectedUnits();
    final validApis = visible.map((r) => r.apiRole).toSet();
    _selectedRoleApis.removeWhere((api) => !validApis.contains(api));
    if (_selectedRoleApis.isEmpty && visible.isNotEmpty) {
      _selectedRoleApis.add(visible.first.apiRole);
    }
    final primary = visible.where((r) => r.apiRole == _selectedRoleApis.first).firstOrNull ?? visible.first;
    _applyPreset(primary);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  void _generatePin() {
    final pin = (1000 + (_nameCtrl.text.length * 137 + _emailCtrl.text.length * 31) % 9000).toString();
    setState(() {
      _pinCtrl.text = pin;
      _createdPin = pin;
    });
  }

  void _applyPreset(_RolePreset preset) {
    final depts = _departmentsForSelectedUnits();
    final matchedDept = depts.where((d) => d.toLowerCase().contains(preset.defaultDept.split(' ').first.toLowerCase())).firstOrNull;
    if (matchedDept != null) {
      _selectedDepartment = matchedDept;
    } else if (!depts.contains(_selectedDepartment) && depts.isNotEmpty) {
      _selectedDepartment = depts.first;
    }
    _recomputeCapabilities();
  }

  void _toggleRolePreset(_RolePreset preset) {
    setState(() {
      _selectedRoleApis
        ..clear()
        ..add(preset.apiRole);
    });
    _applyPreset(preset);
  }

  List<UserCapability> _visibleCapabilitiesForSelectedUnits() {
    final selectedUnits = widget.state.businessUnits
        .where((b) => _selectedBusinessUnitIds.contains(b.id))
        .toList();
    if (selectedUnits.isEmpty) return UserCapability.values;
    final hasHospitality = selectedUnits.any(_isHospitalityUnit);
    final hasOperations = selectedUnits.any((b) => !_isHospitalityUnit(b));
    if (hasHospitality && !hasOperations) {
      return const [
        UserCapability.accessBarInventory,
        UserCapability.viewStaffList,
        UserCapability.provisionStaff,
        UserCapability.activateStaff,
        UserCapability.lockUnlockStaff,
        UserCapability.modifyPermissions,
        UserCapability.viewSecurityAuditLogs,
        UserCapability.modifyCompanySettings,
        UserCapability.viewExecutiveDashboard,
      ];
    }
    return UserCapability.values;
  }

  void _recomputeCapabilities() {
    final caps = <UserCapability>{};
    for (final api in _selectedRoleApis) {
      final preset = _rolePresets.where((r) => r.apiRole == api).firstOrNull;
      if (preset != null) {
        caps.addAll(EmployeeAccount.defaultCapabilitiesForRole(preset.roleTitle));
      }
    }
    _selectedCapabilities = caps;
  }

  List<String> _departmentsForSelectedUnits() {
    final selectedUnits = widget.state.businessUnits
        .where((b) => _selectedBusinessUnitIds.contains(b.id))
        .toList();
    final merged = <String>[];
    void addUnique(String dept) {
      final clean = dept.trim();
      if (clean.isNotEmpty && !merged.any((d) => d.toLowerCase() == clean.toLowerCase())) {
        merged.add(clean);
      }
    }

    for (final bu in selectedUnits) {
      for (final d in bu.departments) {
        addUnique(d);
      }
    }

    final hasHospitality = selectedUnits.isEmpty || selectedUnits.any(_isHospitalityUnit);
    final hasOperations = selectedUnits.isEmpty || selectedUnits.any((b) => !_isHospitalityUnit(b));

    if (hasHospitality) {
      for (final d in const ['Bar Dispensing', 'Floor Service', 'Cashier', 'Kitchen', 'Hospitality']) {
        addUnique(d);
      }
    }
    if (hasOperations) {
      for (final d in const ['Main Store', 'Operations', 'Production & Media', 'Finance & Billing']) {
        addUnique(d);
      }
    }
    return merged;
  }

  Future<void> _submit() async {
    final sw = widget.state.isSwahili;
    final fullName = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();

    if (fullName.isEmpty || !email.contains('@')) {
      setState(() => _error = sw ? 'Weka jina na barua pepe' : 'Enter name and email');
      return;
    }
    if (_selectedBusinessUnitIds.isEmpty) {
      setState(() => _error = sw ? 'Chagua angalau kitengo kimoja' : 'Select at least one Business Unit');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final primaryRole = _selectedRoleApis.first;
    final secondaryRoles = _selectedRoleApis.skip(1).toList();
    final primaryBuId = _selectedBusinessUnitIds.first;
    final additionalBuIds = _selectedBusinessUnitIds.skip(1).toList();

    final result = await ApiService.inviteStaff(
      fullName: fullName,
      email: email,
      department: _selectedDepartment,
      businessUnitId: primaryBuId,
      role: primaryRole,
      secondaryRoles: secondaryRoles,
      additionalBusinessUnitIds: additionalBuIds,
      initialPin: _pinCtrl.text.trim().length == 4 ? _pinCtrl.text.trim() : null,
    );

    if (!mounted) return;
    if (result['success'] == true) {
      final data = result['data'] as Map<String, dynamic>?;
      _createdCode = (data?['employeeCode'] ?? '').toString();
      _createdPassword = data?['initialPassword']?.toString();
      _createdPin = data?['initialPin']?.toString();
      await widget.onStaffAdded();
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _step = 2;
      });
    } else {
      setState(() {
        _isSubmitting = false;
        _error = (result['error'] ?? (sw ? 'Imeshindikana' : 'Could not add staff')).toString();
      });
    }
  }

  void _handleNext() {
    final sw = widget.state.isSwahili;
    final fullName = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    if (fullName.isEmpty || !email.contains('@')) {
      setState(() => _error = sw ? 'Weka jina kamili na barua pepe sahihi.' : 'Enter full name and valid email.');
      return;
    }
    if (_selectedBusinessUnitIds.isEmpty) {
      setState(() => _error = sw ? 'Chagua angalau kitengo/kampuni moja.' : 'Select at least one Business Unit.');
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
    });
  }

  void _resetForAnother() {
    setState(() {
      _step = 0;
      _error = null;
      _nameCtrl.clear();
      _emailCtrl.clear();
      _createdCode = '';
      _createdPassword = null;
      _createdPin = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final units = widget.state.businessUnits;
    final depts = _departmentsForSelectedUnits();
    if (!depts.contains(_selectedDepartment)) {
      _selectedDepartment = depts.first;
    }
    final visibleRoles = _visibleRolesForSelectedUnits();
    final isSystemAdmin = widget.state.currentPersona.isGroupOwner ||
        widget.state.currentPersona.hasCapability(UserCapability.modifyPermissions);

    return MagiqueStepFormScaffold(
      title: s.btnAddEmployee,
      subtitle: sw ? 'Sajili mfanyakazi hatua kwa hatua' : 'Provision staff step by step',
      icon: Icons.person_add_alt_1_rounded,
      steps: sw
          ? const ['Mfanyakazi', 'Tayari']
          : const ['Staff', 'Done'],
      currentStep: _step >= 2 ? 1 : 0,
      errorMessage: _error,
      isSubmitting: _isSubmitting,
      submitLabel: sw ? 'Sajili Mfanyakazi' : 'Create Staff',
      addAnotherLabel: sw ? 'Sajili Mwingine' : 'Add Another',
      onClose: () => Navigator.of(context).pop(),
      onBack: () => setState(() {
        _error = null;
        _step = (_step - 1).clamp(0, 2);
      }),
      onStepTap: (i) => setState(() {
        _error = null;
        _step = i;
      }),
      onNext: _handleNext,
      onSubmit: _submit,
      onResetForAnother: _resetForAnother,
      child: _step == 0
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _nameCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: sw ? 'Jina Kamili *' : 'Full Name *',
                    hintText: 'Amina Hassan',
                    prefixIcon: const Icon(Icons.badge_outlined, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: sw ? 'Barua Pepe *' : 'Email *',
                    hintText: 'amina@magique.co.tz',
                    prefixIcon: const Icon(Icons.email_outlined, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pinCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        decoration: InputDecoration(
                          labelText: sw ? 'PIN ya Namba 4' : '4-Digit PIN',
                          prefixIcon: const Icon(Icons.pin_outlined, size: 18),
                          counterText: '',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: _isSubmitting ? null : _generatePin,
                      icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                      label: Text(sw ? 'PIN Otomatiki' : 'Auto PIN'),
                    ),
                  ],
                ),
                if (isSystemAdmin) ...[
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      s.customAccess,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                    value: _showCustomAccess,
                    onChanged: (v) => setState(() => _showCustomAccess = v),
                  ),
                  if (_showCustomAccess)
                    Container(
                      constraints: const BoxConstraints(maxHeight: 200),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _visibleCapabilitiesForSelectedUnits().map((cap) {
                            final active = _selectedCapabilities.contains(cap);
                            return FilterChip(
                              selected: active,
                              label: Text(s.capabilityLabel(cap), style: const TextStyle(fontSize: 11.5)),
                              selectedColor: AppColors.primaryBlueTint,
                              onSelected: (val) {
                                setState(() {
                                  if (val) {
                                    _selectedCapabilities.add(cap);
                                  } else {
                                    _selectedCapabilities.remove(cap);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                Text(
                  sw ? 'Chagua Cheo *' : 'Role Preset *',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: visibleRoles.map((preset) {
                    final selected = _selectedRoleApis.contains(preset.apiRole);
                    return FilterChip(
                      selected: selected,
                      checkmarkColor: AppColors.primaryBlue,
                      avatar: Icon(
                        preset.icon,
                        size: 16,
                        color: selected ? AppColors.primaryBlue : AppColors.textSecondary,
                      ),
                      label: Text(
                        preset.label(sw),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? AppColors.primaryBlue : AppColors.textPrimary,
                        ),
                      ),
                      selectedColor: AppColors.primaryBlueTint,
                      backgroundColor: AppColors.subtleSurface,
                      side: BorderSide(color: selected ? AppColors.primaryBlue : AppColors.borderLight),
                      onSelected: (_) => _toggleRolePreset(preset),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.successGreenBg,
                      borderRadius: AppRadius.radiusPill,
                    ),
                    child: Text(
                      sw
                          ? 'Ruhusa ${_selectedCapabilities.length}'
                          : '${_selectedCapabilities.length} permissions',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.successGreen),
                    ),
                  ),
                ),
                if (units.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    sw
                        ? 'Chagua Vitengo / Kampuni (${_selectedBusinessUnitIds.length} vimechaguliwa) *'
                        : 'Select Business Units (${_selectedBusinessUnitIds.length} selected) *',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: AppColors.subtleSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: const BorderSide(color: AppColors.borderLight),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final bu in units)
                          CheckboxListTile(
                            value: _selectedBusinessUnitIds.contains(bu.id),
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: AppColors.primaryBlue,
                            title: Text(bu.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            subtitle: Text(bu.businessType, style: const TextStyle(fontSize: 11.5)),
                            onChanged: _isSubmitting
                                ? null
                                : (checked) {
                                    setState(() {
                                      if (checked == true) {
                                        if (!_selectedBusinessUnitIds.contains(bu.id)) {
                                          _selectedBusinessUnitIds.add(bu.id);
                                        }
                                      } else if (_selectedBusinessUnitIds.length > 1) {
                                        _selectedBusinessUnitIds.remove(bu.id);
                                      }
                                      _syncRolesWithSelectedUnits();
                                    });
                                  },
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            )
          : _step == 1
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sw ? 'Chagua Vyeo (1 au zaidi) *' : 'Entity Role(s) (tap 1 or more) *',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.successGreenBg,
                            borderRadius: AppRadius.radiusPill,
                          ),
                          child: Text(
                            sw
                                ? 'Vyeo ${_selectedRoleApis.length} • Ruhusa ${_selectedCapabilities.length}'
                                : '${_selectedRoleApis.length} role(s) • ${_selectedCapabilities.length} perms',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.successGreen),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: visibleRoles.map((preset) {
                        final selected = _selectedRoleApis.contains(preset.apiRole);
                        return FilterChip(
                          selected: selected,
                          checkmarkColor: AppColors.primaryBlue,
                          avatar: Icon(
                            preset.icon,
                            size: 16,
                            color: selected ? AppColors.primaryBlue : AppColors.textSecondary,
                          ),
                          label: Text(
                            preset.label(sw),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? AppColors.primaryBlue : AppColors.textPrimary,
                            ),
                          ),
                          selectedColor: AppColors.primaryBlueTint,
                          backgroundColor: AppColors.subtleSurface,
                          side: BorderSide(color: selected ? AppColors.primaryBlue : AppColors.borderLight),
                          onSelected: (_) => setState(() => _toggleRolePreset(preset)),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueTint,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.key_rounded, size: 18, color: AppColors.primaryBlue),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              sw
                                  ? 'Nywila na PIN ya namba 4 zitatengenezwa kiotomatiki na kuonyeshwa katika hatua ya Tayari.'
                                  : 'Initial Password & 4-Digit PIN are auto-generated and displayed on the Done step.',
                              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSystemAdmin) ...[
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(
                          s.customAccess,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        value: _showCustomAccess,
                        onChanged: (v) => setState(() => _showCustomAccess = v),
                      ),
                      if (_showCustomAccess)
                        Container(
                          constraints: const BoxConstraints(maxHeight: 200),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.subtleSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: SingleChildScrollView(
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _visibleCapabilitiesForSelectedUnits().map((cap) {
                                final active = _selectedCapabilities.contains(cap);
                                return FilterChip(
                                  selected: active,
                                  label: Text(s.capabilityLabel(cap), style: const TextStyle(fontSize: 11.5)),
                                  selectedColor: AppColors.primaryBlueTint,
                                  onSelected: (val) {
                                    setState(() {
                                      if (val) {
                                        _selectedCapabilities.add(cap);
                                      } else {
                                        _selectedCapabilities.remove(cap);
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                    ],
                  ],
                )
              : MagiqueStepDoneView(
                  title: sw ? 'Mfanyakazi Amesajiliwa!' : 'Staff Account Created!',
                  subtitle: sw
                      ? 'Mpe mfanyakazi nywila na PIN hizi za mwanzo (atazibadili akiingia mara ya kwanza).'
                      : 'Share these one-time initial credentials (must be changed on first sign-in).',
                  summaryItems: [
                    MapEntry(sw ? 'Jina' : 'Name', '${_nameCtrl.text.trim()} ($_createdCode)'),
                    MapEntry(sw ? 'Barua Pepe' : 'Email', _emailCtrl.text.trim()),
                    if (_createdPassword != null && _createdPassword!.isNotEmpty)
                      MapEntry(sw ? 'Nywila ya Mwanzo' : 'Initial Password', _createdPassword!),
                    if (_createdPin != null && _createdPin!.isNotEmpty)
                      MapEntry(sw ? 'PIN ya Mwanzo' : 'Initial PIN', _createdPin!),
                  ],
                  extraContent: OutlinedButton.icon(
                    onPressed: () async {
                      final buf = StringBuffer()
                        ..writeln('${_nameCtrl.text.trim()} ($_createdCode)')
                        ..writeln('Email: ${_emailCtrl.text.trim()}');
                      if (_createdPassword != null) buf.writeln('Password: $_createdPassword');
                      if (_createdPin != null) buf.writeln('PIN: $_createdPin');
                      await Clipboard.setData(ClipboardData(text: buf.toString().trim()));
                    },
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: Text(sw ? 'Nakili Nyaraka Zote' : 'Copy All Credentials'),
                  ),
                ),
    );
  }
}

/// One-time dialog showing system-generated initial Password & PIN until the staff member's first login.
class InitialCredentialsDialog extends StatelessWidget {
  final bool isSwahili;
  final String fullName;
  final String employeeCode;
  final String email;
  final String? initialPassword;
  final String? initialPin;

  const InitialCredentialsDialog({
    super.key,
    required this.isSwahili,
    required this.fullName,
    required this.employeeCode,
    required this.email,
    this.initialPassword,
    this.initialPin,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isSwahili,
    required String fullName,
    required String employeeCode,
    required String email,
    String? initialPassword,
    String? initialPin,
  }) {
    return showDialog(
      context: context,
      builder: (_) => InitialCredentialsDialog(
        isSwahili: isSwahili,
        fullName: fullName,
        employeeCode: employeeCode,
        email: email,
        initialPassword: initialPassword,
        initialPin: initialPin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final copySummary = StringBuffer()
      ..writeln('$fullName ($employeeCode)')
      ..writeln('Email: $email');
    if (initialPassword != null && initialPassword!.isNotEmpty) {
      copySummary.writeln('Password: $initialPassword');
    }
    if (initialPin != null && initialPin!.isNotEmpty) {
      copySummary.writeln('PIN: $initialPin');
    }

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          const Icon(Icons.verified_user_rounded, color: AppColors.successGreen, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              sw ? 'Nyaraka za Kwanza za Kuingia' : 'Initial Login Credentials',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$fullName ($employeeCode)',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            _CredRow(label: sw ? 'Barua Pepe' : 'Email', value: email),
            if (initialPassword != null && initialPassword!.isNotEmpty)
              _CredRow(label: sw ? 'Nywila ya Mwanzo' : 'Initial Password', value: initialPassword!),
            if (initialPin != null && initialPin!.isNotEmpty)
              _CredRow(label: sw ? 'PIN ya Mwanzo' : 'Initial 4-Digit PIN', value: initialPin!),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warningAmber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.warningAmber.withValues(alpha: 0.35)),
              ),
              child: Text(
                sw
                    ? 'Mkabidhi mfanyakazi taarifa hizi. Akiingia kwa mara ya kwanza na kuzibadili, zitafutwa kabisa na hazitaonekana tena.'
                    : 'Share these with the staff member. Once they sign in for the first time and change them, they are permanently wiped.',
                style: const TextStyle(fontSize: 11.5, height: 1.35),
              ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: copySummary.toString().trim()));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(sw ? 'Zimenakiliwa' : 'Copied to clipboard'),
                backgroundColor: AppColors.primaryBlue,
              ),
            );
          },
          icon: const Icon(Icons.copy_rounded, size: 16),
          label: Text(sw ? 'Nakili Zote' : 'Copy All'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
          ),
          child: Text(sw ? 'Sawa' : 'Done'),
        ),
      ],
    );
  }
}

class _CredRow extends StatelessWidget {
  final String label;
  final String value;

  const _CredRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy_rounded, size: 16, color: AppColors.primaryBlue),
            onPressed: () => Clipboard.setData(ClipboardData(text: value)),
          ),
        ],
      ),
    );
  }
}
