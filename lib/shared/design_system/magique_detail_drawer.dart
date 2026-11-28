// Magique Enterprise Detail Drawer
// Right-anchored slide-over inspection panel on Desktop/Tablet and modal sheet on Mobile.

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';

class MagiqueDetailDrawer extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? badge;
  final Widget body;
  final List<Widget>? footerActions;
  final double desktopWidth;

  const MagiqueDetailDrawer({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.badge,
    required this.body,
    this.footerActions,
    this.desktopWidth = 480,
  });

  /// Opens a right-side slide-over inspector on Desktop/Tablet,
  /// or a draggable bottom sheet on Mobile (< 640px).
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    String? subtitle,
    IconData? icon,
    Color? iconColor,
    Widget? badge,
    required Widget body,
    List<Widget>? footerActions,
    double desktopWidth = 480,
  }) {
    if (Responsive.isMobile(context)) {
      return showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: FractionallySizedBox(
            heightFactor: 0.90,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
              child: Material(
                color: AppColors.cardSurface,
                child: MagiqueDetailDrawer(
                  title: title,
                  subtitle: subtitle,
                  icon: icon,
                  iconColor: iconColor,
                  badge: badge,
                  body: body,
                  footerActions: footerActions,
                  desktopWidth: desktopWidth,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close detail drawer',
      barrierColor: const Color(0xFF0A1628).withValues(alpha: 0.40),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, animation, secondaryAnimation) {
        final effectiveWidth = math.min(
          desktopWidth,
          MediaQuery.sizeOf(ctx).width * 0.92,
        );
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppColors.cardSurface,
            child: Container(
              width: effectiveWidth,
              height: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                border: const Border(left: BorderSide(color: AppColors.borderLight, width: 1)),
                boxShadow: AppShadows.modal,
              ),
              child: MagiqueDetailDrawer(
                title: title,
                subtitle: subtitle,
                icon: icon,
                iconColor: iconColor,
                badge: badge,
                body: body,
                footerActions: footerActions,
                desktopWidth: effectiveWidth,
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 2.5 * curved.value,
            sigmaY: 2.5 * curved.value,
          ),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final accent = iconColor ?? AppColors.primaryBlue;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Sleek Top Brand Gradient Accent Bar
          Container(
            height: 3.5,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.heroGradientMid,
                  accent,
                  AppColors.cyanAccent,
                ],
              ),
            ),
          ),
          if (isMobile)
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: AppSpacing.sm),
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderMedium,
                  borderRadius: AppRadius.radiusPill,
                ),
              ),
            ),
          // Sticky Tinted Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.base),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.cardSurface,
                  AppColors.subtleSurface,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              border: Border(bottom: BorderSide(color: AppColors.borderLight)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (icon != null) ...[
                  Container(
                    padding: AppSpacing.paddingSm,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: accent.withValues(alpha: 0.22)),
                    ),
                    child: Icon(icon, size: 20, color: accent),
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: AppSpacing.sm),
                            badge!,
                          ],
                        ],
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textSecondary),
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),

          // Scrollable Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: body,
            ),
          ),

          // Sticky Footer Actions
          if (footerActions != null && footerActions!.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              decoration: const BoxDecoration(
                color: AppColors.subtleSurface,
                border: Border(top: BorderSide(color: AppColors.borderLight)),
              ),
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                alignment: WrapAlignment.end,
                children: footerActions!,
              ),
            ),
        ],
      ),
    );
  }
}

/// Reusable structured section block for use inside [MagiqueDetailDrawer].
class MagiqueDetailSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const MagiqueDetailSection({
    super.key,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textMuted,
            letterSpacing: 0.9,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            color: AppColors.subtleSurface,
            borderRadius: AppRadius.radiusMd,
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}

/// Reusable key-value specification row for use inside [MagiqueDetailSection].
class MagiqueDetailKeyValueRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isTabular;
  final Color? valueColor;
  final bool showDivider;

  const MagiqueDetailKeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.isTabular = false,
    this.valueColor,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 3,
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: isTabular
                      ? AppTypography.tabularStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: valueColor ?? AppColors.textPrimary,
                        )
                      : TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: valueColor ?? AppColors.textPrimary,
                        ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, color: AppColors.borderLight),
      ],
    );
  }
}
