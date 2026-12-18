import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';

/// Enforces immediate replacement of system-generated or admin-reset
/// temporary passwords and 4-digit PINs across Portal, POS, and Ops.
class MandatoryCredentialDialogs {
  static bool _isDialogOpen = false;

  static void checkAndPrompt(
    BuildContext context,
    AppState state, {
    bool pinOnly = false,
  }) {
    if (_isDialogOpen || !context.mounted) return;
    if (!state.isLoggedIn ||
        state.currentPersona.accountStatus != AccountStatus.active ||
        !ApiService.hasActiveSession) {
      return;
    }

    if (!pinOnly && state.requiresPasswordChange) {
      _isDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          _isDialogOpen = false;
          return;
        }
        _showPasswordChangeDialog(context, state);
      });
      return;
    }

    if (state.requiresPinSetup) {
      _isDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          _isDialogOpen = false;
          return;
        }
        _showPinChangeDialog(context, state);
      });
    }
  }

  static void _showPasswordChangeDialog(BuildContext context, AppState state) {
    final sw = state.isSwahili;
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool isSaving = false;
    String? errorMsg;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            insetPadding: Responsive.dialogInsetPadding(ctx),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.lock_reset_rounded, color: AppColors.primaryBlue, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    sw ? 'Badilisha Nywila ya Muda' : 'Change Temporary Password',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: Responsive.dialogWidth(ctx, maxWidth: 360),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sw
                          ? 'Kwa usalama wako, lazima ubadilishe nywila iliyotengenezwa na mfumo kabla ya kuendelea.'
                          : 'For your security, you must replace the system-generated password before continuing.',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.35),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: oldCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Nywila ya Sasa (Ya Muda)' : 'Current Temporary Password',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: newCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Nywila Mpya (herufi 6+)' : 'New Password (6+ chars)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Thibitisha Nywila Mpya' : 'Confirm New Password',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorMsg!,
                        style: const TextStyle(fontSize: 12, color: AppColors.dangerRed, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (newCtrl.text.trim().length < 6) {
                          setDlgState(() => errorMsg = sw ? 'Nywila lazima iwe angalau herufi 6' : 'Password must be at least 6 characters');
                          return;
                        }
                        if (newCtrl.text != confirmCtrl.text) {
                          setDlgState(() => errorMsg = sw ? 'Nywila hazifanani' : 'Passwords do not match');
                          return;
                        }
                        setDlgState(() {
                          isSaving = true;
                          errorMsg = null;
                        });
                        final res = await ApiService.changePassword(
                          oldPassword: oldCtrl.text.trim(),
                          newPassword: newCtrl.text.trim(),
                        );
                        if (!ctx.mounted) return;
                        if (res['success'] == true) {
                          _isDialogOpen = false;
                          state.markPasswordChangeComplete();
                          Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(sw ? 'Nywila imesasishwa' : 'Password updated'),
                                backgroundColor: AppColors.successGreen,
                              ),
                            );
                            checkAndPrompt(context, state);
                          }
                        } else {
                          setDlgState(() {
                            isSaving = false;
                            errorMsg = (res['error'] ?? (sw ? 'Imeshindikana' : 'Failed')).toString();
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                ),
                child: Text(isSaving ? '...' : (sw ? 'Hifadhi Nywila' : 'Save Password')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showPinChangeDialog(BuildContext context, AppState state) {
    final isFirstTime = !state.hasPin;
    final sw = state.isSwahili;
    final s = AppStrings.of(state.currentLanguage);
    final oldPinCtrl = TextEditingController();
    final newPinCtrl = TextEditingController();
    final confirmPinCtrl = TextEditingController();
    bool isSaving = false;
    String? errorMsg;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            insetPadding: Responsive.dialogInsetPadding(ctx),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.pin_rounded, color: AppColors.primaryBlue, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isFirstTime ? s.loginSetPinTitle : (sw ? 'Badilisha PIN ya Muda' : 'Change Temporary PIN'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: Responsive.dialogWidth(ctx, maxWidth: 360),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sw
                          ? 'Kwa usalama wako, weka PIN yako binafsi ya namba 4 badala ya PIN ya muda.'
                          : 'For your security, replace the temporary PIN with your own secret 4-digit PIN.',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.35),
                    ),
                    const SizedBox(height: 12),
                    if (!isFirstTime) ...[
                      TextField(
                        controller: oldPinCtrl,
                        obscureText: true,
                        maxLength: 4,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(
                          labelText: sw ? 'PIN ya Sasa (Ya Muda)' : 'Current Temporary PIN',
                          counterText: '',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: newPinCtrl,
                      obscureText: true,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: sw ? 'PIN Mpya (Namba 4)' : 'New 4-Digit PIN',
                        counterText: '',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: confirmPinCtrl,
                      obscureText: true,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: sw ? 'Thibitisha PIN Mpya' : 'Confirm New PIN',
                        counterText: '',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorMsg!,
                        style: const TextStyle(fontSize: 12, color: AppColors.dangerRed, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        final newPin = newPinCtrl.text.trim();
                        if (newPin.length != 4 || int.tryParse(newPin) == null) {
                          setDlgState(() => errorMsg = sw ? 'PIN ni namba 4' : 'PIN must be 4 digits');
                          return;
                        }
                        if (newPin != confirmPinCtrl.text.trim()) {
                          setDlgState(() => errorMsg = sw ? 'PIN hazifanani' : 'PINs do not match');
                          return;
                        }
                        setDlgState(() {
                          isSaving = true;
                          errorMsg = null;
                        });
                        final res = isFirstTime
                            ? await ApiService.setInitialPin(pin: newPin)
                            : await ApiService.changePin(
                                oldPin: oldPinCtrl.text.trim(),
                                newPin: newPin,
                              );
                        if (!ctx.mounted) return;
                        if (res['success'] == true) {
                          _isDialogOpen = false;
                          state.markPinSetupComplete();
                          Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(sw ? 'PIN imesasishwa' : 'PIN updated'),
                                backgroundColor: AppColors.successGreen,
                              ),
                            );
                          }
                        } else {
                          setDlgState(() {
                            isSaving = false;
                            errorMsg = (res['error'] ?? (sw ? 'Imeshindikana' : 'Failed')).toString();
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                ),
                child: Text(isSaving ? '...' : (sw ? 'Hifadhi PIN' : 'Save PIN')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
