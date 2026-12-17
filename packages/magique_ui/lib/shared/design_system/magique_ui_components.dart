// Magique Enterprise UI Component Library
// Standardized Atomic & Molecular components for international level enterprise software.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../widgets/common_widgets.dart';

export 'magique_data_table.dart';
export 'magique_detail_drawer.dart';
export 'panels/panels.dart';
export 'enterprise_styles.dart';

enum MagiqueButtonVariant { primary, secondary, danger, ghost }

class MagiqueButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final MagiqueButtonVariant variant;
  final bool isLoading;
  final bool isFullWidth;
  final EdgeInsets? padding;

  const MagiqueButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = MagiqueButtonVariant.primary,
    this.isLoading = false,
    this.isFullWidth = false,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    BorderSide borderSide = BorderSide.none;

    switch (variant) {
      case MagiqueButtonVariant.primary:
        bg = AppColors.primaryBlue;
        fg = Colors.white;
        break;
      case MagiqueButtonVariant.secondary:
        bg = Colors.white;
        fg = AppColors.textPrimary;
        borderSide = const BorderSide(color: AppColors.borderLight, width: 1.2);
        break;
      case MagiqueButtonVariant.danger:
        bg = AppColors.dangerRed;
        fg = Colors.white;
        break;
      case MagiqueButtonVariant.ghost:
        bg = Colors.transparent;
        fg = AppColors.textPrimary;
        break;
    }

    final buttonStyle = ElevatedButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      elevation: 0,
      side: borderSide,
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
    );

    Widget content = Row(
      mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ] else if (icon != null) ...[
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: AppSpacing.sm),
        ],
        Text(
          label,
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            letterSpacing: 0.1,
          ),
        ),
      ],
    );

    if (isFullWidth) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          style: buttonStyle,
          onPressed: isLoading ? null : onPressed,
          child: content,
        ),
      );
    }

    return ElevatedButton(
      style: buttonStyle,
      onPressed: isLoading ? null : onPressed,
      child: content,
    );
  }
}

/// Traffic-light semantic color tiers shared across all Magique apps.
enum TrafficLightTone { green, amber, red }

extension TrafficLightToneColors on TrafficLightTone {
  Color get foreground {
    switch (this) {
      case TrafficLightTone.green:
        return AppColors.successGreen;
      case TrafficLightTone.amber:
        return AppColors.warningAmber;
      case TrafficLightTone.red:
        return AppColors.dangerRed;
    }
  }

  Color get background {
    switch (this) {
      case TrafficLightTone.green:
        return AppColors.successGreenBg;
      case TrafficLightTone.amber:
        return AppColors.warningAmberBg;
      case TrafficLightTone.red:
        return AppColors.dangerRedBg;
    }
  }
}

/// Canonical Magique status badge delegating to [StatusBadge]
class MagiqueStatusBadge extends StatelessWidget {
  final String status;
  final Color? color;
  final Color? backgroundColor;

  const MagiqueStatusBadge({
    super.key,
    required this.status,
    this.color,
    this.backgroundColor,
  });

  /// Creates a badge strictly styled with traffic-light semantic colors.
  factory MagiqueStatusBadge.trafficLight({
    Key? key,
    required String status,
    required TrafficLightTone tone,
  }) {
    return MagiqueStatusBadge(
      key: key,
      status: status,
      color: tone.foreground,
      backgroundColor: tone.background,
    );
  }

  /// Resolves a [TrafficLightTone] for common operational/billing/bar states.
  static TrafficLightTone toneForStatus(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.contains('locked') ||
        lower.contains('overdue') ||
        lower.contains('imechelewa') ||
        lower.contains('unpaid') ||
        lower.contains('haijalipwa') ||
        lower.contains('outstanding') ||
        lower.contains('repair') ||
        lower.contains('maintenance') ||
        lower.contains('matengenezo') ||
        lower.contains('rejected') ||
        lower.contains('damaged') ||
        lower.contains('out of stock') ||
        lower.contains('offline') ||
        lower.contains('retired') ||
        lower.contains('cancelled')) {
      return TrafficLightTone.red;
    }
    if (lower.contains('partial') ||
        lower.contains('nusu') ||
        lower.contains('waiting') ||
        lower.contains('pending') ||
        lower.contains('inasubiri') ||
        lower.contains('low') ||
        lower.contains('dirty') ||
        lower.contains('safisha') ||
        lower.contains('kwenye kazi') ||
        lower.contains('kwa mfanyakazi')) {
      return TrafficLightTone.amber;
    }
    if ((lower.contains('active') && !lower.contains('inactive')) ||
        lower.contains('available') ||
        lower.contains('in store') ||
        lower.contains('instore') ||
        lower.contains('kipo stoo') ||
        (lower.contains('paid') && !lower.contains('unpaid') && !lower.contains('partial')) ||
        lower.contains('imelipwa') ||
        lower.contains('ready') ||
        lower.contains('tayari') ||
        lower.contains('served') ||
        (lower.contains('clean') && !lower.contains('unclean')) ||
        lower.contains('safi') ||
        lower.contains('online') ||
        lower.contains('mkondoni') ||
        lower.contains('approved') ||
        lower.contains('verified') ||
        lower.contains('completed') ||
        lower.contains('returned')) {
      return TrafficLightTone.green;
    }
    return TrafficLightTone.amber;
  }

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      status: status,
      color: color,
      backgroundColor: backgroundColor,
    );
  }
}

/// Touch-friendly quick count stepper (`minHeight: 48`) with `-` / `+` buttons
/// and optional quick preset chips (e.g. `[1, 5, 12]`).
class MagiqueQuickStepper extends StatefulWidget {
  final int value;
  final int min;
  final int? max;
  final int step;
  final ValueChanged<int> onChanged;
  final List<int> presets;
  final bool additivePresets;
  final String? label;
  final String? unitLabel;
  final String presetSuffix;

  const MagiqueQuickStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max,
    this.step = 1,
    this.presets = const [],
    this.additivePresets = true,
    this.label,
    this.unitLabel,
    this.presetSuffix = '',
  });

  @override
  State<MagiqueQuickStepper> createState() => _MagiqueQuickStepperState();
}

class _MagiqueQuickStepperState extends State<MagiqueQuickStepper> {
  late final TextEditingController _ctrl;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.value}');
    _focusNode = FocusNode()
      ..addListener(() {
        if (_focusNode.hasFocus) {
          _ctrl.selection = TextSelection(baseOffset: 0, extentOffset: _ctrl.text.length);
        } else {
          final parsed = int.tryParse(_ctrl.text.trim()) ?? widget.min;
          final clamped = _clamp(parsed);
          if (_ctrl.text != '$clamped') {
            _ctrl.text = '$clamped';
          }
          if (clamped != widget.value) {
            widget.onChanged(clamped);
          }
        }
      });
  }

  @override
  void didUpdateWidget(covariant MagiqueQuickStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && !_focusNode.hasFocus) {
      _ctrl.text = '${widget.value}';
    } else if (oldWidget.value != widget.value && _ctrl.text != '${widget.value}') {
      _ctrl.text = '${widget.value}';
      _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  int _clamp(int candidate) {
    final lower = candidate < widget.min ? widget.min : candidate;
    if (widget.max != null && lower > widget.max!) return widget.max!;
    return lower;
  }

  @override
  Widget build(BuildContext context) {
    final canDecrement = widget.value > widget.min;
    final canIncrement = widget.max == null || widget.value < widget.max!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null && widget.label!.trim().isNotEmpty) ...[
          Text(
            widget.label!,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: AppRadius.radiusMd,
            border: Border.all(color: AppColors.borderLight, width: 1.2),
          ),
          child: Row(
            children: [
              _StepperButton(
                icon: Icons.remove_rounded,
                enabled: canDecrement,
                onTap: () => widget.onChanged(_clamp(widget.value - widget.step)),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: TextField(
                          controller: _ctrl,
                          focusNode: _focusNode,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: AppTypography.tabularStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 8),
                          ),
                          onChanged: (raw) {
                            final parsed = int.tryParse(raw.trim());
                            if (parsed != null) {
                              widget.onChanged(_clamp(parsed));
                            }
                          },
                        ),
                      ),
                      if (widget.unitLabel != null && widget.unitLabel!.trim().isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Text(
                          widget.unitLabel!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              _StepperButton(
                icon: Icons.add_rounded,
                enabled: canIncrement,
                isPrimary: true,
                onTap: () => widget.onChanged(_clamp(widget.value + widget.step)),
              ),
            ],
          ),
        ),
        if (widget.presets.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ...widget.presets.map((preset) {
                final nextValue = widget.additivePresets ? _clamp(widget.value + preset) : _clamp(preset);
                final isSelected = !widget.additivePresets && widget.value == preset;
                final chipText = widget.additivePresets ? '+$preset${widget.presetSuffix}' : '$preset${widget.presetSuffix}';
                return InkWell(
                  onTap: () => widget.onChanged(nextValue),
                  borderRadius: AppRadius.radiusPill,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primaryBlueTint : AppColors.subtleSurface,
                      borderRadius: AppRadius.radiusPill,
                      border: Border.all(
                        color: isSelected ? AppColors.primaryBlue : AppColors.borderLight,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          chipText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? AppColors.primaryBlue : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              if (widget.additivePresets && widget.value > widget.min)
                InkWell(
                  onTap: () => widget.onChanged(widget.min),
                  borderRadius: AppRadius.radiusPill,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.dangerRedBg,
                      borderRadius: AppRadius.radiusPill,
                      border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.3)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '0',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.dangerRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final bool isPrimary;
  final VoidCallback onTap;

  const _StepperButton({
    required this.icon,
    required this.enabled,
    this.isPrimary = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = !enabled
        ? AppColors.subtleSurface
        : (isPrimary ? AppColors.primaryBlueTint : AppColors.subtleSurface);
    final fg = !enabled
        ? AppColors.textMuted.withValues(alpha: 0.45)
        : (isPrimary ? AppColors.primaryBlue : AppColors.textPrimary);

    return Material(
      color: bg,
      borderRadius: AppRadius.radiusMd,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: AppRadius.radiusMd,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, size: 22, color: fg),
        ),
      ),
    );
  }
}

class MagiqueCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final VoidCallback? onTap;
  final Border? border;
  final Color? backgroundColor;

  const MagiqueCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.border,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final cardContent = Container(
      padding: padding ?? AppSpacing.paddingBase,
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.white,
        borderRadius: AppRadius.radiusLg,
        border: border ?? Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: child,
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: AppRadius.radiusLg,
        child: cardContent,
      );
    }

    return cardContent;
  }
}

class MagiqueMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final Widget? trailing;

  const MagiqueMetricCard({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return MagiqueCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: AppRadius.radiusMd,
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          if (subtitle != null) ...[
            Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class MagiqueBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color? backgroundColor;
  final IconData? icon;

  const MagiqueBadge({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs + 1),
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.1),
        borderRadius: AppRadius.radiusXs,
        border: Border.all(color: color.withValues(alpha: 0.25), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class MagiqueSegmentedItem {
  final String label;
  final IconData? icon;
  final int? count;
  final Color? countBadgeColor;

  const MagiqueSegmentedItem({
    required this.label,
    this.icon,
    this.count,
    this.countBadgeColor,
  });
}

class MagiqueSegmentedControl extends StatelessWidget {
  final List<MagiqueSegmentedItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const MagiqueSegmentedControl({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderLight, width: 1.2),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              _SegmentPill(
                item: items[i],
                isSelected: i == selectedIndex,
                onTap: () => onSelected(i),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  final MagiqueSegmentedItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _SegmentPill({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.radiusMd,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: AppRadius.radiusMd,
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
          border: isSelected
              ? Border.all(color: AppColors.borderLight, width: 1)
              : Border.all(color: Colors.transparent, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item.icon != null) ...[
              Icon(
                item.icon,
                size: 15,
                color: isSelected ? AppColors.primaryBlue : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              item.label,
              style: TextStyle(
                color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                fontSize: 12.8,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (item.count != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (item.countBadgeColor ?? AppColors.primaryBlue).withValues(alpha: 0.12)
                      : AppColors.borderLight.withValues(alpha: 0.6),
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  '${item.count}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: isSelected
                        ? (item.countBadgeColor ?? AppColors.primaryBlue)
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Enterprise Interactive KPI Card
/// Displays key metric and acts as a single-click filter toggle for the workspace below it.
class MagiqueInteractiveKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final bool isSelected;
  final VoidCallback onTap;
  final String? badgeText;
  final Color? badgeColor;

  const MagiqueInteractiveKpiCard({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.isSelected,
    required this.onTap,
    this.badgeText,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.radiusLg,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? Theme.of(context).colorScheme.surface
              : Colors.white,
          borderRadius: AppRadius.radiusLg,
          border: Border.all(
            color: isSelected
                ? iconColor
                : (Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF1E3A5F)
                    : AppColors.borderLight),
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: iconColor.withValues(alpha: 0.14),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: AppRadius.radiusMd,
                  ),
                  child: Icon(icon, color: iconColor, size: 18),
                ),
                if (isSelected)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.12),
                      borderRadius: AppRadius.radiusPill,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_rounded, size: 11, color: iconColor),
                        const SizedBox(width: 3),
                        Text(
                          'ACTIVE',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: iconColor,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (badgeText != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: (badgeColor ?? AppColors.dangerRed).withValues(alpha: 0.12),
                      borderRadius: AppRadius.radiusPill,
                    ),
                    child: Text(
                      badgeText!,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: badgeColor ?? AppColors.dangerRed,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Theme.of(context).colorScheme.onSurface
                    : AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Theme.of(context).colorScheme.onSurface
                    : AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (subtitle != null && subtitle!.isNotEmpty)
              Text(
                subtitle!,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
  }
}

/// Responsive 4-card interactive KPI strip that adapts to its actual parent container width
/// (responds smoothly to desktop sidebar collapse/expand, tablet split views, and mobile).
class MagiqueInteractiveKpiStrip extends StatelessWidget {
  final List<MagiqueInteractiveKpiCard> cards;

  const MagiqueInteractiveKpiStrip({
    super.key,
    required this.cards,
  });

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        // Wide container (>= 900px available): single row of all cards with equal heights
        if (width >= 900) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.md),
                  Expanded(child: cards[i]),
                ],
              ],
            ),
          );
        }

        // Tablet & narrow desktop (>= 520px available): clean 2-column grid
        if (width >= 520) {
          final rows = <Widget>[];
          for (int i = 0; i < cards.length; i += 2) {
            if (i > 0) rows.add(const SizedBox(height: AppSpacing.md));
            rows.add(
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[i]),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: i + 1 < cards.length ? cards[i + 1] : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          );
        }

        // Mobile (< 520px): Touch-friendly horizontal scroll carousel with peeking next card
        final cardWidth = (width * 0.76).clamp(210.0, 250.0);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: cardWidth,
                    child: cards[i],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
