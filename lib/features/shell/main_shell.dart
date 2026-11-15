import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/utils/responsive.dart';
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

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);

    return Scaffold(
      key: _scaffoldKey,
      drawer: isDesktop
          ? null
          : Drawer(
              child: AppSidebar(
                state: widget.state,
                onCloseDrawer: () => Navigator.of(context).pop(),
              ),
            ),
      body: Row(
        children: [
          if (isDesktop) AppSidebar(state: widget.state),
          Expanded(
            child: Column(
              children: [
                TopHeaderBar(
                  state: widget.state,
                  onOpenDrawer: isDesktop
                      ? null
                      : () => _scaffoldKey.currentState?.openDrawer(),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _buildActiveModuleScreen(),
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
        return InvoiceManagementScreen(key: const ValueKey('Invoices'), state: widget.state);
      case AppModule.usersAccess:
        return UsersAccessScreen(key: const ValueKey('Users'), state: widget.state);
      case AppModule.settings:
        return SettingsScreen(key: const ValueKey('Settings'), state: widget.state);
    }
  }
}
