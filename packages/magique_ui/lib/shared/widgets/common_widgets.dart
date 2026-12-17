import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';
export 'app_toast.dart';
export 'step_up_pin_dialog.dart';

class MagiqueLogo extends StatelessWidget {
  final double size;
  final bool isDark;
  final bool showText;

  const MagiqueLogo({
    super.key,
    this.size = 36,
    this.isDark = true,
    this.showText = true,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F2038), Color(0xFF1E3A8A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(size * 0.28),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
              BoxShadow(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                blurRadius: 6,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          padding: EdgeInsets.all(size * 0.18),
          child: CustomPaint(
            size: Size(size * 0.64, size * 0.64),
            painter: _MagiqueNetworkMarkPainter(),
          ),
        ),
        if (showText) ...[
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'MAGIQUE',
                style: TextStyle(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                  fontSize: size * 0.44,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                  height: 1.1,
                ),
              ),
              Text(
                'BUSINESS OS',
                style: TextStyle(
                  color: isDark ? const Color(0xFF38BDF8) : AppColors.primaryBlue,
                  fontSize: size * 0.26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.0,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Crisp vector emblem for Magique Group: Interconnected 5-node network forming the iconic 'M'
class _MagiqueNetworkMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 5 Key Nodes of the 'M'
    final p1 = Offset(w * 0.12, h * 0.76); // bottom-left
    final p2 = Offset(w * 0.26, h * 0.22); // top-left peak
    final p3 = Offset(w * 0.50, h * 0.58); // center valley
    final p4 = Offset(w * 0.74, h * 0.22); // top-right peak
    final p5 = Offset(w * 0.88, h * 0.76); // bottom-right

    // Connecting Bridge Lines with vibrant cyan-to-sapphire gradient
    final strokePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF00E5FF), Color(0xFF3B82F6), Color(0xFF60A5FA)],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..strokeWidth = w * 0.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..lineTo(p5.dx, p5.dy);

    canvas.drawPath(path, strokePaint);

    // Node circles with white center accents
    final nodePaint = Paint()
      ..color = const Color(0xFF00E5FF)
      ..style = PaintingStyle.fill;

    final innerDotPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final radius = w * 0.13;
    final innerRadius = w * 0.05;

    for (final p in [p1, p2, p3, p4, p5]) {
      canvas.drawCircle(p, radius, nodePaint);
      canvas.drawCircle(p, innerRadius, innerDotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Logo badge alias for legacy usages
typedef MagiqueLogoBadge = MagiqueLogo;

class ModulePageHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;
  final bool showEyebrow;
  final Widget? trailing;
  final List<Widget>? actions;
  final Color? accentColor;

  const ModulePageHeader({
    super.key,
    this.eyebrow = '',
    required this.title,
    this.subtitle = '',
    this.showEyebrow = false,
    this.trailing,
    this.actions,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? AppColors.primaryBlue;
    final isMobile = Responsive.isMobile(context);
    final hasEyebrow = showEyebrow && eyebrow.trim().isNotEmpty;
    final hasSubtitle = subtitle.trim().isNotEmpty;

    final titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasEyebrow) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.1),
              borderRadius: AppRadius.radiusPill,
              border: Border.all(color: accent.withValues(alpha: 0.22)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    eyebrow.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Text(
          title,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: isMobile ? 20 : 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            height: 1.2,
          ),
        ),
        if (hasSubtitle) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: isMobile ? 12.5 : 13.5,
              height: 1.35,
            ),
          ),
        ],
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 740 || isMobile;

        // Mobile & narrow tablet/desktop: Stack title, trailing, and actions cleanly
        if (isCompact) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                titleColumn,
                if (trailing != null || (actions != null && actions!.isNotEmpty)) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    alignment: WrapAlignment.start,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (trailing != null) trailing!,
                      if (actions != null) ...actions!,
                    ],
                  ),
                ],
              ],
            ),
          );
        }

        // Wide Desktop & Tablet: Header row with title on left, trailing + actions aligned flush right
        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: titleColumn),
              if (trailing != null || (actions != null && actions!.isNotEmpty)) ...[
                const SizedBox(width: 20),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (trailing != null) trailing!,
                    if (actions != null) ...actions!,
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class ModuleScreensBar extends StatelessWidget {
  final List<String> screens;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const ModuleScreensBar({
    super.key,
    required this.screens,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: screens.asMap().entries.map((entry) {
            final idx = entry.key;
            final label = entry.value;
            final isSelected = idx == selectedIndex;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: InkWell(
                onTap: () => onSelected(idx),
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            )
                          ]
                        : null,
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String? label;
  final String? status;
  final Color? color;
  final Color? backgroundColor;

  const StatusBadge({
    super.key,
    this.label,
    this.status,
    this.color,
    this.backgroundColor,
  });

  static String formatStatusText(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'atworkshoprepair' ||
        lower == 'workshoprepair' ||
        lower == 'workshop repair' ||
        lower == 'inrepair' ||
        lower == 'in repair') {
      return 'In Repair';
    }
    if (lower == 'personalcustody' ||
        lower == 'personal custody' ||
        lower == 'withstaff' ||
        lower == 'with staff') {
      return 'With Staff';
    }
    if (lower == 'inuse' || lower == 'in use') {
      return 'In Use';
    }
    if (lower == 'onlocation' ||
        lower == 'on location (gig)' ||
        lower == 'onlocationgig' ||
        lower == 'atevent' ||
        lower == 'at event') {
      return 'At Event';
    }
    if (lower == 'maintenance') {
      return 'In Repair';
    }
    if (lower == 'damaged') {
      return 'Damaged';
    }
    if (lower == 'reserved' || lower == 'booked') {
      return 'Reserved';
    }
    if (lower == 'available' || lower == 'instore' || lower == 'in store') {
      return 'In Store';
    }
    if (lower == 'retired') {
      return 'Retired';
    }
    if (lower == 'pendingactivation' || lower == 'pending activation') {
      return 'Pending';
    }
    if (lower == 'outstanding' || lower == 'unpaid') {
      return 'Unpaid';
    }
    if (lower == 'paid') {
      return 'Paid';
    }
    if (lower == 'overdue') {
      return 'Overdue';
    }
    if (lower == 'partial' || lower == 'partiallypaid' || lower == 'partially paid') {
      return 'Partial';
    }
    // Clean up generic PascalCase
    return raw.replaceAllMapped(RegExp(r'(?<=[a-z])(?=[A-Z])'), (m) => ' ');
  }

  @override
  Widget build(BuildContext context) {
    final raw = label ?? status ?? '';
    final text = formatStatusText(raw);
    Color textColor;
    Color bgColor;

    final lower = raw.toLowerCase();
    if (color != null) {
      textColor = color!;
      bgColor = backgroundColor ?? color!.withValues(alpha: 0.12);
    } else if (lower.contains('locked') ||
        lower.contains('overdue') ||
        lower.contains('unpaid') ||
        lower.contains('outstanding') ||
        lower.contains('repair') ||
        lower.contains('maintenance') ||
        lower.contains('out of stock') ||
        lower.contains('rejected') ||
        lower.contains('damaged') ||
        lower.contains('retired') ||
        lower.contains('cancelled')) {
      textColor = AppColors.dangerRed;
      bgColor = AppColors.dangerRedBg;
    } else if (lower.contains('active') ||
        lower.contains('available') ||
        lower.contains('in store') ||
        lower.contains('instore') ||
        lower.contains('paid') && !lower.contains('unpaid') && !lower.contains('partial') ||
        lower.contains('verified') ||
        lower.contains('approved') ||
        lower.contains('ready') ||
        lower.contains('clean') ||
        lower.contains('served') ||
        lower.contains('completed') ||
        lower.contains('returned')) {
      textColor = AppColors.successGreen;
      bgColor = AppColors.successGreenBg;
    } else if (lower.contains('reserved') ||
        lower.contains('booked') ||
        lower.contains('pending') ||
        lower.contains('sent') ||
        lower.contains('transit') ||
        lower.contains('custody') ||
        lower.contains('with staff') ||
        lower.contains('withstaff') ||
        lower.contains('in use') ||
        lower.contains('inuse') ||
        lower.contains('on location') ||
        lower.contains('onlocation') ||
        lower.contains('at event') ||
        lower.contains('atevent') ||
        lower.contains('partial') ||
        lower.contains('waiting') ||
        lower.contains('draft') ||
        lower.contains('proforma') ||
        lower.contains('pro-forma')) {
      textColor = AppColors.warningAmber;
      bgColor = AppColors.warningAmberBg;
    } else {
      textColor = AppColors.textSecondary;
      bgColor = AppColors.subtleSurface;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: textColor.withValues(alpha: 0.3), width: 0.8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Unified, standard enterprise tag badge used across all screens
class AssetTagBadge extends StatelessWidget {
  final String tag;
  final double fontSize;

  const AssetTagBadge({
    super.key,
    required this.tag,
    this.fontSize = 11,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: AppColors.primaryBlueTint,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.25)),
      ),
      child: Text(
        tag,
        style: TextStyle(
          color: AppColors.primaryBlue,
          fontWeight: FontWeight.w800,
          fontSize: fontSize,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class ActionIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? color;

  const ActionIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: (color ?? AppColors.textSecondary).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 16,
            color: color ?? AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class SearchInputBar extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFilterTap;

  const SearchInputBar({
    super.key,
    required this.hint,
    required this.onChanged,
    this.onFilterTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: TextField(
        onChanged: onChanged,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
          prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.textMuted),
          suffixIcon: onFilterTap != null
              ? IconButton(
                  icon: const Icon(Icons.tune, size: 16, color: AppColors.primaryBlue),
                  onPressed: onFilterTap,
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}

class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.primaryBlueTint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: AppColors.primaryBlue),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add, size: 16),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Standard Executive / Tab Metric Card
class KpiMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final Color? subtitleColor;
  final bool featured;
  final Widget? trailing;

  const KpiMetricCard({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    this.subtitleColor,
    this.featured = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: featured ? iconColor.withValues(alpha: 0.5) : AppColors.borderLight,
          width: featured ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: featured ? iconColor.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.02),
            blurRadius: featured ? 8 : 4,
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
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle != null && subtitle!.isNotEmpty)
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: subtitleColor ?? AppColors.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}
