import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import '../../core/theme/app_theme.dart';

/// Deprecated: Redundant horizontal navigation strip removed in favor of the
/// collapsible [AppSidebar] and mobile drawer. Preserved as deprecated for
/// backward compatibility and regression testing.
@Deprecated('Removed from MainShell to eliminate duplicate module navigation')
class ModuleSubNav extends StatelessWidget {
  final AppState state;

  const ModuleSubNav({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);

    final items = <_NavDef>[
      _NavDef(AppModule.systemHub, Icons.home_rounded, s.menuSystemHub),
      _NavDef(AppModule.executiveDashboard, Icons.insights_rounded, s.menuExecutiveDashboard),
      _NavDef(AppModule.assetManagement, Icons.inventory_2_outlined, s.menuAssetManagement),
      _NavDef(AppModule.barInventory, Icons.local_bar_outlined, s.menuBarStock),
      _NavDef(AppModule.invoiceManagement, Icons.receipt_long_outlined, s.menuInvoices, badge: s.badgeSoon),
      _NavDef(AppModule.usersAccess, Icons.admin_panel_settings_outlined, s.menuUsersAccess),
      _NavDef(AppModule.settings, Icons.settings_outlined, s.menuSettings),
    ].where((d) => state.currentPersona.authorizedModules.contains(d.module)).toList();

    return Container(
      height: 44,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF0E1F38),
            AppColors.sidebarCardBg,
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        border: Border(bottom: BorderSide(color: AppColors.sidebarBorder)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            for (final d in items) _NavTab(def: d, selected: state.activeModule == d.module, state: state),
          ],
        ),
      ),
    );
  }
}

class _NavDef {
  final AppModule module;
  final IconData icon;
  final String label;
  final String? badge;
  const _NavDef(this.module, this.icon, this.label, {this.badge});
}

class _NavTab extends StatelessWidget {
  final _NavDef def;
  final bool selected;
  final AppState state;

  const _NavTab({required this.def, required this.selected, required this.state});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => state.navigateToModule(def.module),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryBlue.withValues(alpha: 0.22) : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.cyanAccent : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              def.icon,
              size: 17,
              color: selected ? AppColors.cyanAccent : AppColors.sidebarTextMuted,
            ),
            const SizedBox(width: 8),
            Text(
              def.label,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.sidebarTextMuted,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (def.badge != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryBlue, AppColors.purpleAccent],
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  def.badge!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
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
