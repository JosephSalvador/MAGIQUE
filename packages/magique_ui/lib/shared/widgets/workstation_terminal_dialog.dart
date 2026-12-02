import 'dart:async';
import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import 'app_toast.dart';

/// Touchscreen-optimized Workstation Terminal PIN Modal with modern staff selector,
/// tactile on-screen numpad, and auto-lock security.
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
  EmployeeAccount? _selectedStaff;
  bool _isManualCodeEntry = false;
  String _pin = '';
  bool _isSubmitting = false;
  String? _errorMessage;
  int _failedAttempts = 0;
  bool _isLocked = false;

  Timer? _autoLockTimer;
  int _countdownSeconds = 25;

  @override
  void initState() {
    super.initState();
    if (!widget.state.isLoggedIn || widget.state.employees.isEmpty) {
      _isManualCodeEntry = true;
    }
    _startAutoLockTimer();
  }

  @override
  void dispose() {
    _autoLockTimer?.cancel();
    _staffCodeCtrl.dispose();
    super.dispose();
  }

  void _resetTimer() {
    _autoLockTimer?.cancel();
    setState(() {
      _countdownSeconds = 25;
    });
    _startAutoLockTimer();
  }

  void _startAutoLockTimer() {
    _autoLockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdownSeconds > 1) {
        setState(() {
          _countdownSeconds--;
        });
      } else {
        timer.cancel();
        Navigator.of(context).pop(false);
      }
    });
  }

  void _selectEmployee(EmployeeAccount emp) {
    _resetTimer();
    setState(() {
      _selectedStaff = emp;
      _staffCodeCtrl.text = emp.code;
      _isManualCodeEntry = false;
      _pin = '';
      _errorMessage = null;
    });
  }

  void _onKeypadTap(String val) {
    if (_isSubmitting || _isLocked) return;
    _resetTimer();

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
    if (_isSubmitting || _isLocked || _pin.isEmpty) return;
    _resetTimer();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _errorMessage = null;
    });
  }

  void _onClear() {
    if (_isSubmitting || _isLocked) return;
    _resetTimer();
    setState(() {
      _pin = '';
      _errorMessage = null;
    });
  }

  Future<void> _submitPinLogin() async {
    final staffCode = _staffCodeCtrl.text.trim();
    if (staffCode.isEmpty || _pin.length != 4) return;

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
        final matched = widget.state.employees.where(
          (e) => e.code.toUpperCase().contains(staffCode.toUpperCase()) || e.id == staffCode,
        ).firstOrNull;

        if (matched != null) {
          widget.state.switchPersonaByName(matched.roleTitle);
          AppToast.success(context, 'Karibu tena, ${matched.name}!');
          Navigator.of(context).pop(true);
          return;
        }
      }

      _failedAttempts++;
      final isSwahili = widget.state.isSwahili;
      if (_failedAttempts >= 3) {
        final lockMsg = isSwahili
            ? 'Akaunti imefungwa kwa sababu ya makosa 3 ya PIN. Wasiliana na Bosi/Meneja.'
            : 'Account locked due to 3 invalid PIN attempts. Contact your Manager to unlock.';
        setState(() {
          _isLocked = true;
          _isSubmitting = false;
          _pin = '';
          _errorMessage = lockMsg;
        });
        AppToast.error(context, lockMsg, title: 'Ulinzi wa Akaunti Umeamilishwa');
      } else {
        final remaining = 3 - _failedAttempts;
        final errorMsg = isSwahili
            ? 'PIN siyo sahihi. Zimebaki nafasi $remaining kabla ya akaunti kufungwa.'
            : 'Invalid Security PIN. $remaining attempt(s) remaining before lockout.';
        setState(() {
          _isSubmitting = false;
          _pin = '';
          _errorMessage = errorMsg;
        });
        AppToast.error(context, errorMsg);
      }
    } catch (_) {
      if (mounted) {
        const networkError = 'Tatizo la mtandao wa kituo. Hakikisha server imewashwa.';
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

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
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
                  // Auto-lock visual countdown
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
              const SizedBox(height: 18),

              // Staff Selector (Modern Avatar Cards) - Only available when authenticated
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
                              setState(() => _isManualCodeEntry = true);
                            },
                            child: Text(
                              isSwahili ? 'Andika Namba' : 'Manual Entry',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Active Staff Cards
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: employees.map((emp) {
                            final isSelected = _selectedStaff?.id == emp.id || _staffCodeCtrl.text.toUpperCase() == emp.code.toUpperCase();
                            final initials = emp.name.trim().split(' ').map((n) => n[0]).take(2).join('').toUpperCase();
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
                                    boxShadow: isSelected
                                        ? [BoxShadow(color: AppColors.primaryBlue.withValues(alpha: 0.25), blurRadius: 6, offset: const Offset(0, 2))]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundColor: isSelected ? Colors.white : AppColors.primaryBlue.withValues(alpha: 0.15),
                                        child: Text(
                                          initials,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: isSelected ? AppColors.primaryBlue : AppColors.primaryBlue,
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
                                              color: isSelected ? Colors.white.withValues(alpha: 0.85) : AppColors.textMuted,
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
                // Manual Staff ID Input Mode (Secure, zero leaked placeholders)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.badge_outlined, size: 18, color: AppColors.primaryBlue),
                      const SizedBox(width: 8),
                      Text(
                        isSwahili ? 'Namba ya Staff:' : 'Staff ID:',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _staffCodeCtrl,
                          autofocus: true,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
                          onChanged: (_) => _resetTimer(),
                        ),
                      ),
                      if (canShowStaffDirectory)
                        IconButton(
                          icon: const Icon(Icons.list_alt_rounded, size: 18, color: AppColors.primaryBlue),
                          tooltip: 'Orodha ya Staff',
                          onPressed: () {
                            _resetTimer();
                            setState(() => _isManualCodeEntry = false);
                          },
                        ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // 4-Dot PIN Indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (i) {
                  final filled = i < _pin.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: 18,
                    height: 18,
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
                      boxShadow: filled && !_isLocked
                          ? [BoxShadow(color: AppColors.primaryBlue.withValues(alpha: 0.35), blurRadius: 6, offset: const Offset(0, 2))]
                          : null,
                    ),
                  );
                }),
              ),

              const SizedBox(height: 10),

              // Status / Instruction
              if (_isSubmitting)
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 8),
                    Text('Inathibitisha PIN...', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryBlue)),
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
                  isSwahili ? 'Ingiza PIN yako ya siri ya tarakimu 4' : 'Enter your 4-digit Security PIN',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                ),

              const SizedBox(height: 18),

              // Tactile Touch Keypad
              if (!_isLocked)
                Column(
                  children: [
                    _buildKeypadRow(['1', '2', '3']),
                    const SizedBox(height: 10),
                    _buildKeypadRow(['4', '5', '6']),
                    const SizedBox(height: 10),
                    _buildKeypadRow(['7', '8', '9']),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _KeypadButton(
                          label: 'C',
                          color: AppColors.dangerBg,
                          textColor: AppColors.dangerRed,
                          onTap: _onClear,
                        ),
                        _KeypadButton(
                          label: '0',
                          onTap: () => _onKeypadTap('0'),
                        ),
                        _KeypadButton(
                          icon: Icons.backspace_outlined,
                          color: AppColors.subtleSurface,
                          textColor: AppColors.textSecondary,
                          onTap: _onBackspace,
                        ),
                      ],
                    ),
                  ],
                ),

              const SizedBox(height: 14),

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
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: keys.map((k) => _KeypadButton(label: k, onTap: () => _onKeypadTap(k))).toList(),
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
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 84,
          height: 48,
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
