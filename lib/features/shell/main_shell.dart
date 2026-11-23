import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_sidebar.dart';
import '../../shared/widgets/top_header_bar.dart';
import '../assets/asset_management_screen.dart';
import '../bar/bar_inventory_screen.dart';
import '../executive/executive_dashboard_screen.dart';
import '../hub/system_hub_screen.dart';
import '../invoices/invoice_management_screen.dart';
import '../settings/settings_screen.dart';
import '../users/users_access_screen.dart';

class MainShell extends StatefulWidget {
  final AppState state;

  const MainShell({super.key, required this.state});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isSidebarCollapsed = false;

  void _toggleSidebarCollapse() {
    setState(() => _isSidebarCollapsed = !_isSidebarCollapsed);
  }

  @override
  Widget build(BuildContext context) {
    // Persistent collapsible sidebar on Desktop (>= 1024px), slide-out drawer on Tablet & Mobile
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth >= 1024;
    final isMobile = screenWidth < 768;

    return Scaffold(
      key: _scaffoldKey,
      drawer: isDesktop
          ? null
          : Drawer(
              width: 276,
              child: AppSidebar(
                state: widget.state,
                onCloseDrawer: () => Navigator.of(context).pop(),
              ),
            ),
      bottomNavigationBar: isMobile
          ? Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.borderLight, width: 1.2)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 10,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: _MobileBarItem(
                          icon: Icons.home_rounded,
                          label: 'Hub',
                          isSelected: widget.state.activeModule == AppModule.systemHub,
                          onTap: () => widget.state.setActiveModule(AppModule.systemHub),
                        ),
                      ),
                      Expanded(
                        child: _MobileBarItem(
                          icon: Icons.inventory_2_outlined,
                          activeIcon: Icons.inventory_2_rounded,
                          label: widget.state.isSwahili ? 'Vifaa' : 'Assets',
                          isSelected: widget.state.activeModule == AppModule.assetManagement,
                          onTap: () => widget.state.setActiveModule(AppModule.assetManagement),
                        ),
                      ),
                      Expanded(
                        child: _MobileBarItem(
                          icon: Icons.receipt_long_outlined,
                          activeIcon: Icons.receipt_long_rounded,
                          label: widget.state.isSwahili ? 'Ankara' : 'Invoices',
                          isSelected: widget.state.activeModule == AppModule.invoiceManagement,
                          onTap: () => widget.state.setActiveModule(AppModule.invoiceManagement),
                        ),
                      ),
                      Expanded(
                        child: _MobileBarItem(
                          icon: Icons.local_bar_outlined,
                          activeIcon: Icons.local_bar_rounded,
                          label: widget.state.isSwahili ? 'Baa' : 'Bar Stock',
                          isSelected: widget.state.activeModule == AppModule.barInventory,
                          onTap: () => widget.state.setActiveModule(AppModule.barInventory),
                        ),
                      ),
                      Expanded(
                        child: _MobileBarItem(
                          icon: Icons.menu_rounded,
                          label: widget.state.isSwahili ? 'Zaidi' : 'More',
                          isSelected: false,
                          onTap: () => _scaffoldKey.currentState?.openDrawer(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
      body: Row(
        children: [
          if (isDesktop)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              width: _isSidebarCollapsed ? 72 : 256,
              child: AppSidebar(
                state: widget.state,
                isCollapsed: _isSidebarCollapsed,
                onToggleCollapse: _toggleSidebarCollapse,
              ),
            ),

          // Main content area (no duplicate ModuleSubNav bar)
          Expanded(
            child: Column(
              children: [
                TopHeaderBar(
                  state: widget.state,
                  onOpenDrawer: isDesktop ? null : () => _scaffoldKey.currentState?.openDrawer(),
                  isSidebarCollapsed: _isSidebarCollapsed,
                  onToggleSidebar: isDesktop ? _toggleSidebarCollapse : null,
                ),
                Expanded(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.workspaceGradientStart,
                          AppColors.workspaceGradientEnd,
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _buildActiveModuleScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveModuleScreen() {
    switch (widget.state.activeModule) {
      case AppModule.systemHub:
        return SystemHubScreen(key: const ValueKey('Hub'), state: widget.state);
      case AppModule.executiveDashboard:
        return ExecutiveDashboardScreen(key: const ValueKey('Exec'), state: widget.state);
      case AppModule.assetManagement:
        return AssetManagementScreen(key: const ValueKey('Assets'), state: widget.state);
      case AppModule.barInventory:
        return BarInventoryScreen(key: const ValueKey('Bar'), state: widget.state);
      case AppModule.invoiceManagement:
        return InvoiceManagementScreen(key: const ValueKey('Invoices'), appState: widget.state);
      case AppModule.usersAccess:
        return UsersAccessScreen(key: const ValueKey('Users'), state: widget.state);
      case AppModule.settings:
        return SettingsScreen(key: const ValueKey('Settings'), state: widget.state);
    }
  }
}

class _MobileBarItem extends StatelessWidget {
  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _MobileBarItem({
    required this.icon,
    this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.primaryBlue : AppColors.textMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? (activeIcon ?? icon) : icon,
              size: 22,
              color: color,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
