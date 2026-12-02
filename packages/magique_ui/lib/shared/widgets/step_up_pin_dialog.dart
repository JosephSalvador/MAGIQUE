import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Reusable Enterprise Step-Up Digital Signature Confirmation Modal ("Auto-Sign").
/// Displays a clear summary receipt of the privileged action and automatically signs & submits
/// as soon as the 4th PIN digit is entered.
class MagiqueStepUpPinDialog<T> extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Map<String, String> summaryReceipt;
  final String authorizerLabel;
  final Color accentColor;
  final IconData icon;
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
        _errorMessage = outcome.error ?? 'Invalid Security PIN. Please try again.';
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pinFocusNode.requestFocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinText = _pinController.text;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Minimal Header
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    widget.subtitle!,
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ],
                const SizedBox(height: 14),

                // Compact Summary Receipt
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AUTHORIZATION SUMMARY',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...widget.summaryReceipt.entries.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3.5),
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
                                  style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 4-Box Auto-Sign PIN Input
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
                            width: 48,
                            height: 52,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isFilled ? widget.accentColor.withValues(alpha: 0.06) : AppColors.subtleSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _errorMessage != null
                                    ? AppColors.dangerRed
                                    : (isActive || isFilled ? widget.accentColor : AppColors.borderLight),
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

                const SizedBox(height: 12),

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
                        'Verifying PIN...',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: widget.accentColor),
                      ),
                    ],
                  )
                else if (_errorMessage != null)
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                  )
                else
                  Text(
                    'Signing as ${widget.authorizerLabel} · Auto-submits on 4th digit',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                  ),

                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _isVerifying ? null : () => Navigator.of(context).pop(null),
                    style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
