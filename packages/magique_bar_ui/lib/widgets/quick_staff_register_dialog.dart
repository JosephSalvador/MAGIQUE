import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';

class _StaffFormTheme {
  static Color accent(bool dark) => dark ? AppColors.gold : const Color(0xFF9C7820);
  static Color onAccent(bool dark) => dark ? AppColors.darkCanvas : Colors.white;
  static Color canvas(bool dark) => dark ? AppColors.darkCanvas : const Color(0xFFF3F7FD);
  static Color surface(bool dark) => dark ? AppColors.darkSurface : Colors.white;
  static Color border(bool dark) => dark ? AppColors.darkBorder : const Color(0xFFD6E2F5);
  static Color ink(bool dark) => dark ? AppColors.darkTextPrimary : const Color(0xFF0F172A);
  static Color muted(bool dark) => dark ? AppColors.darkTextSecondary : const Color(0xFF64748B);
}

class _QuickRoleOption {
  final String key;
  final String labelEn;
  final String labelSw;
  final String backendRole;
  final String department;
  final IconData icon;
  final Color color;

  const _QuickRoleOption({
    required this.key,
    required this.labelEn,
    required this.labelSw,
    required this.backendRole,
    required this.department,
    required this.icon,
    required this.color,
  });
}

const List<_QuickRoleOption> _quickRoleOptions = [
  _QuickRoleOption(
    key: 'muhudumu',
    labelEn: 'Muhudumu',
    labelSw: 'Muhudumu',
    backendRole: 'WaiterFloorStaff',
    department: 'Waiter',
    icon: Icons.room_service_outlined,
    color: Color(0xFF38BDF8),
  ),
  _QuickRoleOption(
    key: 'bartender',
    labelEn: 'Bartender',
    labelSw: 'Mhudumu Baa',
    backendRole: 'FrontBarBartender',
    department: 'Bar',
    icon: Icons.local_bar_rounded,
    color: Color(0xFF2DD4BF),
  ),
  _QuickRoleOption(
    key: 'cashier',
    labelEn: 'Cashier',
    labelSw: 'Keshia',
    backendRole: 'BarCashier',
    department: 'Cashier',
    icon: Icons.payments_outlined,
    color: Color(0xFFFBBF24),
  ),
  _QuickRoleOption(
    key: 'cooker',
    labelEn: 'Cooker / Jikoni',
    labelSw: 'Mpishi / Jikoni',
    backendRole: 'KitchenChef',
    department: 'Kitchen',
    icon: Icons.soup_kitchen_outlined,
    color: Color(0xFFC084FC),
  ),
  _QuickRoleOption(
    key: 'supervisor',
    labelEn: 'Supervisor',
    labelSw: 'Msimamizi',
    backendRole: 'BarSupervisor',
    department: 'Bar Floor',
    icon: Icons.verified_user_outlined,
    color: Color(0xFFFB923C),
  ),
  _QuickRoleOption(
    key: 'manager',
    labelEn: 'Manager',
    labelSw: 'Meneja',
    backendRole: 'BarOperationsManager',
    department: 'Management',
    icon: Icons.admin_panel_settings_outlined,
    color: Color(0xFFF87171),
  ),
];

/// Fast 3-Field Bar Staff Registration Modal (Name + Role Chip + Strong 4-Digit PIN).
class QuickStaffRegisterDialog extends StatefulWidget {
  final AppState state;
  final String? businessUnitId;
  final Future<void> Function()? onStaffAdded;

  const QuickStaffRegisterDialog({super.key, required this.state, this.businessUnitId, this.onStaffAdded});

  static Future<bool?> show(BuildContext context, AppState state, {
    String? businessUnitId,
    Future<void> Function()? onStaffAdded,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => QuickStaffRegisterDialog(
        state: state, businessUnitId: businessUnitId, onStaffAdded: onStaffAdded,
      ),
    );
  }

  /// Validates that a 4-digit PIN is not trivially guessable.
  static String? validateStrongPin(String pin, {required bool isSwahili}) {
    final clean = pin.trim();
    if (clean.length != 4 || int.tryParse(clean) == null) {
      return isSwahili ? 'Weka PIN ya tarakimu 4' : 'Enter a 4-digit PIN';
    }
    const blockedPins = {
      '0000', '1111', '2222', '3333', '4444',
      '5555', '6666', '7777', '8888', '9999',
      '1234', '2345', '3456', '4567', '5678',
      '6789', '9876', '8765', '7654', '6543',
      '5432', '4321', '3210', '0123', '2580',
    };
    if (blockedPins.contains(clean)) {
      return isSwahili
          ? 'PIN hii ni rahisi sana (mf. 1234/0000). Chagua nyingine.'
          : 'PIN is too weak (e.g. 1234/0000). Choose another.';
    }
    return null;
  }

  @override
  State<QuickStaffRegisterDialog> createState() => _QuickStaffRegisterDialogState();
}

class _QuickStaffRegisterDialogState extends State<QuickStaffRegisterDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final List<_QuickRoleOption> _selectedRoles = [];
  String _pin = '';
  bool _submitting = false;
  String? _errorText;

  void _toggleRole(_QuickRoleOption role) {
    setState(() {
      final idx = _selectedRoles.indexWhere((r) => r.key == role.key);
      if (idx != -1) {
        _selectedRoles.removeAt(idx);
      } else {
        _selectedRoles.add(role);
      }
      _errorText = null;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _tapDigit(String digit) {
    if (_submitting || _pin.length >= 4) return;
    setState(() {
      _pin += digit;
      _errorText = null;
    });
  }

  void _backspace() {
    if (_submitting || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _errorText = null;
    });
  }

  String _generateAliasEmail(String name) {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '.')
        .replaceAll(RegExp(r'^\.+|\.+$'), '');
    final prefix = slug.isEmpty ? 'staff' : slug;
    final suffix = (DateTime.now().millisecondsSinceEpoch % 10000).toString().padLeft(4, '0');
    return '$prefix.$suffix@magique.local';
  }

  Future<void> _submit() async {
    final sw = widget.state.isSwahili;
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _errorText = sw ? 'Weka jina kamili la mhudumu' : 'Enter staff name (min 2 chars)');
      return;
    }

    if (_selectedRoles.isEmpty) {
      setState(() => _errorText = sw ? 'Chagua angalau jukumu moja.' : 'Select at least one role.');
      return;
    }

    final pinErr = QuickStaffRegisterDialog.validateStrongPin(_pin, isSwahili: sw);
    if (pinErr != null) {
      setState(() => _errorText = pinErr);
      return;
    }

    final buId = widget.businessUnitId ?? widget.state.posBusinessUnitId ??
        widget.state.selectedBusinessUnitId ??
        widget.state.currentPersona.businessUnitId ??
        (widget.state.businessUnits.isNotEmpty
            ? widget.state.businessUnits.first.id
            : null);
    if (buId == null || buId.isEmpty) {
      setState(() => _errorText = sw ? 'Chagua baa kwanza.' : 'Select a bar first.');
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final email = _generateAliasEmail(name);
    final primaryRole = _selectedRoles.first;
    final secondaryBackendRoles = _selectedRoles
        .skip(1)
        .map((r) => r.backendRole)
        .where((r) => r != primaryRole.backendRole)
        .toSet()
        .toList();

    try {
      final res = await ApiService.inviteStaff(
        fullName: name,
        email: email,
        department: primaryRole.department,
        businessUnitId: buId,
        role: primaryRole.backendRole,
        initialPin: _pin,
        secondaryRoles: secondaryBackendRoles,
      );

      if (!mounted) return;
      if (res['success'] == true) {
        final data = res['data'] as Map<String, dynamic>? ?? {};
        widget.state.addQuickRegisteredEmployee(data);
        try {
          await widget.onStaffAdded?.call();
        } catch (_) {
          // Registration succeeded even if the staff list could not refresh.
        }
        if (!mounted) return;
        AppToast.success(
          context,
          sw ? '$name amesajiliwa na yuko tayari!' : '$name registered & active!',
        );
        Navigator.of(context).pop(true);
        return;
      }

      if (AppState.enableDemoMode && !ApiService.hasActiveSession) {
        widget.state.addQuickRegisteredEmployee({
          'fullName': name,
          'email': email,
          'department': primaryRole.department,
          'roleName': primaryRole.backendRole,
          'secondaryRoles': secondaryBackendRoles,
          'businessUnitId': buId,
        });
        AppToast.success(
          context,
          sw ? '$name ameongezwa (Demo)' : '$name added (Demo)',
        );
        Navigator.of(context).pop(true);
        return;
      }

      final rawErr = res['error']?.toString() ?? '';
      final friendlyErr = rawErr.contains('(401)')
          ? (sw
              ? 'Muda wa kuingia umeisha. Funga na uingie tena kama Mkurugenzi au Meneja wa Baa.'
              : 'Session expired or not signed in. Please lock and sign in again as Director or Bar Manager.')
          : (rawErr.isNotEmpty ? rawErr : (sw ? 'Imeshindwa kusajili mhudumu' : 'Could not register staff'));
      setState(() {
        _submitting = false;
        _errorText = friendlyErr;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorText = sw ? 'Tatizo la mtandao' : 'Network error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _StaffFormTheme.accent(isDark);
    final surface = _StaffFormTheme.surface(isDark);
    final canvas = _StaffFormTheme.canvas(isDark);
    final border = _StaffFormTheme.border(isDark);
    final ink = _StaffFormTheme.ink(isDark);
    final muted = _StaffFormTheme.muted(isDark);

    final canCreateManager = widget.state.currentRole == UserRole.managingDirector ||
        widget.state.currentRole == UserRole.systemAdministrator;
    final availableRoles = _quickRoleOptions
        .where((r) => canCreateManager || (r.key != 'manager' && r.key != 'supervisor'))
        .toList();

    return Dialog(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusLg,
        side: BorderSide(color: border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.person_add_alt_1_rounded, color: accent, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      sw ? 'Sajili Mhudumu Haraka' : 'Quick Add Staff',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
                    icon: Icon(Icons.close_rounded, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  labelText: sw ? '1. Jina Kamili' : '1. Staff Name',
                  labelStyle: TextStyle(color: muted),
                  hintText: sw ? 'mf. Vanessa' : 'e.g. Vanessa',
                  hintStyle: TextStyle(color: muted.withValues(alpha: 0.6)),
                  filled: true,
                  fillColor: canvas,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: border),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                sw
                    ? '2. Eneo la Kazi / Ruhusa (chagua 1 au zaidi)'
                    : '2. Bar Access Area(s) & Role(s) (tap 1 or more)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted),
              ),
              const SizedBox(height: 4),
              Text(
                sw ? 'Gusa majukumu yote anayofanya. La kwanza ni kuu.'
                   : 'Tap every role this person performs. The first is primary.',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final role in availableRoles)
                    Builder(
                      builder: (_) {
                        final isSelected = _selectedRoles.any((r) => r.key == role.key);
                        return FilterChip(
                          selected: isSelected,
                          onSelected: _submitting ? null : (_) => _toggleRole(role),
                          avatar: Icon(role.icon, size: 16, color: role.color),
                          label: Text(
                            '${sw ? role.labelSw : role.labelEn}${isSelected && _selectedRoles.first.key == role.key ? (sw ? ' · Kuu' : ' · Primary') : ''}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? (isDark ? Colors.white : role.color)
                                  : ink,
                            ),
                          ),
                          selectedColor: role.color.withValues(alpha: isDark ? 0.28 : 0.14),
                          backgroundColor: canvas,
                          checkmarkColor: role.color,
                          side: BorderSide(
                            color: isSelected ? role.color : border,
                          ),
                        );
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                sw ? '3. Weka PIN ya Tarakimu 4' : '3. Set 4-Digit PIN',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (i) {
                  final filled = i < _pin.length;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 42,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: canvas,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: filled ? accent : border,
                        width: filled ? 1.8 : 1,
                      ),
                    ),
                    child: filled
                        ? Text(
                            _pin[i],
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          )
                        : Text(
                            '•',
                            style: TextStyle(fontSize: 20, color: muted),
                          ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.35,
                children: [
                  for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
                    _QuickPinKey(label: d, isDark: isDark, onTap: () => _tapDigit(d)),
                  _QuickPinKey(
                    label: 'CLR',
                    isDark: isDark,
                    textColor: AppColors.dangerRed,
                    onTap: () => setState(() {
                      _pin = '';
                      _errorText = null;
                    }),
                  ),
                  _QuickPinKey(label: '0', isDark: isDark, onTap: () => _tapDigit('0')),
                  _QuickPinKey(
                    icon: Icons.backspace_outlined,
                    isDark: isDark,
                    onTap: _backspace,
                  ),
                ],
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.dangerRed.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(fontSize: 12, color: Colors.redAccent, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _submitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: _StaffFormTheme.onAccent(isDark),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: _submitting
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: _StaffFormTheme.onAccent(isDark)),
                        )
                      : const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    sw ? 'Sajili na Washa Sasa' : 'Register & Activate Now',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickPinKey extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final bool isDark;
  final Color? textColor;
  final VoidCallback onTap;

  const _QuickPinKey({
    this.label,
    this.icon,
    required this.isDark,
    this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = _StaffFormTheme.canvas(isDark);
    final brd = _StaffFormTheme.border(isDark);
    final ink = _StaffFormTheme.ink(isDark);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: brd),
          ),
          alignment: Alignment.center,
          child: icon != null
              ? Icon(icon, size: 18, color: ink)
              : Text(
                  label ?? '',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textColor ?? ink,
                  ),
                ),
        ),
      ),
    );
  }
}
