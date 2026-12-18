import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/state/app_state.dart';
import '../../core/theme/app_theme.dart';

class StepUpAuthOutcome<T> {
  final bool success;
  final T? data;
  final String? error;

  const StepUpAuthOutcome({
    required this.success,
    this.data,
    this.error,
  });
}

/// Reusable Step-Up 4-Digit PIN Confirmation Modal ("Auto-Sign").
/// Displays a concise summary receipt and automatically submits on the 4th PIN digit.
class MagiqueStepUpPinDialog<T> extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Map<String, String> summaryReceipt;
  final String authorizerLabel;
  final Color accentColor;
  final IconData icon;
  final bool isSwahili;
  final Future<StepUpAuthOutcome<T>> Function(String pin) onAuthorize;

  const MagiqueStepUpPinDialog({
    super.key,
    required this.title,
    this.subtitle,
    required this.summaryReceipt,
    required this.authorizerLabel,
    required this.onAuthorize,
    this.accentColor = AppColors.primaryBlue,
    this.icon = Icons.verified_user_rounded,
    this.isSwahili = false,
  });

  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    String? subtitle,
    required Map<String, String> summaryReceipt,
    required String authorizerLabel,
    required Future<StepUpAuthOutcome<T>> Function(String pin) onAuthorize,
    Color accentColor = AppColors.primaryBlue,
    IconData icon = Icons.verified_user_rounded,
    bool isSwahili = false,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: false,
      builder: (_) => MagiqueStepUpPinDialog<T>(
        title: title,
        subtitle: subtitle,
        summaryReceipt: summaryReceipt,
        authorizerLabel: authorizerLabel,
        onAuthorize: onAuthorize,
        accentColor: accentColor,
        icon: icon,
        isSwahili: isSwahili,
      ),
    );
  }

  @override
  State<MagiqueStepUpPinDialog<T>> createState() => _MagiqueStepUpPinDialogState<T>();
}

class _MagiqueStepUpPinDialogState<T> extends State<MagiqueStepUpPinDialog<T>> {
  final TextEditingController _pinController = TextEditingController();
  final FocusNode _pinFocusNode = FocusNode();
  bool _isVerifying = false;
  String? _errorMessage;

  AppStrings get _s => AppStrings.of(
        widget.isSwahili ? AppLanguage.swahili : AppLanguage.english,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pinFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    _pinFocusNode.dispose();
    super.dispose();
  }

  void _appendDigit(String digit) {
    if (_isVerifying) return;
    final current = _pinController.text;
    if (current.length >= 4) return;
    final next = '$current$digit';
    _pinController.text = next;
    _pinController.selection = TextSelection.collapsed(offset: next.length);
    setState(() {
      if (_errorMessage != null) _errorMessage = null;
    });
    if (next.length == 4) {
      _submitPin(next);
    }
  }

  void _backspace() {
    if (_isVerifying) return;
    final current = _pinController.text;
    if (current.isEmpty) return;
    final next = current.substring(0, current.length - 1);
    _pinController.text = next;
    _pinController.selection = TextSelection.collapsed(offset: next.length);
    setState(() {
      if (_errorMessage != null) _errorMessage = null;
    });
  }

  void _clearPin() {
    if (_isVerifying) return;
    _pinController.clear();
    setState(() {
      _errorMessage = null;
    });
  }

  Future<void> _submitPin(String pin) async {
    if (_isVerifying || pin.length != 4) return;

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    final outcome = await widget.onAuthorize(pin);
    if (!mounted) return;

    if (outcome.success) {
      Navigator.of(context).pop(outcome.data);
    } else {
      _pinController.clear();
      setState(() {
        _isVerifying = false;
        _errorMessage = outcome.error ?? (widget.isSwahili ? 'PIN si sahihi' : 'Wrong PIN');
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pinFocusNode.requestFocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final pinText = _pinController.text;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                if (widget.subtitle != null && widget.subtitle!.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    widget.subtitle!,
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ],
                const SizedBox(height: 12),

                // Compact Summary Receipt
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.pinSummaryLabel,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...widget.summaryReceipt.entries.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 100,
                                child: Text(
                                  entry.key,
                                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  entry.value,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 4-Box Auto-Sign PIN Input (52x52 targets)
                GestureDetector(
                  onTap: () => _pinFocusNode.requestFocus(),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(4, (index) {
                          final isFilled = index < pinText.length;
                          final isActive = index == pinText.length && !_isVerifying;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            width: 52,
                            height: 52,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isFilled
                                  ? widget.accentColor.withValues(alpha: 0.06)
                                  : AppColors.subtleSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _errorMessage != null
                                    ? AppColors.dangerRed
                                    : (isActive || isFilled
                                        ? widget.accentColor
                                        : AppColors.borderLight),
                                width: isActive ? 1.8 : 1.2,
                              ),
                            ),
                            child: isFilled
                                ? Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: widget.accentColor,
                                      shape: BoxShape.circle,
                                    ),
                                  )
                                : null,
                          );
                        }),
                      ),
                      Opacity(
                        opacity: 0.0,
                        child: SizedBox(
                          width: 240,
                          height: 52,
                          child: TextField(
                            controller: _pinController,
                            focusNode: _pinFocusNode,
                            enabled: !_isVerifying,
                            autofocus: true,
                            keyboardType: TextInputType.number,
                            maxLength: 4,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: const InputDecoration(counterText: '', border: InputBorder.none),
                            onChanged: (val) {
                              setState(() {
                                if (_errorMessage != null) _errorMessage = null;
                              });
                              if (val.length == 4) {
                                _submitPin(val);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                if (_isVerifying)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: widget.accentColor),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        s.verifyingPin,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: widget.accentColor),
                      ),
                    ],
                  )
                else if (_errorMessage != null)
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.dangerRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  Text(
                    '${s.enterPin} · ${widget.authorizerLabel}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                  ),

                const SizedBox(height: 12),

                // Touch-friendly 52x52 numeric keypad
                _buildKeypadRow(['1', '2', '3']),
                const SizedBox(height: 6),
                _buildKeypadRow(['4', '5', '6']),
                const SizedBox(height: 6),
                _buildKeypadRow(['7', '8', '9']),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _StepUpKey(
                        label: 'C',
                        textColor: AppColors.dangerRed,
                        backgroundColor: AppColors.dangerRedBg,
                        onTap: _isVerifying ? null : _clearPin,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _StepUpKey(
                        label: '0',
                        onTap: _isVerifying ? null : () => _appendDigit('0'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _StepUpKey(
                        icon: Icons.backspace_outlined,
                        textColor: AppColors.textSecondary,
                        backgroundColor: AppColors.subtleSurface,
                        onTap: _isVerifying ? null : _backspace,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _isVerifying ? null : () => Navigator.of(context).pop(null),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      minimumSize: const Size(52, 48),
                    ),
                    child: Text(s.cancelLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeypadRow(List<String> digits) {
    return Row(
      children: [
        for (int i = 0; i < digits.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _StepUpKey(
              label: digits[i],
              onTap: _isVerifying ? null : () => _appendDigit(digits[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _StepUpKey extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? textColor;

  const _StepUpKey({
    this.label,
    this.icon,
    required this.onTap,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor ?? AppColors.subtleSurface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: icon != null
              ? Icon(icon, size: 20, color: textColor ?? AppColors.textPrimary)
              : Text(
                  label!,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: textColor ?? AppColors.textPrimary,
                  ),
                ),
        ),
      ),
    );
  }
}
