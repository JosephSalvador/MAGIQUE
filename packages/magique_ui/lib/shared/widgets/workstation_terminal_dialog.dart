import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:magique_core/core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import 'app_toast.dart';

enum _PinInputTarget { staffNumber, pinDigits }

enum _TerminalLayoutTier { phone, tablet, desktop }

/// Adaptive Workstation Terminal PIN Modal:
/// - Phone (`<600px`): Classic M-Pesa clean vertical minimal layout with tall thumb-friendly keypad (no soft keyboard clash)
/// - Tablet (`600-960px`): Two-column Hospitality POS terminal split (Staff/PIN left, Keypad right)
/// - Desktop/Web (`>=960px`): Spacious classic minimal "Pro" modal with large Staff ID input & physical keyboard support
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

  void _switchTarget(_PinInputTarget target, {bool openKeyboard = false}) {
    _resetTimer();
    if (!openKeyboard) {
      FocusScope.of(context).unfocus();
    }
    setState(() {
      _activeTarget = target;
      _allowPhoneKeyboard = openKeyboard;
      _errorMessage = null;
    });
    if (openKeyboard) {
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
        _errorMessage = isSwahili ? 'Weka Staff ID kwanza' : 'Enter Staff ID first';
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
        terminalCode: widget.terminalCode ?? 'MAGIQUE-TERMINAL',
      );

      if (!mounted) return;

      if (res['success'] == true) {
        final data = res['data'] as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;
        if (user != null) {
          widget.state.loginWithUserData(user);
          final isSwahili = widget.state.isSwahili;
          final fullName = (user['fullName'] ?? 'Staff').toString();
          AppToast.success(
            context,
            isSwahili ? 'Karibu, $fullName' : 'Welcome, $fullName',
            title: isSwahili ? 'Umeingia' : 'Signed In',
          );
          Navigator.of(context).pop(true);
          return;
        }
      }

      if (res['offlineEligible'] == true) {
        final matches = widget.state.employees.where((e) =>
          e.code.toUpperCase() == staffCode.toUpperCase() ||
          e.email?.toLowerCase() == staffCode.toLowerCase());
        if (matches.isNotEmpty) {
          try {
            final user = await BarOfflineTill.instance.offlineLogin(matches.first.id, _pin);
            if (!mounted) return;
            if (user != null) {
              widget.state.loginWithUserData(user);
              Navigator.of(context).pop(true);
              return;
            }
          } on StateError catch (e) {
            if (!mounted) return;
            setState(() {
              _errorMessage = e.message == 'Incorrect PIN.'
                ? (widget.state.isSwahili ? 'PIN si sahihi' : 'Incorrect PIN')
                : (widget.state.isSwahili ? 'Ruhusa ya offline haipatikani. Unganisha mtandao.'
                    : 'Offline access unavailable. Connect to refresh.');
              _pin = '';
            });
            return;
          }
        }
      }

      if (AppState.enableDemoMode && !ApiService.hasActiveSession) {
        final matched = widget.state.employees
            .where((e) => e.code.toUpperCase().contains(staffCode.toUpperCase()) || e.id == rawCode)
            .firstOrNull;

        if (matched != null) {
          widget.state.switchPersonaByName(matched.roleTitle);
          AppToast.success(
            context,
            widget.state.isSwahili ? 'Karibu, ${matched.name}' : 'Welcome, ${matched.name}',
          );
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
            : (isSwahili ? 'Akaunti imefungwa. Muone Meneja.' : 'Account locked. Contact Manager.');
        setState(() {
          _isLocked = isLockedError;
          _isSubmitting = false;
          _pin = '';
          _errorMessage = lockMsg;
        });
        AppToast.error(context, lockMsg, title: isSwahili ? 'Usalama' : 'Security');
      } else {
        final errorMsg = serverError.isNotEmpty
            ? serverError
            : (isSwahili ? 'PIN si sahihi' : 'Wrong PIN');
        setState(() {
          _isSubmitting = false;
          _pin = '';
          _errorMessage = errorMsg;
        });
        AppToast.error(context, errorMsg);
      }
    } catch (_) {
      if (mounted) {
        final networkError = widget.state.isSwahili ? 'Tatizo la mtandao' : 'Network error';
        setState(() {
          _isSubmitting = false;
          _pin = '';
          _errorMessage = networkError;
        });
        AppToast.error(context, networkError);
      }
    }
  }

  _TerminalLayoutTier _resolveTier(double width) {
    if (width >= 960) return _TerminalLayoutTier.desktop;
    if (width >= 600) return _TerminalLayoutTier.tablet;
    return _TerminalLayoutTier.phone;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final width = MediaQuery.sizeOf(context).width;
        final tier = _resolveTier(width);
        final isSwahili = widget.state.isSwahili;
        final s = AppStrings.of(widget.state.currentLanguage);
        final canShowStaffDirectory = widget.state.isLoggedIn && widget.state.employees.isNotEmpty;

        final maxDialogWidth = switch (tier) {
          _TerminalLayoutTier.phone => 400.0,
          _TerminalLayoutTier.tablet => 660.0,
          _TerminalLayoutTier.desktop => 700.0,
        };

        final horizontalPad = switch (tier) {
          _TerminalLayoutTier.phone => 16.0,
          _TerminalLayoutTier.tablet => 24.0,
          _TerminalLayoutTier.desktop => 28.0,
        };

        return CallbackShortcuts(
          bindings: tier == _TerminalLayoutTier.desktop
              ? {
                  const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(false),
                }
              : const {},
          child: Dialog(
            insetPadding: EdgeInsets.symmetric(
              horizontal: tier == _TerminalLayoutTier.phone ? 12 : 24,
              vertical: tier == _TerminalLayoutTier.phone ? 14 : 24,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tier == _TerminalLayoutTier.phone ? 22 : 16),
              side: const BorderSide(color: AppColors.borderLight, width: 1),
            ),
            elevation: 8,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxDialogWidth),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  tier == _TerminalLayoutTier.phone ? 16 : 22,
                  horizontalPad,
                  tier == _TerminalLayoutTier.phone ? 12 : 18,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(s, tier),
                    SizedBox(height: tier == _TerminalLayoutTier.phone ? 14 : 20),
                    if (tier == _TerminalLayoutTier.phone) ...[
                      _buildIdentityAndPinColumn(
                        tier: tier,
                        isSwahili: isSwahili,
                        canShowStaffDirectory: canShowStaffDirectory,
                      ),
                      const SizedBox(height: 14),
                      if (!_isLocked) _buildNumpad(tier: tier, isSwahili: isSwahili),
                    ] else ...[
                      // Tablet & Desktop: Clean Pro 2-Column Split (Classic Word-Pro Minimal left, Numpad right)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 11,
                            child: _buildIdentityAndPinColumn(
                              tier: tier,
                              isSwahili: isSwahili,
                              canShowStaffDirectory: canShowStaffDirectory,
                            ),
                          ),
                          const SizedBox(width: 24),
                          Container(width: 1, height: 292, color: AppColors.borderLight),
                          const SizedBox(width: 24),
                          Expanded(
                            flex: 10,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  isSwahili ? 'KITUO CHA TARAKIMU' : 'TERMINAL KEYPAD',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.1,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                if (!_isLocked) _buildNumpad(tier: tier, isSwahili: isSwahili),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                    SizedBox(height: tier == _TerminalLayoutTier.phone ? 8 : 14),
                    Divider(height: 1, color: AppColors.borderLight.withValues(alpha: 0.7)),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            isSwahili ? 'Kituo cha Magique' : 'Magique Terminal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          child: Text(
                            isSwahili ? 'Funga Dirisha' : 'Close Terminal',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w700),
                          ),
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
  }

  Widget _buildHeader(AppStrings s, _TerminalLayoutTier tier) {
    final isPhone = tier == _TerminalLayoutTier.phone;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: EdgeInsets.all(isPhone ? 8 : 10),
          decoration: BoxDecoration(
            color: AppColors.primaryBlue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.16)),
          ),
          child: Icon(Icons.dialpad_rounded, color: AppColors.primaryBlue, size: isPhone ? 19 : 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.loginTerminalHeader,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: isPhone ? 14.5 : 16,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                widget.terminalCode ?? (s.isSwahili ? 'Kituo cha Magique' : 'Magique Terminal'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.subtleSurface,
            borderRadius: BorderRadius.circular(999),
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
    );
  }

  Widget _buildIdentityAndPinColumn({
    required _TerminalLayoutTier tier,
    required bool isSwahili,
    required bool canShowStaffDirectory,
  }) {
    final isDesktop = tier == _TerminalLayoutTier.desktop;
    final isPhone = tier == _TerminalLayoutTier.phone;
    final useNativeTextField = _allowPhoneKeyboard || (isDesktop && kIsWeb);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (canShowStaffDirectory && !_isManualCodeEntry)
          _buildStaffDirectoryCard(isSwahili)
        else
          _buildClassicStaffIdBox(
            tier: tier,
            isSwahili: isSwahili,
            canShowStaffDirectory: canShowStaffDirectory,
            useNativeTextField: useNativeTextField,
          ),
        SizedBox(height: isPhone ? 12 : 16),
        _buildPinBoxesCard(tier: tier, isSwahili: isSwahili),
        const SizedBox(height: 10),
        _buildStatusBanner(isSwahili),
      ],
    );
  }

  Widget _buildStaffDirectoryCard(bool isSwahili) {
    final employees = widget.state.employees;
    return Container(
      padding: const EdgeInsets.all(12),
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
                  const SizedBox(width: 5),
                  Text(
                    isSwahili ? 'Namba ya Staff:' : 'Staff ID:',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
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
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: Center(
                    widthFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        isSwahili ? 'Andika Namba' : 'Manual ID',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
                      constraints: const BoxConstraints(minHeight: 48),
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
                            backgroundColor: isSelected ? Colors.white : AppColors.primaryBlue.withValues(alpha: 0.14),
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
    );
  }

  Widget _buildClassicStaffIdBox({
    required _TerminalLayoutTier tier,
    required bool isSwahili,
    required bool canShowStaffDirectory,
    required bool useNativeTextField,
  }) {
    final isLarge = tier != _TerminalLayoutTier.phone;
    final isActive = _activeTarget == _PinInputTarget.staffNumber;
    final rawText = _staffCodeCtrl.text.trim();
    final showEmpPrefix = RegExp(r'^\d+$').hasMatch(rawText) || rawText.isEmpty;

    return InkWell(
      onTap: () => _switchTarget(
        _PinInputTarget.staffNumber,
        openKeyboard: useNativeTextField,
      ),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isLarge ? 16 : 12,
          vertical: isLarge ? 14 : 10,
        ),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? AppColors.primaryBlue : const Color(0xFFCBD5E1),
            width: isActive ? 1.8 : 1.1,
          ),
          boxShadow: isActive
              ? [BoxShadow(color: AppColors.primaryBlue.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3))]
              : null,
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
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          isSwahili ? 'Namba ya Staff:' : 'Staff ID:',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: isLarge ? 12 : 11,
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
                    if (tier != _TerminalLayoutTier.desktop)
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => _switchTarget(
                          _PinInputTarget.staffNumber,
                          openKeyboard: !_allowPhoneKeyboard,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                          child: Center(
                            widthFactor: 1,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                                    _allowPhoneKeyboard ? 'Numpad' : 'ABC',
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
                        ),
                      ),
                    if (canShowStaffDirectory)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        icon: const Icon(Icons.list_alt_rounded, size: 17, color: AppColors.primaryBlue),
                        tooltip: isSwahili ? 'Wafanyakazi' : 'Staff List',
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
            SizedBox(height: isLarge ? 10 : 7),
            // Large classic Pro numeric field
            Container(
              constraints: BoxConstraints(minHeight: isLarge ? 48 : 38),
              padding: EdgeInsets.symmetric(horizontal: isLarge ? 12 : 8, vertical: isLarge ? 8 : 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  if (showEmpPrefix)
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: isLarge ? 10 : 7, vertical: isLarge ? 5 : 4),
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'EMP-',
                        style: TextStyle(
                          fontSize: isLarge ? 13 : 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  Expanded(
                    child: useNativeTextField
                        ? TextField(
                            controller: _staffCodeCtrl,
                            focusNode: _staffFocusNode,
                            autofocus: false,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              hintText: isSwahili ? 'mf. 010' : 'e.g. 010',
                              hintStyle: TextStyle(
                                color: AppColors.textMuted.withValues(alpha: 0.7),
                                fontSize: isLarge ? 18 : 15,
                                fontWeight: FontWeight.w600,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                            style: TextStyle(
                              fontSize: isLarge ? 20 : 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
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
                              fontSize: isLarge ? 20 : 16.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: _staffCodeCtrl.text.isEmpty ? 0.2 : 1.8,
                              color: _staffCodeCtrl.text.isEmpty ? AppColors.textMuted : AppColors.textPrimary,
                            ),
                          ),
                  ),
                  if (_staffCodeCtrl.text.trim().isNotEmpty && isActive) ...[
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => _switchTarget(_PinInputTarget.pinDigits),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        padding: EdgeInsets.symmetric(horizontal: isLarge ? 14 : 10, vertical: isLarge ? 9 : 7),
                        minimumSize: const Size(48, 48),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text(
                        'PIN →',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Classic M-Pesa / Selcom 4-Box PIN Display
  Widget _buildPinBoxesCard({
    required _TerminalLayoutTier tier,
    required bool isSwahili,
  }) {
    final isLarge = tier != _TerminalLayoutTier.phone;
    final isActive = _activeTarget == _PinInputTarget.pinDigits;
    final boxSize = tier == _TerminalLayoutTier.phone ? 44.0 : 48.0;

    return InkWell(
      onTap: () => _switchTarget(_PinInputTarget.pinDigits),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: isLarge ? 14 : 11),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _errorMessage != null
                ? AppColors.dangerRed.withValues(alpha: 0.7)
                : (isActive ? AppColors.primaryBlue : const Color(0xFFE2E8F0)),
            width: isActive ? 1.8 : 1.1,
          ),
        ),
        child: Column(
          children: [
            Text(
              isSwahili ? 'PIN YA SIRI (TARAKIMU 4)' : 'ENTER 4-DIGIT PIN',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: isActive ? AppColors.primaryBlue : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) {
                final filled = i < _pin.length;
                final isCurrentSlot = isActive && i == _pin.length;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  margin: EdgeInsets.symmetric(horizontal: isLarge ? 7 : 6),
                  width: boxSize,
                  height: boxSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _isLocked
                        ? AppColors.dangerBg
                        : (filled ? const Color(0xFF0F172A) : Colors.white),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _isLocked
                          ? AppColors.dangerRed
                          : (isCurrentSlot
                              ? AppColors.primaryBlue
                              : (filled ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1))),
                      width: isCurrentSlot ? 2.0 : 1.3,
                    ),
                  ),
                  child: filled
                      ? Container(
                          width: 11,
                          height: 11,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBanner(bool isSwahili) {
    if (_isSubmitting) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 8),
          Text(
            isSwahili ? 'Inahakiki...' : 'Verifying...',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
          ),
        ],
      );
    }

    if (_errorMessage != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: (_isLocked ? AppColors.dangerRed : AppColors.warningAmber).withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: (_isLocked ? AppColors.dangerRed : AppColors.warningAmber).withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _isLocked ? AppColors.dangerRed : const Color(0xFFB45309),
              ),
            ),
            if (ApiService.baseUrl != ApiService.defaultBaseUrl)
              TextButton(
                onPressed: () async {
                  await ApiService.savePosServerAddress('');
                  if (mounted) setState(() {
                    _errorMessage = widget.state.isSwahili
                      ? 'Cloud imechaguliwa. Weka PIN tena.'
                      : 'Cloud selected. Enter your PIN again.';
                    _pin = '';
                  });
                },
                child: Text(widget.state.isSwahili ? 'Tumia Cloud' : 'Use Cloud'),
              ),
          ],
        ),
      );
    }

    return Text(
      _activeTarget == _PinInputTarget.staffNumber
          ? (isSwahili ? 'Weka Staff ID, gusa PIN →' : 'Enter Staff ID, tap PIN →')
          : (isSwahili
              ? 'Weka PIN yako (tarakimu 4)'
              : 'Tap your 4-digit Security PIN on the keypad'),
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w600),
    );
  }

  Widget _buildNumpad({required _TerminalLayoutTier tier, required bool isSwahili}) {
    final keyHeight = tier == _TerminalLayoutTier.phone ? 50.0 : 54.0;
    const gap = 8.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildKeypadRow(['1', '2', '3'], keyHeight),
        const SizedBox(height: gap),
        _buildKeypadRow(['4', '5', '6'], keyHeight),
        const SizedBox(height: gap),
        _buildKeypadRow(['7', '8', '9'], keyHeight),
        const SizedBox(height: gap),
        Row(
          children: [
            Expanded(
              child: _KeypadButton(
                label: 'C',
                height: keyHeight,
                color: const Color(0xFFFEF2F2),
                borderColor: const Color(0xFFFECACA),
                textColor: AppColors.dangerRed,
                onTap: _onClear,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KeypadButton(
                label: '0',
                height: keyHeight,
                onTap: () => _onKeypadTap('0'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KeypadButton(
                icon: Icons.backspace_outlined,
                height: keyHeight,
                color: const Color(0xFFF8FAFC),
                textColor: AppColors.textSecondary,
                onTap: _onBackspace,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKeypadRow(List<String> keys, double height) {
    return Row(
      children: [
        for (int i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _KeypadButton(
              label: keys[i],
              height: height,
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
  final double height;
  final Color? color;
  final Color? borderColor;
  final Color? textColor;

  const _KeypadButton({
    this.label,
    this.icon,
    required this.onTap,
    this.height = 50,
    this.color,
    this.borderColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(11),
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: borderColor ?? const Color(0xFFE2E8F0), width: 1.1),
          ),
          child: icon != null
              ? Icon(icon, size: 20, color: textColor ?? AppColors.textPrimary)
              : Text(
                  label!,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: textColor ?? const Color(0xFF0F172A),
                  ),
                ),
        ),
      ),
    );
  }
}
