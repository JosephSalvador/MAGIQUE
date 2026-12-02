// Magique Enterprise 5-Panel Architecture: Panel 2 (Left Panel)
// Responsibility: Navigation Hierarchy, Domain Modules & Faceted Scope Filters

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import 'panel_contracts.dart';

class MagiqueLeftPanel extends StatelessWidget {
  final LeftPanelMode mode;
  final List<PanelNavItem> items;
  final Widget? header;
  final Widget? footer;
  final VoidCallback? onToggleCollapse;
  final String appTitle;
  final String appSubtitle;
  final bool isSwahili;

  const MagiqueLeftPanel({
    super.key,
    required this.mode,
    required this.items,
    this.header,
    this.footer,
    this.onToggleCollapse,
    this.appTitle = 'MAGIQUE',
    this.appSubtitle = 'BUSINESS OS',
    this.isSwahili = false,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = mode == LeftPanelMode.compactRail;
    final width = isCompact ? 68.0 : 248.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: width,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          right: BorderSide(color: AppColors.borderLight, width: 1.2),
        ),
      ),
      child: Column(
        children: [
          // 1. Panel Header (Branding & Logo)
          if (header != null)
            header!
          else
            _buildDefaultHeader(isCompact),

          const Divider(height: 1, thickness: 1, color: AppColors.borderLight),

          // 2. Navigation Item List
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.symmetric(
                vertical: 12,
                horizontal: isCompact ? 6 : 10,
              ),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 4),
              itemBuilder: (context, index) {
                final item = items[index];
                return _buildNavItem(context, item, isCompact);
              },
            ),
          ),

          // 3. Panel Footer (Version & Collapse Toggle)
          const Divider(height: 1, thickness: 1, color: AppColors.borderLight),
          if (footer != null)
            footer!
          else
            _buildDefaultFooter(isCompact),
        ],
      ),
    );
  }

  Widget _buildDefaultHeader(bool isCompact) {
    if (isCompact) {
      return Container(
        height: 60,
        alignment: Alignment.center,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primaryBlue,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryBlue.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const Text(
            'M',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
        ),
      );
    }

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.primaryBlue,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryBlue.withOpacity(0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Text(
              'M',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appTitle,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  letterSpacing: 1.2,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                appSubtitle,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 9.5,
                  letterSpacing: 0.8,
                  color: AppColors.primaryBlue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, PanelNavItem item, bool isCompact) {
    final activeBg = AppColors.primaryBlue.withOpacity(0.08);
    final activeFg = AppColors.primaryBlue;
    final inactiveFg = AppColors.textPrimary;

    if (isCompact) {
      return Tooltip(
        message: item.label,
        waitDuration: const Duration(milliseconds: 300),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: item.onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: item.isSelected ? activeBg : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: item.isSelected
                    ? Border.all(color: AppColors.primaryBlue.withOpacity(0.3), width: 1.2)
                    : null,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    item.isSelected ? (item.activeIcon ?? item.icon) : item.icon,
                    size: 20,
                    color: item.isSelected ? activeFg : inactiveFg,
                  ),
                  if (item.badgeCount != null && item.badgeCount! > 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: item.badgeColor ?? AppColors.dangerRed,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(minWidth: 8, minHeight: 8),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: item.isSelected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: item.isSelected
                ? Border.all(color: AppColors.primaryBlue.withOpacity(0.2), width: 1.2)
                : null,
          ),
          child: Row(
            children: [
              Icon(
                item.isSelected ? (item.activeIcon ?? item.icon) : item.icon,
                size: 18,
                color: item.isSelected ? activeFg : AppColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: item.isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: item.isSelected ? activeFg : inactiveFg,
                  ),
                ),
              ),
              if (item.badgeCount != null && item.badgeCount! > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: item.badgeColor ?? AppColors.primaryBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${item.badgeCount}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDefaultFooter(bool isCompact) {
    if (isCompact) {
      return Container(
        height: 48,
        alignment: Alignment.center,
        child: IconButton(
          icon: const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textSecondary),
          tooltip: isSwahili ? 'Panua' : 'Expand Sidebar',
          onPressed: onToggleCollapse,
        ),
      );
    }

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'MBOS v2.0-PROD',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
              ),
            ),
          ),
          if (onToggleCollapse != null)
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded, size: 20, color: AppColors.textSecondary),
              tooltip: isSwahili ? 'Kunja' : 'Collapse Sidebar',
              onPressed: onToggleCollapse,
            ),
        ],
      ),
    );
  }
}
