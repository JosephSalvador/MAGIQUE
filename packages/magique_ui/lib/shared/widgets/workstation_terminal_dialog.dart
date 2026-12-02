import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import 'app_toast.dart';

enum _PinInputTarget { staffNumber, pinDigits }

/// Touchscreen-optimized Workstation Terminal PIN Modal with numeric Staff ID support (`010` -> `EMP-010`),
/// responsive on-screen numpad (suppresses phone soft keyboard conflicts), and live server error reporting.
class WorkstationTerminalDialog extends StatefulWidget {
  final AppState state;
  final String? terminalCode;

  const WorkstationTerminalDialog({
    super.key,
    required this.state,
    this.terminalCode,
  });

  static Future<bool?> show({
    required BuildContext context,
    required AppState state,
    String? terminalCode,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => WorkstationTerminalDialog(
        state: state,
        terminalCode: terminalCode,
      ),
    );
  }

  @override
  State<WorkstationTerminalDialog> createState() => _WorkstationTerminalDialogState();
}

class _WorkstationTerminalDialogState extends State<WorkstationTerminalDialog> {
  final TextEditingController _staffCodeCtrl = TextEditingController();
  final FocusNode _staffFocusNode = FocusNode();
  EmployeeAccount? _selectedStaff;
  bool _isManualCodeEntry = false;
  bool _allowPhoneKeyboard = false;
  _PinInputTarget _activeTarget = _PinInputTarget.pinDigits;
  String _pin = '';
  bool _isSubmitting = false;
  String? _errorMessage;
  int _failedAttempts = 0;
  bool _isLocked = false;

  Timer? _autoLockTimer;
  int _countdownSeconds = 60;

  @override
  void initState() {
    super.initState();
    if (!widget.state.isLoggedIn || widget.state.employees.isEmpty) {
      _isManualCodeEntry = true;
      _activeTarget = _PinInputTarget.staffNumber;
    }
    _startAutoLockTimer();
  }

  @override
  void dispose() {
    _autoLockTimer?.cancel();
    _staffFocusNode.dispose();
    _staffCodeCtrl.dispose();
    super.dispose();
  }

  void _resetTimer() {
    _autoLockTimer?.cancel();
    if (mounted) {
      setState(() => _countdownSeconds = 60);
    }
    _startAutoLockTimer();
  }

  void _startAutoLockTimer() {
    _autoLockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdownSeconds > 1) {
        setState(() => _countdownSeconds--);
      } else {
        timer.cancel();
        Navigator.of(context).pop(false);
      }
    });
  }

  void _selectEmployee(EmployeeAccount emp) {
    _resetTimer();
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedStaff = emp;
      _staffCodeCtrl.text = emp.code;
      _isManualCodeEntry = false;
      _allowPhoneKeyboard = false;
      _activeTarget = _PinInputTarget.pinDigits;
      _pin = '';
      _errorMessage = null;
    });
  }

  void _switchTarget(_PinInputTarget target, {bool openPhoneKeyboard = false}) {
    _resetTimer();
    if (!openPhoneKeyboard) {
      FocusScope.of(context).unfocus();
    }
    setState(() {
      _activeTarget = target;
      _allowPhoneKeyboard = openPhoneKeyboard;
      _errorMessage = null;
    });
    if (openPhoneKeyboard) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _staffFocusNode.requestFocus();
      });
    }
  }

  void _onKeypadTap(String val) {
    if (_isSubmitting || _isLocked) return;
    FocusScope.of(context).unfocus();
    _resetTimer();

    if (_activeTarget == _PinInputTarget.staffNumber) {
      final current = _staffCodeCtrl.text;
      if (current.length < 18) {
        setState(() {
          _staffCodeCtrl.text = '$current$val';
          _staffCodeCtrl.selection = TextSelection.collapsed(offset: _staffCodeCtrl.text.length);
          _allowPhoneKeyboard = false;
          _errorMessage = null;
        });
      }
      return;
    }

    if (_staffCodeCtrl.text.trim().isEmpty) {
      final isSwahili = widget.state.isSwahili;
      setState(() {
        _activeTarget = _PinInputTarget.staffNumber;
        _errorMessage = isSwahili
            ? 'Ingiza namba ya Staff kwanza (mf. 010), kisha bonyeza PIN.'
            : 'Enter Staff ID first (e.g. 010), then enter your 4-digit PIN.';
      });
      return;
    }

    if (_pin.length < 4) {
      setState(() {
        _pin += val;
        _errorMessage = null;
      });
      if (_pin.length == 4) {
        _submitPinLogin();
      }
    }
  }

  void _onBackspace() {
    if (_isSubmitting || _isLocked) return;
    FocusScope.of(context).unfocus();
    _resetTimer();

    if (_activeTarget == _PinInputTarget.staffNumber) {
      final current = _staffCodeCtrl.text;
      if (current.isEmpty) return;
      setState(() {
        _staffCodeCtrl.text = current.substring(0, current.length - 1);
        _staffCodeCtrl.selection = TextSelection.collapsed(offset: _staffCodeCtrl.text.length);
        _errorMessage = null;
      });
      return;
    }

    if (_pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _errorMessage = null;
    });
  }

  void _onClear() {
    if (_isSubmitting || _isLocked) return;
    FocusScope.of(context).unfocus();
    _resetTimer();
    setState(() {
      if (_activeTarget == _PinInputTarget.staffNumber) {
        _staffCodeCtrl.clear();
      } else {
        _pin = '';
      }
      _errorMessage = null;
    });
  }

  String _normalizeLookupInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (RegExp(r'^\d+$').hasMatch(trimmed) && trimmed.length < 3) {
      return 'EMP-${trimmed.padLeft(3, '0')}';
    }
    if (RegExp(r'^\d+$').hasMatch(trimmed)) {
      return 'EMP-$trimmed';
    }
    return trimmed;
  }

  Future<void> _submitPinLogin() async {
    final rawCode = _staffCodeCtrl.text.trim();
    if (rawCode.isEmpty || _pin.length != 4) return;
    final staffCode = _normalizeLookupInput(rawCode);

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final res = await ApiService.terminalPinLogin(
        employeeCodeOrEmail: staffCode,
        pin: _pin,
        terminalCode: widget.terminalCode ?? 'POS-TERMINAL-01',
      );

      if (!mounted) return;

      if (res['success'] == true) {
        final data = res['data'] as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;
        if (user != null) {
          widget.state.loginWithUserData(user);
          AppToast.success(
            context,
            'Karibu tena, ${user['fullName'] ?? 'Staff'}!',
            title: 'Kuingia Kwenye Kituo Kumekamilika',
          );
          Navigator.of(context).pop(true);
          return;
        }
      }

      // Offline / Demo Mode Fallback
      if (AppState.enableDemoMode && !ApiService.hasActiveSession) {
        final matched = widget.state.employees
            .where((e) => e.code.toUpperCase().contains(staffCode.toUpperCase()) || e.id == rawCode)
            .firstOrNull;

        if (matched != null) {
          widget.state.switchPersonaByName(matched.roleTitle);
          AppToast.success(context, 'Karibu tena, ${matched.name}!');
          Navigator.of(context).pop(true);
          return;
        }
      }

      final serverError = res['error']?.toString().trim() ?? '';
      final isPinFailure = serverError.toLowerCase().contains('pin') &&
          !serverError.toLowerCase().contains('not configured');
      final isLockedError = serverError.toLowerCase().contains('locked');

      if (isPinFailure) {
        _failedAttempts++;
      }
      final isSwahili = widget.state.isSwahili;

      if (isLockedError || _failedAttempts >= 3) {
        final lockMsg = serverError.isNotEmpty
            ? serverError
            : (isSwahili
                ? 'Akaunti imefungwa kwa sababu ya makosa 3 ya PIN. Wasiliana na Meneja.'
                : 'Account locked due to 3 invalid PIN attempts. Contact your Manager.');
        setState(() {
          _isLocked = isLockedError;
          _isSubmitting = false;
          _pin = '';
          _errorMessage = lockMsg;
        });
        AppToast.error(context, lockMsg, title: isSwahili ? 'Ulinzi wa Akaunti' : 'Security Notice');
      } else {
        final errorMsg = serverError.isNotEmpty
            ? serverError
            : (isSwahili
                ? 'PIN siyo sahihi. Jaribu tena.'
                : 'Invalid Security PIN. Please try again.');
        setState(() {
          _isSubmitting = false;
          _pin = '';
          _errorMessage = errorMsg;
        });
        AppToast.error(context, errorMsg);
      }
    } catch (_) {
      if (mounted) {
        final networkError = widget.state.isSwahili
            ? 'Tatizo la mtandao wa kituo. Hakikisha intaneti imewashwa.'
            : 'Network error reaching terminal auth service.';
        setState(() {
          _isSubmitting = false;
          _pin = '';
          _errorMessage = networkError;
        });
        AppToast.error(context, networkError);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSwahili = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final canShowStaffDirectory = widget.state.isLoggedIn && widget.state.employees.isNotEmpty;
    final employees = widget.state.employees;
    final showEmpPrefix = RegExp(r'^\d+$').hasMatch(_staffCodeCtrl.text.trim()) ||
        _staffCodeCtrl.text.trim().isEmpty;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with Terminal Badge & Auto-Lock countdown
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.point_of_sale_rounded, color: AppColors.primaryBlue, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.loginTerminalHeader,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.textPrimary),
                        ),
                        Text(
                          widget.terminalCode ?? 'Workstation Terminal POS',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.timer_outlined, size: 12, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Text(
                          '${_countdownSeconds}s',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Staff Selector (when already logged in) or Unified Numeric Staff ID Input
              if (canShowStaffDirectory && !_isManualCodeEntry) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.badge_outlined, size: 14, color: AppColors.primaryBlue),
                              const SizedBox(width: 4),
                              Text(
                                isSwahili ? 'Namba ya Staff:' : 'Staff ID:',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                          InkWell(
                            onTap: () {
                              _resetTimer();
                              setState(() {
                                _isManualCodeEntry = true;
                                _activeTarget = _PinInputTarget.staffNumber;
                              });
                            },
                            child: Text(
                              isSwahili ? 'Andika Namba' : 'Manual Entry',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: employees.map((emp) {
                            final isSelected = _selectedStaff?.id == emp.id ||
                                _staffCodeCtrl.text.toUpperCase() == emp.code.toUpperCase();
                            final initials = emp.name
                                .trim()
                                .split(' ')
                                .where((p) => p.isNotEmpty)
                                .map((n) => n[0])
                                .take(2)
                                .join('')
                                .toUpperCase();
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: InkWell(
                                onTap: () => _selectEmployee(emp),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppColors.primaryBlue : Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected ? AppColors.primaryBlue : AppColors.borderLight,
                                      width: isSelected ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundColor: isSelected
                                            ? Colors.white
                                            : AppColors.primaryBlue.withValues(alpha: 0.15),
                                        child: Text(
                                          initials,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primaryBlue,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            emp.name,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: isSelected ? Colors.white : AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            '${emp.code} · ${emp.roleTitle}',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w500,
                                              color: isSelected
                                                  ? Colors.white.withValues(alpha: 0.85)
                                                  : AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Manual Staff Number Box (Uses custom on-screen keypad by default so mobile soft keyboard never crashes!)
                InkWell(
                  onTap: () => _switchTarget(_PinInputTarget.staffNumber),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _activeTarget == _PinInputTarget.staffNumber
                          ? AppColors.primaryBlue.withValues(alpha: 0.05)
                          : AppColors.subtleSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _activeTarget == _PinInputTarget.staffNumber
                            ? AppColors.primaryBlue
                            : AppColors.borderLight,
                        width: _activeTarget == _PinInputTarget.staffNumber ? 1.5 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.badge_outlined, size: 15, color: AppColors.primaryBlue),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      isSwahili ? 'Namba ya Staff:' : 'Staff ID:',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () => _switchTarget(
                                    _PinInputTarget.staffNumber,
                                    openPhoneKeyboard: !_allowPhoneKeyboard,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _allowPhoneKeyboard ? Icons.dialpad_rounded : Icons.keyboard_alt_outlined,
                                          size: 14,
                                          color: AppColors.textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _allowPhoneKeyboard
                                              ? (isSwahili ? 'Numpad' : 'Numpad')
                                              : (isSwahili ? 'ABC' : 'ABC'),
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (canShowStaffDirectory)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                    icon: const Icon(Icons.list_alt_rounded, size: 17, color: AppColors.primaryBlue),
                                    tooltip: 'Orodha ya Staff',
                                    onPressed: () {
                                      _resetTimer();
                                      FocusScope.of(context).unfocus();
                                      setState(() {
                                        _isManualCodeEntry = false;
                                        _allowPhoneKeyboard = false;
                                        _activeTarget = _PinInputTarget.pinDigits;
                                      });
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            if (showEmpPrefix)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryBlue.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'EMP-',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                              ),
                            Expanded(
                              child: _allowPhoneKeyboard
                                  ? TextField(
                                      controller: _staffCodeCtrl,
                                      focusNode: _staffFocusNode,
                                      autofocus: false,
                                      textInputAction: TextInputAction.done,
                                      decoration: InputDecoration(
                                        hintText: isSwahili ? 'mf. 010' : 'e.g. 010',
                                        border: InputBorder.none,
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                      onChanged: (_) => _resetTimer(),
                                      onSubmitted: (_) => _switchTarget(_PinInputTarget.pinDigits),
                                    )
                                  : Text(
                                      _staffCodeCtrl.text.isEmpty
                                          ? (isSwahili ? 'mf. 010' : 'e.g. 010')
                                          : _staffCodeCtrl.text,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: _staffCodeCtrl.text.isEmpty ? 0 : 1.4,
                                        color: _staffCodeCtrl.text.isEmpty
                                            ? AppColors.textMuted
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                            ),
                            if (_staffCodeCtrl.text.trim().isNotEmpty &&
                                _activeTarget == _PinInputTarget.staffNumber) ...[
                              const SizedBox(width: 6),
                              FilledButton(
                                onPressed: () => _switchTarget(_PinInputTarget.pinDigits),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primaryBlue,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text(
                                  'PIN →',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // 4-Dot PIN Indicator (tappable to focus PIN entry)
              InkWell(
                onTap: () => _switchTarget(_PinInputTarget.pinDigits),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: _activeTarget == _PinInputTarget.pinDigits
                        ? AppColors.primaryBlue.withValues(alpha: 0.04)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _activeTarget == _PinInputTarget.pinDigits
                          ? AppColors.primaryBlue.withValues(alpha: 0.35)
                          : AppColors.borderLight,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        isSwahili ? 'PIN YA TARAKIMU 4' : '4-DIGIT SECURITY PIN',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: _activeTarget == _PinInputTarget.pinDigits
                              ? AppColors.primaryBlue
                              : AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(4, (i) {
                          final filled = i < _pin.length;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            margin: const EdgeInsets.symmetric(horizontal: 9),
                            width: 17,
                            height: 17,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isLocked
                                  ? AppColors.dangerRed
                                  : (filled ? AppColors.primaryBlue : Colors.white),
                              border: Border.all(
                                color: _errorMessage != null
                                    ? AppColors.dangerRed
                                    : (filled ? AppColors.primaryBlue : AppColors.borderLight),
                                width: 2.2,
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Status / Instruction
              if (_isSubmitting)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 8),
                    Text(
                      isSwahili ? 'Inathibitisha PIN...' : 'Verifying terminal PIN...',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                    ),
                  ],
                )
              else if (_errorMessage != null)
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _isLocked ? AppColors.dangerRed : AppColors.warningAmber,
                  ),
                )
              else
                Text(
                  _activeTarget == _PinInputTarget.staffNumber
                      ? (isSwahili
                          ? 'Gusa tarakimu za Staff (mf. 010) kisha gusa PIN →'
                          : 'Tap Staff digits (e.g. 010), then tap PIN →')
                      : (isSwahili
                          ? 'Gusa tarakimu 4 za PIN yako ya siri'
                          : 'Tap your 4-digit Security PIN on the keypad'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                ),

              const SizedBox(height: 14),

              // Responsive Tactile Touch Keypad (fits any phone width cleanly)
              if (!_isLocked)
                Column(
                  children: [
                    _buildKeypadRow(['1', '2', '3']),
                    const SizedBox(height: 8),
                    _buildKeypadRow(['4', '5', '6']),
                    const SizedBox(height: 8),
                    _buildKeypadRow(['7', '8', '9']),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _KeypadButton(
                            label: 'C',
                            color: AppColors.dangerBg,
                            textColor: AppColors.dangerRed,
                            onTap: _onClear,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _KeypadButton(
                            label: '0',
                            onTap: () => _onKeypadTap('0'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _KeypadButton(
                            icon: Icons.backspace_outlined,
                            color: AppColors.subtleSurface,
                            textColor: AppColors.textSecondary,
                            onTap: _onBackspace,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

              const SizedBox(height: 10),

              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  isSwahili ? 'Funga Dirisha' : 'Close Terminal',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeypadRow(List<String> keys) {
    return Row(
      children: [
        for (int i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _KeypadButton(
              label: keys[i],
              onTap: () => _onKeypadTap(keys[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  final Color? color;
  final Color? textColor;

  const _KeypadButton({
    this.label,
    this.icon,
    required this.onTap,
    this.color,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color ?? AppColors.subtleSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderLight),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: icon != null
              ? Icon(icon, size: 20, color: textColor ?? AppColors.textPrimary)
              : Text(
                  label!,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: textColor ?? AppColors.textPrimary,
                  ),
                ),
        ),
      ),
    );
  }
}
