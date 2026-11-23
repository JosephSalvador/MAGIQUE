import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import 'common_widgets.dart';

class AppSidebar extends StatelessWidget {
  final AppState state;
  final bool isCollapsed;
  final VoidCallback? onToggleCollapse;
  final VoidCallback? onCloseDrawer;

  const AppSidebar({
    super.key,
    required this.state,
    this.isCollapsed = false,
    this.onToggleCollapse,
    this.onCloseDrawer,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final persona = state.currentPersona;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF071120), // Deep midnight navy
            Color(0xFF0E1F38), // Rich slate navy
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        border: Border(
          right: BorderSide(color: AppColors.sidebarBorder, width: 1),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Prevents mid-animation RenderFlex overflow while width animates 72 <-> 256
          final effectiveCollapsed = isCollapsed || constraints.maxWidth < 190;
          return _buildSidebarBody(context, s, persona, effectiveCollapsed);
        },
      ),
    );
  }

  Widget _buildSidebarBody(
    BuildContext context,
    AppStrings s,
    RolePersona persona,
    bool collapsed,
  ) {
    return SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Logo Header & Collapse / Close Control
            Padding(
              padding: EdgeInsets.fromLTRB(
                collapsed ? 12 : 18,
                16,
                collapsed ? 12 : 12,
                14,
              ),
              child: collapsed
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => state.navigateToModule(AppModule.systemHub),
                          borderRadius: BorderRadius.circular(10),
                          child: const MagiqueLogoBadge(size: 36, showText: false, isDark: true),
                        ),
                        if (onToggleCollapse != null) ...[
                          const SizedBox(height: 10),
                          Tooltip(
                            message: state.isSwahili ? 'Panua menyu' : 'Expand sidebar',
                            child: InkWell(
                              onTap: onToggleCollapse,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: 34,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                                ),
                                child: const Icon(
                                  Icons.keyboard_double_arrow_right_rounded,
                                  color: AppColors.sidebarTextMuted,
                                  size: 16,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              state.navigateToModule(AppModule.systemHub);
                              onCloseDrawer?.call();
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: const MagiqueLogoBadge(size: 34, isDark: true),
                          ),
                        ),
                        if (onCloseDrawer != null)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                            tooltip: state.isSwahili ? 'Funga' : 'Close',
                            onPressed: onCloseDrawer,
                            visualDensity: VisualDensity.compact,
                          )
                        else if (onToggleCollapse != null)
                          Tooltip(
                            message: state.isSwahili ? 'Kunja menyu' : 'Collapse sidebar',
                            child: InkWell(
                              onTap: onToggleCollapse,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                                ),
                                child: const Icon(
                                  Icons.keyboard_double_arrow_left_rounded,
                                  color: AppColors.sidebarTextMuted,
                                  size: 16,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),

            Divider(height: 1, color: Colors.white.withValues(alpha: 0.07)),

            // 2. Main Navigation Menu (Starts Immediately)
            if (!collapsed)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                child: Text(
                  s.mainMenuHeader,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.42),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              )
            else
              const SizedBox(height: 10),

            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: collapsed ? 10 : 12, vertical: 4),
                children: [
                  _buildNavItem(
                    module: AppModule.systemHub,
                    icon: Icons.home_rounded,
                    label: s.menuSystemHub,
                    collapsed: collapsed,
                  ),
                  _buildNavItem(
                    module: AppModule.executiveDashboard,
                    icon: Icons.trending_up_rounded,
                    label: s.menuExecutiveDashboard,
                    collapsed: collapsed,
                  ),
                  _buildNavItem(
                    module: AppModule.assetManagement,
                    icon: Icons.inventory_2_outlined,
                    label: s.menuAssetManagement,
                    collapsed: collapsed,
                  ),
                  _buildNavItem(
                    module: AppModule.barInventory,
                    icon: Icons.local_bar_outlined,
                    label: s.menuBarStock,
                    collapsed: collapsed,
                  ),
                  _buildNavItem(
                    module: AppModule.invoiceManagement,
                    icon: Icons.receipt_long_outlined,
                    label: s.menuInvoices,
                    collapsed: collapsed,
                  ),
                  _buildNavItem(
                    module: AppModule.usersAccess,
                    icon: Icons.admin_panel_settings_outlined,
                    label: s.menuUsersAccess,
                    collapsed: collapsed,
                  ),
                  _buildNavItem(
                    module: AppModule.settings,
                    icon: Icons.settings_outlined,
                    label: s.menuSettings,
                    collapsed: collapsed,
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: Colors.white.withValues(alpha: 0.07)),

            // 3. Compact User Profile Footer
            Padding(
              padding: EdgeInsets.all(collapsed ? 10 : 12),
              child: collapsed
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Tooltip(
                          message: '${persona.name}\n${persona.title}',
                          child: CircleAvatar(
                            radius: 17,
                            backgroundColor: AppColors.primaryBlue,
                            child: Text(
                              persona.initials,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        IconButton(
                          icon: const Icon(Icons.logout_rounded, color: AppColors.sidebarTextMuted, size: 17),
                          onPressed: () => state.logout(),
                          tooltip: s.signOutTooltip,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      decoration: BoxDecoration(
                        color: AppColors.sidebarCardBg.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.primaryBlue,
                            child: Text(
                              persona.initials,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  persona.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  persona.title,
                                  style: const TextStyle(
                                    color: AppColors.sidebarTextMuted,
                                    fontSize: 10,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.logout_rounded, color: AppColors.sidebarTextMuted, size: 16),
                            onPressed: () => state.logout(),
                            tooltip: s.signOutTooltip,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      );
  }

  Widget _buildNavItem({
    required AppModule module,
    required IconData icon,
    required String label,
    required bool collapsed,
  }) {
    if (!state.currentPersona.authorizedModules.contains(module)) {
      return const SizedBox.shrink();
    }

    final isSelected = state.activeModule == module;

    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Tooltip(
          message: label,
          preferBelow: false,
          child: Material(
            color: isSelected ? AppColors.primaryBlue.withValues(alpha: 0.24) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () {
                state.navigateToModule(module);
                onCloseDrawer?.call();
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.cyanAccent.withValues(alpha: 0.35)
                        : Colors.transparent,
                  ),
                ),
                child: Icon(
                  icon,
                  color: isSelected ? AppColors.cyanAccent : AppColors.sidebarTextMuted,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: isSelected ? AppColors.primaryBlue.withValues(alpha: 0.22) : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: () {
            state.navigateToModule(module);
            onCloseDrawer?.call();
          },
          borderRadius: BorderRadius.circular(9),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border.all(
                color: isSelected
                    ? AppColors.cyanAccent.withValues(alpha: 0.25)
                    : Colors.transparent,
                width: 1,
              ),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.cyanAccent : Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  icon,
                  color: isSelected ? AppColors.cyanAccent : AppColors.sidebarTextMuted,
                  size: 18,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isSelected ? Colors.white : AppColors.sidebarTextMuted,
                      fontSize: 12.8,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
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
