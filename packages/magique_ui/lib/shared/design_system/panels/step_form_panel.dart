import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';

/// Opens a full-height slide-over Right Side Panel on Desktop/Tablet,
/// or a draggable Bottom Sheet on Mobile.
/// Replaces centered modal `showDialog` for all forms across Magique Business OS.
class MagiqueFormPanel {
  MagiqueFormPanel._();

  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    double width = 560.0,
    bool barrierDismissible = true,
  }) {
    if (Responsive.isMobile(context)) {
      return showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        isDismissible: barrierDismissible,
        enableDrag: barrierDismissible,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          final maxHeight = MediaQuery.sizeOf(ctx).height * 0.94;
          return AnimatedPadding(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                child: Material(
                  color: Colors.white,
                  child: Material(
                type: MaterialType.transparency,
                child: builder(ctx),
              ),
                ),
              ),
            ),
          );
        },
      );
    }

    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: 'Funga Paneli',
      barrierColor: Colors.black.withValues(alpha: 0.34),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, anim1, anim2) {
        final screenW = MediaQuery.sizeOf(ctx).width;
        final panelW = width.clamp(400.0, screenW * 0.92);
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: panelW,
              height: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  left: BorderSide(color: AppColors.borderLight, width: 1.2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 24,
                    offset: Offset(-6, 0),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: builder(ctx),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim1, anim2, child) {
        final curved = CurvedAnimation(
          parent: anim1,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }
}

/// Clean horizontal numbered stepper bar:
/// `(1) Step One ──────── (2) Step Two ──────── (3) Done`
class MagiqueStepHeader extends StatelessWidget {
  final List<String> steps;
  final int currentStep;
  final ValueChanged<int>? onStepTap;

  const MagiqueStepHeader({
    super.key,
    required this.steps,
    required this.currentStep,
    this.onStepTap,
  });

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (int i = 0; i < steps.length; i++) {
      final isCompleted = i < currentStep;
      final isActive = i == currentStep;
      final isLast = i == steps.length - 1;
      final isDoneFinal = isActive && isLast && steps.length >= 2;
      final canTap = onStepTap != null && i < currentStep;

      final Color circleBg;
      if (isCompleted || isDoneFinal) {
        circleBg = isDoneFinal ? AppColors.successGreen : AppColors.primaryBlue;
      } else if (isActive) {
        circleBg = AppColors.primaryBlue;
      } else {
        circleBg = const Color(0xFF94A3B8);
      }

      final Color labelColor = (isActive || isCompleted)
          ? AppColors.textPrimary
          : AppColors.textMuted;

      items.add(
        InkWell(
          onTap: canTap ? () => onStepTap!(i) : null,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: circleBg,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: isCompleted
                      ? const Icon(Icons.check_rounded,
                          size: 14, color: Colors.white)
                      : Text(
                          '${i + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
                const SizedBox(width: 7),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    steps[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          isActive ? FontWeight.w800 : FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      if (!isLast) {
        items.add(
          Expanded(
            child: Container(
              height: 1.5,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: isCompleted
                  ? AppColors.primaryBlue.withValues(alpha: 0.45)
                  : AppColors.borderLight,
            ),
          ),
        );
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFFAFBFD),
        border: Border(
          bottom: BorderSide(color: AppColors.borderLight),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: items,
      ),
    );
  }
}

/// Standardized Step-by-Step Form Panel Scaffold.
/// Renders:
/// 1. Panel Header (Icon + Title + Subtitle + Close X)
/// 2. Horizontal Stepper (`(1) ... ── (2) ... ── (3) Tayari`)
/// 3. Scrollable Form Body (or Done confirmation state)
/// 4. Sticky Footer (`Ghairi / Nyuma` ←→ `Endelea / Hifadhi / Funga`)
class MagiqueStepFormScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color iconColor;
  final List<String> steps;
  final int currentStep;
  final Widget child;
  final String? errorMessage;
  final bool isSubmitting;
  final bool canProceed;
  final String backLabel;
  final String cancelLabel;
  final String nextLabel;
  final String submitLabel;
  final String doneCloseLabel;
  final VoidCallback onClose;
  final VoidCallback? onBack;
  final VoidCallback? onNext;
  final VoidCallback? onSubmit;
  final ValueChanged<int>? onStepTap;
  final List<Widget>? customFooterActions;
  final bool hasDoneStep;
  final VoidCallback? onResetForAnother;
  final String? addAnotherLabel;

  const MagiqueStepFormScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor = AppColors.primaryBlue,
    required this.steps,
    required this.currentStep,
    required this.child,
    this.errorMessage,
    this.isSubmitting = false,
    this.canProceed = true,
    this.backLabel = 'Nyuma',
    this.cancelLabel = 'Ghairi',
    this.nextLabel = 'Endelea',
    this.submitLabel = 'Hifadhi',
    this.doneCloseLabel = 'Funga',
    required this.onClose,
    this.onBack,
    this.onNext,
    this.onSubmit,
    this.onStepTap,
    this.customFooterActions,
    this.hasDoneStep = true,
    this.onResetForAnother,
    this.addAnotherLabel,
  });

  bool get _isDoneStep => hasDoneStep && currentStep == steps.length - 1;
  bool get _isFinalInputStep => hasDoneStep
      ? currentStep == steps.length - 2
      : currentStep == steps.length - 1;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: AppColors.borderLight),
              ),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 19, color: iconColor),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Funga',
                  onPressed: isSubmitting ? null : onClose,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          // 2. Stepper Header
          if (steps.length > 1)
            MagiqueStepHeader(
              steps: steps,
              currentStep: currentStep,
              onStepTap: _isDoneStep || isSubmitting ? null : onStepTap,
            ),

          // 3. Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (errorMessage != null && errorMessage!.trim().isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.dangerRed.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: AppColors.dangerRed,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              errorMessage!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.dangerRed,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  child,
                ],
              ),
            ),
          ),

          // 4. Sticky Footer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0xFFFAFBFD),
              border: Border(
                top: BorderSide(color: AppColors.borderLight),
              ),
            ),
            child: _buildFooter(context),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    if (customFooterActions != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: customFooterActions!
            .map((w) => Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: w,
                ))
            .toList(),
      );
    }

    if (_isDoneStep) {
      return Row(
        children: [
          if (onResetForAnother != null)
            OutlinedButton.icon(
              onPressed: onResetForAnother,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(addAnotherLabel ?? 'Ongeza Nyingine'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryBlue,
                side: const BorderSide(color: AppColors.primaryBlue),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          const Spacer(),
          ElevatedButton.icon(
            onPressed: onClose,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(doneCloseLabel),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.successGreen,
              foregroundColor: Colors.white,
              elevation: 0,
              padding:
                  const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        if (currentStep == 0)
          TextButton(
            onPressed: isSubmitting ? null : onClose,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            child: Text(cancelLabel),
          )
        else
          OutlinedButton.icon(
            onPressed: isSubmitting ? null : onBack,
            icon: const Icon(Icons.arrow_back_rounded, size: 16),
            label: Text(backLabel),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.borderLight),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        const Spacer(),
        if (_isFinalInputStep)
          ElevatedButton.icon(
            onPressed: (isSubmitting || !canProceed) ? null : onSubmit,
            icon: isSubmitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_outline_rounded, size: 18),
            label: Text(submitLabel),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              padding:
                  const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          )
        else
          ElevatedButton(
            onPressed: (isSubmitting || !canProceed) ? null : onNext,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              padding:
                  const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(nextLabel),
                const SizedBox(width: 6),
                const Icon(Icons.arrow_forward_rounded, size: 16),
              ],
            ),
          ),
      ],
    );
  }
}

/// Reusable success summary view for the final "Tayari / Done" step.
class MagiqueStepDoneView extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<MapEntry<String, String>> summaryItems;
  final Widget? extraContent;

  const MagiqueStepDoneView({
    super.key,
    required this.title,
    this.subtitle,
    this.summaryItems = const [],
    this.extraContent,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.successGreen.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: AppColors.successGreen,
              size: 38,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (summaryItems.isNotEmpty) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                for (int i = 0; i < summaryItems.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            summaryItems[i].key,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 3,
                          child: Text(
                            summaryItems[i].value,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < summaryItems.length - 1)
                    const Divider(height: 1, thickness: 1, color: AppColors.borderLight),
                ],
              ],
            ),
          ),
        ],
        if (extraContent != null) ...[
          const SizedBox(height: 16),
          extraContent!,
        ],
      ],
    );
  }
}
