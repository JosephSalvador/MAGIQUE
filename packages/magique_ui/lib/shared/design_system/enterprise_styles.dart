// Magique Enterprise Common Styles & Minimalist Stepper Components
// Global-tier enterprise design language: concise labels, zero descriptive fluff,
// structured step-by-step workflows, and crisp minimalist aesthetics.

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';

/// Representation of a single step in an enterprise step-by-step workflow
class EnterpriseStep {
  final String stepNumber;
  final String label;
  final IconData? icon;

  const EnterpriseStep({
    required this.stepNumber,
    required this.label,
    this.icon,
  });
}

/// Standardized Minimalist Enterprise Step Progress Indicator
class EnterpriseStepIndicator extends StatelessWidget {
  final List<EnterpriseStep> steps;
  final int currentStep;
  final ValueChanged<int>? onStepTapped;

  const EnterpriseStepIndicator({
    super.key,
    required this.steps,
    required this.currentStep,
    this.onStepTapped,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          for (int i = 0; i < steps.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 14,
                  color: i <= currentStep ? AppColors.primaryBlue : AppColors.borderMedium,
                ),
              ),
            Expanded(
              child: _StepPill(
                step: steps[i],
                isActive: i == currentStep,
                isCompleted: i < currentStep,
                onTap: onStepTapped != null ? () => onStepTapped!(i) : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  final EnterpriseStep step;
  final bool isActive;
  final bool isCompleted;
  final VoidCallback? onTap;

  const _StepPill({
    required this.step,
    required this.isActive,
    required this.isCompleted,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color numFg;
    Color labelFg;
    BorderSide border;

    if (isActive) {
      bg = Colors.white;
      numFg = AppColors.primaryBlue;
      labelFg = AppColors.textPrimary;
      border = const BorderSide(color: AppColors.primaryBlue, width: 1.5);
    } else if (isCompleted) {
      bg = AppColors.primaryBlueTint;
      numFg = AppColors.primaryBlue;
      labelFg = AppColors.textPrimary;
      border = const BorderSide(color: AppColors.borderMedium);
    } else {
      bg = Colors.transparent;
      numFg = AppColors.textMuted;
      labelFg = AppColors.textSecondary;
      border = BorderSide.none;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.fromBorderSide(border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: isCompleted
                    ? AppColors.primaryBlue
                    : (isActive ? AppColors.primaryBlueTint : AppColors.borderLight.withValues(alpha: 0.5)),
                borderRadius: BorderRadius.circular(4),
              ),
              child: isCompleted
                  ? const Icon(Icons.check_rounded, size: 10, color: Colors.white)
                  : Text(
                      step.stepNumber,
                      style: AppTypography.tabularStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: isActive ? AppColors.primaryBlue : numFg,
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                step.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  color: labelFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Minimalist Classic Form Field with crisp label and zero descriptive fluff
class EnterpriseField extends StatelessWidget {
  final String label;
  final Widget child;
  final bool required;
  final Widget? trailing;

  const EnterpriseField({
    super.key,
    required this.label,
    required this.child,
    this.required = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                  if (required) ...[
                    const SizedBox(width: 3),
                    const Text(
                      '*',
                      style: TextStyle(
                        color: AppColors.dangerRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        const SizedBox(height: 5),
        child,
      ],
    );
  }
}

/// Standardized minimalist InputDecoration across all enterprise forms
InputDecoration enterpriseInputDecoration({
  required String hintText,
  IconData? prefixIcon,
  String? prefixText,
  Widget? suffixIcon,
  bool isDense = true,
}) {
  return InputDecoration(
    hintText: hintText,
    hintStyle: const TextStyle(
      fontSize: 12.5,
      color: AppColors.textMuted,
      fontWeight: FontWeight.w400,
    ),
    prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 16, color: AppColors.textSecondary) : null,
    prefixText: prefixText,
    prefixStyle: AppTypography.tabularStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: AppColors.textPrimary,
    ),
    suffixIcon: suffixIcon,
    isDense: isDense,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: AppColors.borderLight, width: 1.0),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: AppColors.borderLight, width: 1.0),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: AppColors.dangerRed, width: 1.2),
    ),
  );
}

/// Minimalist Page & Modal Header: Crisp title, optional badge, no wordy description paragraph
class EnterpriseHeader extends StatelessWidget {
  final String title;
  final Widget? badge;
  final List<Widget>? actions;
  final VoidCallback? onClose;

  const EnterpriseHeader({
    super.key,
    required this.title,
    this.badge,
    this.actions,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 8),
                  badge!,
                ],
              ],
            ),
          ),
          if (actions != null) ...[
            ...actions!,
            const SizedBox(width: 6),
          ],
          if (onClose != null)
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondary),
              splashRadius: 18,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              onPressed: onClose,
            ),
        ],
      ),
    );
  }
}

/// Standardized Step-by-Step Footer Bar
class EnterpriseStepFooter extends StatelessWidget {
  final VoidCallback? onBack;
  final VoidCallback? onCancel;
  final VoidCallback? onNext;
  final String nextLabel;
  final String? backLabel;
  final bool isLastStep;
  final bool isSubmitting;

  const EnterpriseStepFooter({
    super.key,
    this.onBack,
    this.onCancel,
    required this.onNext,
    this.nextLabel = 'Next Step',
    this.backLabel = 'Back',
    this.isLastStep = false,
    this.isSubmitting = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: const BoxDecoration(
        color: AppColors.cardSurface,
        border: Border(top: BorderSide(color: AppColors.borderLight)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (onBack != null)
            OutlinedButton(
              onPressed: onBack,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.borderMedium),
                foregroundColor: AppColors.textPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(backLabel ?? 'Back', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            )
          else if (onCancel != null)
            TextButton(
              onPressed: onCancel,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Cancel', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            )
          else
            const SizedBox.shrink(),
          ElevatedButton.icon(
            onPressed: isSubmitting ? null : onNext,
            style: ElevatedButton.styleFrom(
              backgroundColor: isLastStep ? AppColors.successGreen : AppColors.primaryBlue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              visualDensity: VisualDensity.compact,
              elevation: 0,
            ),
            icon: isSubmitting
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Icon(
                    isLastStep ? Icons.check_circle_outline_rounded : Icons.arrow_forward_rounded,
                    size: 15,
                  ),
            label: Text(
              nextLabel,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
