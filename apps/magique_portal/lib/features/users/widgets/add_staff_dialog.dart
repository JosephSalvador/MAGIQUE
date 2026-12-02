import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';

/// Modular Staff Provisioning Dialog supporting all Operational Roles + Optional Password & 4-Digit PIN.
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
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddStaffDialog(state: state, onStaffAdded: onStaffAdded),
    );
  }

  @override
  State<AddStaffDialog> createState() => _AddStaffDialogState();
}

class _AddStaffDialogState extends State<AddStaffDialog> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();

  String? _selectedBusinessUnitId;
  String _selectedDepartment = 'Operations';
  String _selectedRoleApi = 'FrontBarBartender';
  bool _isSubmitting = false;
  String? _error;

  static const List<Map<String, String>> _assignableRoles = [
    {'api': 'FrontBarBartender', 'label': 'Front Bar Bartender'},
    {'api': 'WaiterFloorStaff', 'label': 'Waiter / Floor Staff'},
    {'api': 'BarOperationsManager', 'label': 'Bar Operations Manager'},
    {'api': 'MainStoreManager', 'label': 'Main Store Manager'},
    {'api': 'AssetStoreKeeper', 'label': 'Asset Store Keeper'},
    {'api': 'AccountantBilling', 'label': 'Accountant / Billing'},
    {'api': 'InventoryAuditor', 'label': 'Inventory Auditor'},
    {'api': 'DepartmentHead', 'label': 'Department Head'},
    {'api': 'EmployeeRequester', 'label': 'Employee / Requester'},
  ];

  @override
  void initState() {
    super.initState();
    final units = widget.state.businessUnits;
    if (units.isNotEmpty) {
      _selectedBusinessUnitId = widget.state.selectedBusinessUnitId ?? units.first.id;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  List<String> _departmentsFor(String? buId) {
    final bu = widget.state.businessUnits.where((b) => b.id == buId).firstOrNull;
    if (bu != null && bu.departments.isNotEmpty) {
      return bu.departments;
    }
    return const [
      'Hospitality',
      'Bar Dispensing',
      'Main Store',
      'Finance',
      'Production & Media',
      'Operations',
    ];
  }

  Future<void> _submit() async {
    final sw = widget.state.isSwahili;
    final fullName = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pin = _pinCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (fullName.isEmpty || !email.contains('@')) {
      setState(() => _error = sw ? 'Weka jina kamili na barua pepe sahihi.' : 'Full name and valid email address are required.');
      return;
    }
    if (_selectedBusinessUnitId == null || _selectedBusinessUnitId!.isEmpty) {
      setState(() => _error = sw ? 'Hakuna kampuni iliyosajiliwa bado.' : 'No business unit available to assign staff.');
      return;
    }
    if (pin.isNotEmpty && pin.length != 4) {
      setState(() => _error = sw ? 'PIN lazima iwe tarakimu 4.' : 'Terminal PIN must be exactly 4 digits.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final result = await ApiService.inviteStaff(
      fullName: fullName,
      email: email,
      department: _selectedDepartment,
      businessUnitId: _selectedBusinessUnitId!,
      role: _selectedRoleApi,
      password: password.isNotEmpty ? password : null,
      initialPin: pin.isNotEmpty ? pin : null,
    );

    if (!mounted) return;
    if (result['success'] == true) {
      final data = result['data'] as Map<String, dynamic>?;
      final code = (data?['employeeCode'] ?? '').toString();
      Navigator.pop(context);
      await widget.onStaffAdded();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              sw
                  ? '$fullName ($code) amesajiliwa na yuko hewani sasa!'
                  : '$fullName ($code) added as active staff!',
            ),
            backgroundColor: AppColors.successGreen,
          ),
        );
      }
    } else {
      setState(() {
        _isSubmitting = false;
        _error = (result['error'] ?? 'Failed to add staff member.').toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final units = widget.state.businessUnits;
    final depts = _departmentsFor(_selectedBusinessUnitId);
    if (!depts.contains(_selectedDepartment)) {
      _selectedDepartment = depts.first;
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                sw ? 'Sajili Mfanyakazi Mpya' : 'Add New Staff Member',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                sw
                    ? 'Mpe cheo, kampuni, na PIN au nenosiri la kuingia kazini mara moja.'
                    : 'Assign role, company, and optional password/PIN for instant sign-in.',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: sw ? 'Jina Kamili *' : 'Full Name *',
                  hintText: 'e.g. Amina Hassan',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: sw ? 'Barua Pepe / Login ID *' : 'Email / Login ID *',
                  hintText: 'amina@magiquegroup.co.tz',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedRoleApi,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Cheo / Jukumu *' : 'Role *',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      items: _assignableRoles
                          .map((r) => DropdownMenuItem(value: r['api'], child: Text(r['label']!, style: const TextStyle(fontSize: 12.5))))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedRoleApi = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedDepartment,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Idara' : 'Department',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      items: depts
                          .map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontSize: 12.5))))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedDepartment = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (units.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: _selectedBusinessUnitId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: sw ? 'Kampuni / Tawi *' : 'Company / Business Unit *',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  items: units
                      .map((b) => DropdownMenuItem(value: b.id, child: Text(b.name, style: const TextStyle(fontSize: 12.5))))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedBusinessUnitId = v),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Nenosiri (Hiari)' : 'Initial Password (Optional)',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _pinCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      decoration: InputDecoration(
                        labelText: sw ? 'Terminal PIN (Tar 4)' : 'Terminal PIN (4 digits)',
                        counterText: '',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                    child: Text(sw ? 'Ghairi' : 'Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    child: Text(_isSubmitting ? '...' : (sw ? 'Sajili Mfanyakazi' : 'Create Staff Account')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
