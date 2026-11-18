import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import 'common_widgets.dart';

class AppSidebar extends StatelessWidget {
  final AppState state;
  final VoidCallback? onCloseDrawer;

  const AppSidebar({
    super.key,
    required this.state,
    this.onCloseDrawer,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final persona = state.currentPersona;

    return Container(
      width: 260,
      color: AppColors.sidebarBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Logo & App Title
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 16, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const MagiqueLogoBadge(size: 36, isDark: true),
                if (onCloseDrawer != null)
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    onPressed: onCloseDrawer,
                  ),
              ],
            ),
          ),

          // 2. Workspace Selector
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.sidebarCardBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.sidebarBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'MG',
                      style: TextStyle(
                        color: AppColors.cyanAccent,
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
                          s.workspaceTitle,
                          style: const TextStyle(
                            color: AppColors.sidebarTextMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const Text(
                          'Magique Group',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.unfold_more, color: AppColors.sidebarTextMuted, size: 16),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // 3. Demo Role Switcher Card
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.sidebarCardBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.sidebarBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.shield_outlined, color: AppColors.cyanAccent, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        s.switchDemoRole,
                        style: const TextStyle(
                          color: AppColors.sidebarTextMuted,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<UserRole>(
                        value: state.currentRole,
                        isExpanded: true,
                        icon: const Icon(Icons.arrow_drop_down, color: AppColors.textPrimary, size: 20),
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                        dropdownColor: Colors.white,
                        onChanged: (newRole) {
                          if (newRole != null) {
                            state.switchRole(newRole);
                          }
                        },
                        items: UserRole.values.map((role) {
                          final p = state.personas[role]!;
                          return DropdownMenuItem<UserRole>(
                            value: role,
                            child: Text(
                              p.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.previewPermissions,
                    style: const TextStyle(
                      color: AppColors.sidebarTextMuted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 4. Main Menu Section
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Text(
              s.mainMenuHeader,
              style: const TextStyle(
                color: AppColors.sidebarTextMuted,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              children: [
                _buildNavItem(
                  module: AppModule.systemHub,
                  icon: Icons.home_rounded,
                  label: s.menuSystemHub,
                ),
                _buildNavItem(
                  module: AppModule.executiveDashboard,
                  icon: Icons.trending_up_rounded,
                  label: s.menuExecutiveDashboard,
                ),
                _buildNavItem(
                  module: AppModule.assetManagement,
                  icon: Icons.inventory_2_outlined,
                  label: s.menuAssetManagement,
                ),
                _buildNavItem(
                  module: AppModule.barInventory,
                  icon: Icons.local_bar_outlined,
                  label: s.menuBarStock,
                ),
                _buildNavItem(
                  module: AppModule.invoiceManagement,
                  icon: Icons.receipt_long_outlined,
                  label: s.menuInvoices,
                  badgeText: s.badgeSoon,
                ),
                _buildNavItem(
                  module: AppModule.usersAccess,
                  icon: Icons.admin_panel_settings_outlined,
                  label: s.menuUsersAccess,
                ),
                _buildNavItem(
                  module: AppModule.settings,
                  icon: Icons.settings_outlined,
                  label: s.menuSettings,
                ),
              ],
            ),
          ),

          // 5. Security Status Footer
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.sidebarCardBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.sidebarBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_outlined, color: AppColors.cyanAccent, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.securityStatusTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          s.securityStatusSub,
                          style: const TextStyle(
                            color: AppColors.sidebarTextMuted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.successGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 6. User Profile Card
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.sidebarCardBg,
                borderRadius: BorderRadius.circular(10),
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
    String? badgeText,
  }) {
    if (!state.currentPersona.authorizedModules.contains(module)) {
      return const SizedBox.shrink();
    }

    final isSelected = state.activeModule == module;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Material(
        color: isSelected ? AppColors.primaryBlue : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () {
            state.navigateToModule(module);
            onCloseDrawer?.call();
          },
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: isSelected ? Colors.white : AppColors.sidebarTextMuted,
                  size: 19,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isSelected ? Colors.white : AppColors.sidebarTextMuted,
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (badgeText != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.dangerRed,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badgeText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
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
