import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';

/// Standardized Amazon/Stripe-grade empty state with optional primary CTA and filter clear action.
class MagiqueEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final String? clearFilterLabel;
  final VoidCallback? onClearFilters;
  final bool darkMode;

  const MagiqueEmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.title,
    required this.subtitle,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.clearFilterLabel,
    this.onClearFilters,
    this.darkMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveDark = darkMode || Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = effectiveDark ? const Color(0xFF1E293B) : AppColors.subtleSurface;
    final borderCol = effectiveDark ? const Color(0xFF334155) : AppColors.borderLight;
    final titleColor = effectiveDark ? Colors.white : AppColors.textPrimary;
    final subColor = effectiveDark ? const Color(0xFF94A3B8) : AppColors.textMuted;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xxl,
        horizontal: AppSpacing.lg,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: AppSpacing.paddingMd,
                decoration: BoxDecoration(
                  color: surfaceBg,
                  borderRadius: AppRadius.radiusPill,
                  border: Border.all(color: borderCol),
                ),
                child: Icon(icon, size: 28, color: subColor),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.45, color: subColor),
              ),
              if (onPrimaryAction != null || onClearFilters != null) ...[
                const SizedBox(height: AppSpacing.base),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  alignment: WrapAlignment.center,
                  children: [
                    if (onPrimaryAction != null && primaryActionLabel != null)
                      ElevatedButton.icon(
                        onPressed: onPrimaryAction,
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: Text(primaryActionLabel!),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    if (onClearFilters != null)
                      OutlinedButton.icon(
                        onPressed: onClearFilters,
                        icon: const Icon(Icons.filter_alt_off_rounded, size: 15),
                        label: Text(clearFilterLabel ?? 'Clear Filters'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
