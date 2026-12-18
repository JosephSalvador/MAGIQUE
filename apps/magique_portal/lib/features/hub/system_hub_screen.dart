import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';

/// Intelligent Minimalist Workspace Screen — Adaptive Role-Aware App Launcher.
/// Intelligently displays only the apps, metrics, and permissions relevant to the logged-in user role,
/// strictly bound to real backend PostgreSQL API data with zero mock/seeded fallbacks.
class SystemHubScreen extends StatefulWidget {
  final AppState state;

  const SystemHubScreen({super.key, required this.state});

  @override
  State<SystemHubScreen> createState() => _SystemHubScreenState();
}

class _SystemHubScreenState extends State<SystemHubScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedCategory = 'all';

  @override
  void initState() {
    super.initState();
    // Hydrate real data directly from the live backend API upon entry
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ApiService.hasActiveSession) {
        widget.state.syncAllLiveDataFromApi();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final isSwahili = widget.state.isSwahili;
    final persona = widget.state.currentPersona;
    final firstName = persona.name.split(' ').first;

    // Real Live Metrics from AppState (backed by PostgreSQL)
    final paidRevenue = widget.state.invoices
        .where((inv) => inv.status.toLowerCase() == 'paid')
        .fold(0.0, (sum, inv) => sum + inv.totalAmount);
    final pendingInvoicesCount = widget.state.invoices.where((inv) {
      final st = inv.status.toLowerCase();
      return st == 'sent' || st == 'pending' || st == 'overdue' || st == 'issued';
    }).length;
    final activeUsersCount = widget.state.employees.length;
    final totalAssetsCount = widget.state.visibleAssets.length;
    final availableAssetsCount = widget.state.visibleAssets
        .where((a) => a.status.toLowerCase() == 'available' || a.availableQuantity > 0)
        .length;
    final inHandAssetsCount = widget.state.visibleAssets.where((a) {
      final s = a.status.toLowerCase();
      return s == 'in use' ||
          s == 'in_use' ||
          s == 'deployed' ||
          s.contains('location') ||
          s.contains('custody') ||
          s.contains('loan');
    }).length;
    final underRepairCount = widget.state.visibleAssets
        .where((a) => a.isUnderRepair || a.status.toLowerCase().contains('repair') || a.status.toLowerCase().contains('damage') || a.status.toLowerCase().contains('maintenance'))
        .length;
    final pendingRequestsCount = widget.state.assetRequests
        .where((r) => r.status.toLowerCase() == 'pending')
        .length;
    final barProductsCount = widget.state.barProducts.length;
    final totalBottlesCount = widget.state.barProducts
        .fold(0, (sum, p) => sum + (p.mainStoreUnits + p.frontBarUnits));
    final lowStockCount = widget.state.barProducts
        .where((p) => (p.mainStoreUnits + p.frontBarUnits) <= p.minReorderPoint)
        .length;
    final invoicesCount = widget.state.invoices.length;

    // Authorized Workspace Modules for this specific Persona
    final authorizedModules = persona.authorizedModules
        .where((m) => m != AppModule.systemHub)
        .toList();

    final searchQuery = _searchCtrl.text.trim().toLowerCase();

    // App Launcher Definitions (icon-first, 1-3 word labels, traffic-light status badges)
    final allApps = <_MinimalAppModel>[
      if (authorizedModules.contains(AppModule.executiveDashboard))
        _MinimalAppModel(
          module: AppModule.executiveDashboard,
          category: 'finance',
          title: s.menuExecutiveDashboard,
          liveMetric: paidRevenue > 0 ? formatTzs(paidRevenue) : 'TZS 0',
          statusLabel: paidRevenue > 0
              ? (isSwahili ? 'Hai' : 'Active')
              : (isSwahili ? 'Subiri' : 'No Sales'),
          statusTone: paidRevenue > 0 ? TrafficLightTone.green : TrafficLightTone.amber,
          color: AppColors.primaryBlue,
          icon: Icons.insights_rounded,
          gradient: const [Color(0xFF0F52BA), Color(0xFF1E3A8A)],
        ),
      if (authorizedModules.contains(AppModule.assetManagement))
        _MinimalAppModel(
          module: AppModule.assetManagement,
          category: 'operations',
          title: s.menuAssetManagement,
          liveMetric: isSwahili ? 'Vifaa $totalAssetsCount' : '$totalAssetsCount items',
          statusLabel: underRepairCount > 0
              ? (isSwahili ? '$underRepairCount Fundi' : '$underRepairCount Repair')
              : (inHandAssetsCount > 0
                  ? (isSwahili ? '$inHandAssetsCount Nje' : '$inHandAssetsCount Out')
                  : (isSwahili ? 'Tayari' : 'Ready')),
          statusTone: underRepairCount > 0
              ? TrafficLightTone.red
              : (inHandAssetsCount > 0 ? TrafficLightTone.amber : TrafficLightTone.green),
          color: AppColors.purpleAccent,
          icon: Icons.inventory_2_rounded,
          gradient: const [Color(0xFF7C3AED), Color(0xFF5B21B6)],
        ),
      if (authorizedModules.contains(AppModule.barInventory))
        _MinimalAppModel(
          module: AppModule.barInventory,
          category: 'hospitality',
          title: s.menuBarStock,
          liveMetric: isSwahili ? '$totalBottlesCount Chupa' : '$totalBottlesCount bottles',
          statusLabel: lowStockCount > 0
              ? (isSwahili ? '$lowStockCount Chini' : '$lowStockCount Low')
              : (isSwahili ? 'Stoo Sawa' : 'In Stock'),
          statusTone: lowStockCount > 0 ? TrafficLightTone.amber : TrafficLightTone.green,
          color: AppColors.tealAccent,
          icon: Icons.local_bar_rounded,
          gradient: const [Color(0xFF0D9488), Color(0xFF115E59)],
        ),
      if (authorizedModules.contains(AppModule.invoiceManagement))
        _MinimalAppModel(
          module: AppModule.invoiceManagement,
          category: 'finance',
          title: s.menuInvoices,
          liveMetric: isSwahili ? '$invoicesCount Ankara' : '$invoicesCount bills',
          statusLabel: pendingInvoicesCount > 0
              ? (isSwahili ? '$pendingInvoicesCount Madeni' : '$pendingInvoicesCount Due')
              : (isSwahili ? 'Zimelipwa' : 'All Paid'),
          statusTone: pendingInvoicesCount > 0 ? TrafficLightTone.amber : TrafficLightTone.green,
          color: AppColors.warningAmber,
          icon: Icons.receipt_long_rounded,
          gradient: const [Color(0xFFD97706), Color(0xFFB45309)],
        ),
      if (authorizedModules.contains(AppModule.usersAccess))
        _MinimalAppModel(
          module: AppModule.usersAccess,
          category: 'admin',
          title: s.menuUsersAccess,
          liveMetric: isSwahili ? '$activeUsersCount Wafanyakazi' : '$activeUsersCount staff',
          statusLabel: isSwahili ? 'Hai' : 'Active',
          statusTone: TrafficLightTone.green,
          color: AppColors.successGreen,
          icon: Icons.manage_accounts_rounded,
          gradient: const [Color(0xFF059669), Color(0xFF047857)],
        ),
      if (authorizedModules.contains(AppModule.settings))
        _MinimalAppModel(
          module: AppModule.settings,
          category: 'admin',
          title: s.menuSettings,
          liveMetric: isSwahili ? 'Kampuni' : 'Setup',
          statusLabel: isSwahili ? 'Tayari' : 'Ready',
          statusTone: TrafficLightTone.green,
          color: AppColors.sidebarBg,
          icon: Icons.settings_rounded,
          gradient: const [Color(0xFF334155), Color(0xFF1E293B)],
        ),
    ];

    // Filter by category & search query
    final filteredApps = allApps.where((app) {
      if (_selectedCategory != 'all' && app.category != _selectedCategory) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        return app.title.toLowerCase().contains(searchQuery);
      }
      return true;
    }).toList();

    // Check which categories the user actually has access to
    final availableCategories = allApps.map((a) => a.category).toSet();

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: Responsive.pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Sleek Minimalist Top Header with Role Context
              _buildMinimalHeader(
                s: s,
                isSwahili: isSwahili,
                firstName: firstName,
                persona: persona,
              ),

              const SizedBox(height: 16),

              // 2. Intelligent Role-Aware KPI Bar
              _buildIntelligentKpiBar(
                s: s,
                isSwahili: isSwahili,
                persona: persona,
                totalAssets: totalAssetsCount,
                availableAssets: availableAssetsCount,
                inHandAssets: inHandAssetsCount,
                underRepair: underRepairCount,
                pendingRequests: pendingRequestsCount,
                barProducts: barProductsCount,
                totalBottles: totalBottlesCount,
                lowStock: lowStockCount,
                activeUsers: activeUsersCount,
                invoicesCount: invoicesCount,
                pendingInvoices: pendingInvoicesCount,
                paidRevenue: paidRevenue,
              ),

              const SizedBox(height: 18),

              // 3. Compact Search & Category Command Bar (filtered by user permissions)
              _buildSearchFilterBar(
                s: s,
                isSwahili: isSwahili,
                totalCount: allApps.length,
                availableCategories: availableCategories,
              ),

              const SizedBox(height: 20),

              // 4. True Odoo-Style Minimalist App Launcher Grid
              if (filteredApps.isEmpty)
                _buildEmptyState(isSwahili)
              else
                _buildAppLauncherGrid(
                  apps: filteredApps,
                  s: s,
                ),

              const SizedBox(height: 28),
            ],
          ),
        );
      },
    );
  }

  /// Clean, lightweight header with live backend connection status and role identity
  Widget _buildMinimalHeader({
    required AppStrings s,
    required bool isSwahili,
    required String firstName,
    required RolePersona persona,
  }) {
    final isSyncing = widget.state.isSyncingLiveData;
    final isOnline = ApiService.hasActiveSession;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Title Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.hubEyebrow,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMuted,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.hubTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Live Backend Status Pill & Manual Sync Trigger
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: isSyncing
                    ? null
                    : () async {
                        if (!ApiService.hasActiveSession) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isSwahili ? 'Hali ya Offline' : 'Offline mode'),
                              duration: const Duration(seconds: 2),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          return;
                        }
                        await widget.state.syncAllLiveDataFromApi();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isSwahili ? 'Imesasishwa' : 'Synced'),
                              duration: const Duration(seconds: 2),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.borderLight),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSyncing)
                        const SizedBox(
                          width: 9,
                          height: 9,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryBlue),
                        )
                      else
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: isOnline ? AppColors.successGreen : AppColors.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        isSyncing
                            ? (isSwahili ? 'Inasawazisha...' : 'Syncing...')
                            : (isOnline ? 'Online' : 'Offline'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isSyncing
                              ? AppColors.primaryBlue
                              : (isOnline ? AppColors.textPrimary : AppColors.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // Intelligent Persona Context Pill with Time-of-Day Greeting and Branch Scope
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // Time-of-Day Salutation
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.subtleSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryBlue,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      s.greetingTimeOfDay(firstName.toUpperCase()),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryBlue,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Role Title & Department
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Text(
                '${persona.title} · ${persona.department}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),

            // Scope Tag (All Companies vs Branch)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: persona.isGroupOwner
                    ? AppColors.primaryBlue.withValues(alpha: 0.08)
                    : AppColors.purpleAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                persona.isGroupOwner
                    ? s.allCompaniesHolding
                    : (persona.businessUnitName ?? (isSwahili ? 'Tawi' : 'Branch')),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: persona.isGroupOwner ? AppColors.primaryBlue : AppColors.purpleAccent,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Intelligently displays role-specific metrics tailored to what each kind of user manages
  Widget _buildIntelligentKpiBar({
    required AppStrings s,
    required bool isSwahili,
    required RolePersona persona,
    required int totalAssets,
    required int availableAssets,
    required int inHandAssets,
    required int underRepair,
    required int pendingRequests,
    required int barProducts,
    required int totalBottles,
    required int lowStock,
    required int activeUsers,
    required int invoicesCount,
    required int pendingInvoices,
    required double paidRevenue,
  }) {
    final role = persona.role;

    // 1. Bar & Hospitality Team
    final isBarRole = role == UserRole.barOperationsManager ||
        role == UserRole.waiterFloorStaff ||
        role == UserRole.frontBarBartender ||
        role == UserRole.inventoryAuditor;

    if (isBarRole) {
      return ResponsiveGrid(
        desktopColumns: 4,
        tabletColumns: 2,
        mobileColumns: 2,
        spacing: 10,
        runSpacing: 10,
        children: [
          _buildStatChip(
            icon: Icons.local_bar_outlined,
            color: AppColors.tealAccent,
            label: s.barStockTab,
            value: '$barProducts',
            onTap: () => widget.state.navigateToModule(AppModule.barInventory),
          ),
          _buildStatChip(
            icon: Icons.liquor_outlined,
            color: AppColors.successGreen,
            label: isSwahili ? 'Chupa Zote' : 'Total Bottles',
            value: '$totalBottles',
            onTap: () => widget.state.navigateToModule(AppModule.barInventory),
          ),
          _buildStatChip(
            icon: Icons.warning_amber_rounded,
            color: lowStock > 0 ? AppColors.warningAmber : AppColors.successGreen,
            label: isSwahili ? 'Stoo Chini' : 'Low Stock',
            value: lowStock > 0 ? '$lowStock' : (isSwahili ? 'Sawa' : 'OK'),
            onTap: () => widget.state.navigateToModule(AppModule.barInventory),
          ),
          _buildStatChip(
            icon: Icons.table_bar_outlined,
            color: AppColors.successGreen,
            label: s.barShiftTab,
            value: isSwahili ? 'Wazi' : 'Open',
            onTap: () => widget.state.navigateToModule(AppModule.barInventory),
          ),
        ],
      );
    }

    // 2. Asset & Warehouse Logistics Team
    final isAssetRole = role == UserRole.assetStoreKeeper ||
        role == UserRole.mainStoreManager ||
        role == UserRole.employeeRequester ||
        role == UserRole.departmentHead;

    if (isAssetRole) {
      return ResponsiveGrid(
        desktopColumns: 4,
        tabletColumns: 2,
        mobileColumns: 2,
        spacing: 10,
        runSpacing: 10,
        children: [
          _buildStatChip(
            icon: Icons.warehouse_outlined,
            color: AppColors.successGreen,
            label: s.statusInStore,
            value: '$availableAssets',
            onTap: () => widget.state.navigateToModule(AppModule.assetManagement),
          ),
          _buildStatChip(
            icon: Icons.assignment_turned_in_outlined,
            color: AppColors.warningAmber,
            label: s.statusAtEvent,
            value: '$inHandAssets',
            onTap: () => widget.state.navigateToModule(AppModule.assetManagement),
          ),
          _buildStatChip(
            icon: Icons.move_to_inbox_outlined,
            color: pendingRequests > 0 ? AppColors.warningAmber : AppColors.successGreen,
            label: s.gearRequestLabel,
            value: pendingRequests > 0 ? '$pendingRequests' : (isSwahili ? 'Sawa' : 'Clear'),
            onTap: () => widget.state.navigateToModule(AppModule.assetManagement),
          ),
          _buildStatChip(
            icon: Icons.build_circle_outlined,
            color: underRepair > 0 ? AppColors.dangerRed : AppColors.successGreen,
            label: s.statusInRepair,
            value: underRepair > 0 ? '$underRepair' : '0',
            onTap: () => widget.state.navigateToModule(AppModule.assetManagement),
          ),
        ],
      );
    }

    // 3. Finance & Billing Team (Accountant)
    final isFinanceRole = role == UserRole.accountantBilling;

    if (isFinanceRole) {
      return ResponsiveGrid(
        desktopColumns: 4,
        tabletColumns: 2,
        mobileColumns: 2,
        spacing: 10,
        runSpacing: 10,
        children: [
          _buildStatChip(
            icon: Icons.payments_outlined,
            color: AppColors.successGreen,
            label: s.statusPaid,
            value: paidRevenue > 0 ? formatTzs(paidRevenue) : 'TZS 0',
            onTap: () => widget.state.navigateToModule(AppModule.invoiceManagement),
          ),
          _buildStatChip(
            icon: Icons.pending_actions_outlined,
            color: pendingInvoices > 0 ? AppColors.warningAmber : AppColors.successGreen,
            label: s.unpaidBillsLabel,
            value: '$pendingInvoices',
            onTap: () => widget.state.navigateToModule(AppModule.invoiceManagement),
          ),
          _buildStatChip(
            icon: Icons.receipt_long_outlined,
            color: AppColors.primaryBlue,
            label: s.invoicesTitle,
            value: '$invoicesCount',
            onTap: () => widget.state.navigateToModule(AppModule.invoiceManagement),
          ),
        ],
      );
    }

    // 4. Default: Executive & Admin Overview
    return ResponsiveGrid(
      desktopColumns: 4,
      tabletColumns: 2,
      mobileColumns: 2,
      spacing: 10,
      runSpacing: 10,
      children: [
        _buildStatChip(
          icon: Icons.inventory_2_outlined,
          color: AppColors.purpleAccent,
          label: s.menuAssetManagement,
          value: '$totalAssets',
          onTap: () => widget.state.navigateToModule(AppModule.assetManagement),
        ),
        _buildStatChip(
          icon: Icons.local_bar_outlined,
          color: AppColors.tealAccent,
          label: s.menuBarStock,
          value: '$barProducts',
          onTap: () => widget.state.navigateToModule(AppModule.barInventory),
        ),
        _buildStatChip(
          icon: Icons.receipt_long_outlined,
          color: pendingInvoices > 0 ? AppColors.warningAmber : AppColors.successGreen,
          label: s.menuInvoices,
          value: paidRevenue > 0 ? formatTzs(paidRevenue) : 'TZS 0',
          onTap: () => widget.state.navigateToModule(AppModule.invoiceManagement),
        ),
        _buildStatChip(
          icon: Icons.badge_outlined,
          color: AppColors.successGreen,
          label: s.menuUsersAccess,
          value: '$activeUsers',
          onTap: () => widget.state.navigateToModule(AppModule.usersAccess),
        ),
      ],
    );
  }

  Widget _buildStatChip({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Minimal search field and category pills filtered strictly to the user's authorized modules
  Widget _buildSearchFilterBar({
    required AppStrings s,
    required bool isSwahili,
    required int totalCount,
    required Set<String> availableCategories,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Minimal Search Input
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: isSwahili ? 'Tafuta...' : 'Search apps...',
            prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppColors.textSecondary),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.borderLight),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.borderLight),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
            ),
            isDense: true,
          ),
        ),

        // Only render category filter chips if the user has access to more than 1 category
        if (availableCategories.length > 1) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildCategoryPill('all', isSwahili ? 'Zote ($totalCount)' : 'All ($totalCount)'),
                if (availableCategories.contains('operations'))
                  _buildCategoryPill('operations', s.menuAssetManagement),
                if (availableCategories.contains('hospitality'))
                  _buildCategoryPill('hospitality', s.menuBarStock),
                if (availableCategories.contains('finance'))
                  _buildCategoryPill('finance', isSwahili ? 'Fedha' : 'Billing'),
                if (availableCategories.contains('admin'))
                  _buildCategoryPill('admin', isSwahili ? 'Utawala' : 'Admin'),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCategoryPill(String id, String label) {
    final isSelected = _selectedCategory == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (val) {
          if (val) setState(() => _selectedCategory = id);
        },
        selectedColor: AppColors.primaryBlue,
        backgroundColor: Colors.white,
        labelStyle: TextStyle(
          fontSize: 11,
          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          color: isSelected ? Colors.white : AppColors.textSecondary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        side: BorderSide(color: isSelected ? AppColors.primaryBlue : AppColors.borderLight),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
    );
  }

  /// True Odoo-Style App Launcher Grid
  Widget _buildAppLauncherGrid({
    required List<_MinimalAppModel> apps,
    required AppStrings s,
  }) {
    return ResponsiveGrid(
      desktopColumns: 3,
      tabletColumns: 3,
      mobileColumns: 2,
      spacing: 12,
      runSpacing: 12,
      children: apps.map((app) {
        return _buildMinimalAppCard(app);
      }).toList(),
    );
  }

  Widget _buildMinimalAppCard(_MinimalAppModel app) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => widget.state.navigateToModule(app.module),
        borderRadius: BorderRadius.circular(14),
        hoverColor: app.color.withValues(alpha: 0.04),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderLight),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: app.gradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: app.gradient.first.withValues(alpha: 0.22),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(app.icon, color: Colors.white, size: 22),
                  ),
                  Flexible(
                    child: MagiqueStatusBadge.trafficLight(
                      status: app.statusLabel,
                      tone: app.statusTone,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    app.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    app.liveMetric,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: app.color,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isSwahili) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Center(
        child: Column(
          children: [
            const Icon(Icons.search_off_rounded, size: 36, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(
              isSwahili ? 'Hakuna matokeo' : 'No match',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MinimalAppModel {
  final AppModule module;
  final String category;
  final String title;
  final String liveMetric;
  final String statusLabel;
  final TrafficLightTone statusTone;
  final Color color;
  final IconData icon;
  final List<Color> gradient;

  const _MinimalAppModel({
    required this.module,
    required this.category,
    required this.title,
    required this.liveMetric,
    required this.statusLabel,
    required this.statusTone,
    required this.color,
    required this.icon,
    required this.gradient,
  });
}
