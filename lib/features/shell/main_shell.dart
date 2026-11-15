import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/app_sidebar.dart';
import '../../shared/widgets/coming_soon_module_screen.dart';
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
        return ComingSoonModuleScreen(
          key: const ValueKey('BarComingSoon'),
          state: widget.state,
          moduleEyebrow: 'HOSPITALITY INVENTORY MODULE',
          moduleTitle: 'Bar Stock & POS Dispensing Gateway',
          moduleDescription: 'Automated main-store to front-bar requisitioning, real-time bottle ounce dispensing, and supplier Goods Received Note (GRN) reconciliation.',
          moduleIcon: Icons.local_bar_rounded,
          accentColor: AppColors.tealAccent,
          plannedFeatures: const [
            'Dual-warehouse inventory (Central Store vs. Front Bar station stock)',
            'Automatic reorder points and par-level threshold SMS alerts',
            'Digital Goods Received Note (GRN) supplier three-way matching',
            'Variance & beverage wastage audit tracking with bartender shift handovers',
          ],
        );
      case AppModule.invoiceManagement:
        return ComingSoonModuleScreen(
          key: const ValueKey('InvoicesComingSoon'),
          state: widget.state,
          moduleEyebrow: 'BILLING & REVENUE MODULE',
          moduleTitle: 'Client Invoicing & Payment Gateway',
          moduleDescription: 'Multi-subsidiary billing for Magique Media productions, Luxury Lounge private event bookings, and Sound & Lighting hire packages.',
          moduleIcon: Icons.receipt_long_rounded,
          accentColor: AppColors.purpleAccent,
          plannedFeatures: const [
            'Automated VAT/TRA electronic fiscal device (EFD) compliant invoices',
            'TZS / USD multi-currency quoting with dynamic exchange rates',
            '3-tier invoice approval chain (Accountant -> Department Head -> Managing Director)',
            'Automatic damage claim billing integrated directly from Asset Check-In exception logs',
          ],
        );
      case AppModule.usersAccess:
        return UsersAccessScreen(key: const ValueKey('Users'), state: widget.state);
      case AppModule.settings:
        return SettingsScreen(key: const ValueKey('Settings'), state: widget.state);
    }
  }
}
