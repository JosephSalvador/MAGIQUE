import 'package:flutter/material.dart';
import 'package:magique_core/core/constants/app_version.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import 'common_widgets.dart';

class AppSidebar extends StatelessWidget {
  final AppState state;
  final bool isCollapsed;
  final VoidCallback? onToggleCollapse;
  final VoidCallback? onCloseDrawer;
  final VoidCallback? onOpenMobileDownloads;

  const AppSidebar({
    super.key,
    required this.state,
    this.isCollapsed = false,
    this.onToggleCollapse,
    this.onCloseDrawer,
    this.onOpenMobileDownloads,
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
    // Dynamic permission & capability resolution for sub-items
    final canDispatch = persona.hasCapability(UserCapability.dispatchAssets) || persona.isGroupOwner;
    final canCheckIn = persona.hasCapability(UserCapability.checkInAssets) || persona.isGroupOwner;
    final canRepair = persona.hasCapability(UserCapability.sendToRepair) || persona.isGroupOwner;
    final canPrintLabels = persona.hasCapability(UserCapability.printLabels) || persona.isGroupOwner;
    final canViewValuation = persona.hasCapability(UserCapability.viewAssetFinancials) || persona.isGroupOwner;
    final canManageRequisitions = persona.role == UserRole.assetStoreKeeper ||
        persona.role == UserRole.departmentHead ||
        persona.isGroupOwner ||
        canDispatch;

    // Bar Inventory privileges
    final isBarOwnerRole = persona.role == UserRole.executiveOwner ||
        persona.role == UserRole.managingDirector ||
        persona.role == UserRole.systemAdministrator;
    final isBarVenueManager = persona.role == UserRole.barOperationsManager ||
        persona.role == UserRole.groupBarManager ||
        persona.role == UserRole.directorOfOperations ||
        isBarOwnerRole;
    final isBarManagerOrStore = persona.role == UserRole.mainStoreManager ||
        (isBarVenueManager && !isBarOwnerRole) ||
        persona.role == UserRole.systemAdministrator;
    final canSuperviseBar = isBarVenueManager || persona.role == UserRole.barSupervisor;
    final canViewBarVariance = canSuperviseBar ||
        persona.role == UserRole.inventoryAuditor ||
        persona.role == UserRole.managingDirector;
    final canViewBarOrders = (isBarVenueManager && !isBarOwnerRole) ||
        persona.role == UserRole.barSupervisor ||
        persona.role == UserRole.waiterFloorStaff ||
        persona.role == UserRole.frontBarBartender;
    final canViewBarCashier = (canSuperviseBar && !isBarOwnerRole) || persona.role == UserRole.barCashier;
    final canViewBarQueue = (canSuperviseBar && !isBarOwnerRole) ||
        persona.role == UserRole.frontBarBartender ||
        persona.role == UserRole.kitchenChef;

    // Users & Access privileges
    final canViewUsers = persona.hasCapability(UserCapability.viewStaffList) || persona.isGroupOwner;
    final canUnlockUsers = persona.hasCapability(UserCapability.lockUnlockStaff) || persona.isGroupOwner;
    final canViewAuditLogs = persona.hasCapability(UserCapability.viewSecurityAuditLogs) || persona.isGroupOwner;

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
                    subItems: state.currentRole == UserRole.employeeRequester
                        ? [
                            _SidebarSubItem(
                              index: 0,
                              label: state.isSwahili ? 'Vifaa Vyangu' : 'With Me',
                            ),
                            _SidebarSubItem(
                              index: 1,
                              label: state.isSwahili ? 'Vifaa Vyote' : 'All Assets',
                            ),
                          ]
                        : [
                            _SidebarSubItem(
                              index: 0,
                              label: state.isSwahili ? 'Vifaa Vyote' : 'All Assets',
                              isVisible: persona.hasCapability(UserCapability.viewAssets) || persona.isGroupOwner,
                            ),
                            _SidebarSubItem(
                              index: 1,
                              label: state.isSwahili ? 'Maombi' : 'Asset Requests',
                              badgeText: state.assetRequests.where((r) => r.status.toLowerCase() == 'pending').isNotEmpty
                                  ? '${state.assetRequests.where((r) => r.status.toLowerCase() == 'pending').length}'
                                  : null,
                              badgeColor: AppColors.warningAmber,
                              isVisible: canManageRequisitions,
                            ),
                            _SidebarSubItem(
                              index: 2,
                              label: state.isSwahili ? 'Toa Kazini' : 'Check Out',
                              isVisible: canDispatch,
                            ),
                            _SidebarSubItem(
                              index: 3,
                              label: state.isSwahili ? 'Rudisha Haraka' : 'Quick Return',
                              isVisible: canCheckIn,
                            ),
                            _SidebarSubItem(
                              index: 4,
                              label: state.isSwahili ? 'Matengenezo' : 'In Repair',
                              badgeText: state.assets.where((a) => a.damagePendingAssessment || a.isUnderRepair || a.isServiceDue).isNotEmpty
                                  ? '${state.assets.where((a) => a.damagePendingAssessment || a.isUnderRepair || a.isServiceDue).length}'
                                  : null,
                              badgeColor: AppColors.dangerRed,
                              isVisible: canRepair,
                            ),
                            _SidebarSubItem(
                              index: 5,
                              label: state.isSwahili ? 'Chapa Stika' : 'Print Tags',
                              isVisible: canPrintLabels,
                            ),
                            _SidebarSubItem(
                              index: 6,
                              label: state.isSwahili ? 'Thamani' : 'Book Value',
                              isVisible: canViewValuation,
                            ),
                          ],
                  ),
                  _buildNavItem(
                    module: AppModule.barInventory,
                    icon: Icons.local_bar_outlined,
                    label: s.menuBarStock,
                    collapsed: collapsed,
                    subItems: [
                      _SidebarSubItem(
                        index: 0,
                        label: state.isSwahili ? 'Oda' : 'Order',
                        isVisible: canViewBarOrders,
                      ),
                      _SidebarSubItem(
                        index: 1,
                        label: s.barCashierTab,
                        isVisible: canViewBarCashier,
                      ),
                      _SidebarSubItem(
                        index: 2,
                        label: state.isSwahili ? 'Foleni ya Baa' : 'Bar Queue',
                        isVisible: canViewBarQueue,
                      ),
                      _SidebarSubItem(
                        index: 3,
                        label: state.isSwahili ? 'Stoo' : 'Storekeeper',
                        isVisible: isBarManagerOrStore,
                      ),
                      _SidebarSubItem(
                        index: 6,
                        label: isBarOwnerRole
                            ? (state.isSwahili ? 'Mmiliki' : 'Owner')
                            : (state.isSwahili ? 'Meneja' : 'Manager'),
                        isVisible: canViewBarVariance || isBarVenueManager,
                      ),
                      _SidebarSubItem(
                        index: 7,
                        label: s.barGuestsTab,
                        isVisible: isBarVenueManager,
                      ),
                      _SidebarSubItem(
                        index: 8,
                        label: state.isSwahili ? 'Ukumbi & Kaunta' : 'Floor & Counters',
                        isVisible: isBarVenueManager,
                      ),
                    ],
                  ),
                  _buildNavItem(
                    module: AppModule.invoiceManagement,
                    icon: Icons.receipt_long_outlined,
                    label: s.menuInvoices,
                    collapsed: collapsed,
                    subItems: [
                      _SidebarSubItem(
                        index: 0,
                        label: state.isSwahili ? 'Ankara Zote' : 'All Invoices',
                        isVisible: true,
                      ),
                      _SidebarSubItem(
                        index: 1,
                        label: state.isSwahili ? 'Zinasubiri' : 'Unpaid Bills',
                        isVisible: true,
                      ),
                      _SidebarSubItem(
                        index: 2,
                        label: state.isSwahili ? 'Zimechelewa' : 'Overdue',
                        badgeText: state.invoices.where((i) => i.status.toLowerCase() == 'overdue').isNotEmpty
                            ? '${state.invoices.where((i) => i.status.toLowerCase() == 'overdue').length}'
                            : null,
                        badgeColor: AppColors.dangerRed,
                        isVisible: true,
                      ),
                      _SidebarSubItem(
                        index: 3,
                        label: state.isSwahili ? 'Zilizolipwa' : 'Paid',
                        isVisible: true,
                      ),
                      _SidebarSubItem(
                        index: 4,
                        label: s.clientsLabel,
                        isVisible: true,
                      ),
                      _SidebarSubItem(
                        index: 5,
                        label: state.isSwahili ? 'Fedha' : 'Totals',
                        isVisible: persona.isGroupOwner ||
                            persona.hasCapability(UserCapability.viewAssetFinancials) ||
                            persona.role == UserRole.accountantBilling,
                      ),
                      _SidebarSubItem(
                        index: 6,
                        label: state.isSwahili ? 'Ankara Mpya' : 'New Invoice',
                        isVisible: true,
                      ),
                    ],
                  ),
                  _buildNavItem(
                    module: AppModule.financeAccounting,
                    icon: Icons.account_balance_wallet_outlined,
                    label: state.isSwahili ? 'Fedha & Vocha' : 'Finance & Vouchers',
                    collapsed: collapsed,
                    subItems: [
                      _SidebarSubItem(
                        index: 0,
                        label: state.isSwahili ? 'Maombi Yangu' : 'My Requests',
                        isVisible: true,
                      ),
                      _SidebarSubItem(
                        index: 1,
                        label: state.isSwahili ? 'Idhini & Malipo' : 'Approvals Queue',
                        isVisible: persona.role == UserRole.departmentHead ||
                            persona.role == UserRole.barOperationsManager ||
                            persona.role == UserRole.barSupervisor ||
                            persona.role == UserRole.accountantBilling ||
                            persona.isGroupOwner,
                      ),
                      _SidebarSubItem(
                        index: 2,
                        label: state.isSwahili ? 'Madeni (AR Aging)' : 'AR Aging',
                        isVisible: persona.role == UserRole.accountantBilling || persona.isGroupOwner,
                      ),
                      _SidebarSubItem(
                        index: 3,
                        label: state.isSwahili ? 'Hazina & Wasambazaji' : 'Treasury & Vendor Bills',
                        isVisible: persona.role == UserRole.accountantBilling || persona.isGroupOwner,
                      ),
                      _SidebarSubItem(
                        index: 4,
                        label: state.isSwahili ? 'Mishahara & Bajeti' : 'Payroll & Budgets',
                        isVisible: persona.role == UserRole.accountantBilling || persona.isGroupOwner,
                      ),
                      _SidebarSubItem(
                        index: 5,
                        label: state.isSwahili ? 'Ripoti & GL' : 'Auto Reports & GL',
                        isVisible: persona.role == UserRole.accountantBilling ||
                            persona.role == UserRole.inventoryAuditor ||
                            persona.isGroupOwner,
                      ),
                    ],
                  ),
                  _buildNavItem(
                    module: AppModule.auditLogs,
                    icon: Icons.verified_user_outlined,
                    label: state.isSwahili ? 'Kumbukumbu (Audit)' : 'Audit & Activity',
                    collapsed: collapsed,
                    subItems: [
                      _SidebarSubItem(
                        index: 0,
                        label: state.isSwahili ? 'Mabadiliko Yote' : 'System Changes',
                        isVisible: true,
                      ),
                      _SidebarSubItem(
                        index: 1,
                        label: state.isSwahili ? 'Usalama & API' : 'Security & API',
                        isVisible: true,
                      ),
                      _SidebarSubItem(
                        index: 2,
                        label: state.isSwahili ? 'Hakiki Mnyororo' : 'Verify Integrity',
                        isVisible: true,
                      ),
                    ],
                  ),
                  _buildNavItem(
                    module: AppModule.usersAccess,
                    icon: Icons.admin_panel_settings_outlined,
                    label: s.menuUsersAccess,
                    collapsed: collapsed,
                    subItems: [
                      _SidebarSubItem(
                        index: 0,
                        label: s.usersTabActive,
                        isVisible: canViewUsers,
                      ),
                      _SidebarSubItem(
                        index: 2,
                        label: s.usersTabLocked,
                        badgeText: state.employees.where((e) => e.status == 'Locked').isNotEmpty
                            ? '${state.employees.where((e) => e.status == 'Locked').length}'
                            : null,
                        badgeColor: AppColors.dangerRed,
                        isVisible: canUnlockUsers,
                      ),
                      _SidebarSubItem(
                        index: 3,
                        label: s.usersTabAudit,
                        isVisible: canViewAuditLogs,
                      ),
                    ],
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

            if (onOpenMobileDownloads != null)
              Padding(
                padding: EdgeInsets.fromLTRB(collapsed ? 10 : 12, 0, collapsed ? 10 : 12, 10),
                child: Tooltip(
                  message: state.isSwahili ? 'Programu za Simu (APK)' : 'Mobile Apps & APKs',
                  child: Material(
                    color: AppColors.primaryBlue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: () {
                        onCloseDrawer?.call();
                        onOpenMobileDownloads?.call();
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: collapsed ? 0 : 10,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.primaryBlue.withValues(alpha: 0.35),
                          ),
                        ),
                        child: collapsed
                            ? const Center(
                                child: Icon(
                                  Icons.android_rounded,
                                  color: Colors.lightBlueAccent,
                                  size: 18,
                                ),
                              )
                            : Row(
                                children: [
                                  const Icon(
                                    Icons.android_rounded,
                                    color: Colors.lightBlueAccent,
                                    size: 17,
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      state.isSwahili ? 'Programu za Simu' : 'Get Mobile APKs',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryBlue,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'APK',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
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

            // 4. Enterprise Edition & Version Footer
            Padding(
              padding: EdgeInsets.fromLTRB(
                collapsed ? 6 : 14,
                0,
                collapsed ? 6 : 14,
                10,
              ),
              child: collapsed
                  ? Center(
                      child: Tooltip(
                        message: 'Magique Business OS • ${AppVersion.fullDisplay}',
                        child: Text(
                          'v${AppVersion.version}',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: AppColors.sidebarTextMuted.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'MBOS Enterprise',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.sidebarTextMuted.withValues(alpha: 0.65),
                              letterSpacing: 0.3,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'v${AppVersion.version}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.sidebarTextMuted.withValues(alpha: 0.8),
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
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
    List<_SidebarSubItem>? subItems,
  }) {
    if (!state.currentPersona.authorizedModules.contains(module)) {
      return const SizedBox.shrink();
    }

    final visibleSubItems = (subItems ?? const []).where((s) => s.isVisible).toList();
    final isSelected = state.activeModule == module;
    final hasSubItems = !collapsed && visibleSubItems.isNotEmpty;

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
                final targetSubIndex = visibleSubItems.any((s) => s.index == state.subScreenIndex)
                    ? state.subScreenIndex
                    : (visibleSubItems.isNotEmpty ? visibleSubItems.first.index : 0);
                state.navigateToModule(module, subScreenIndex: targetSubIndex);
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: isSelected ? AppColors.primaryBlue.withValues(alpha: 0.22) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              onTap: () {
                final targetSubIndex = visibleSubItems.any((s) => s.index == state.subScreenIndex)
                    ? state.subScreenIndex
                    : (visibleSubItems.isNotEmpty ? visibleSubItems.first.index : 0);
                state.navigateToModule(module, subScreenIndex: targetSubIndex);
                if (!hasSubItems) {
                  onCloseDrawer?.call();
                }
              },
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                    if (hasSubItems)
                      Icon(
                        isSelected ? Icons.keyboard_arrow_down_rounded : Icons.chevron_right_rounded,
                        size: 16,
                        color: isSelected ? Colors.white70 : AppColors.sidebarTextMuted,
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Cloudflare-Style Nested Sub-Items with Left Indicator Guide Line
          if (isSelected && hasSubItems)
            Padding(
              padding: const EdgeInsets.only(left: 24, top: 4, bottom: 4),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: Colors.white.withValues(alpha: 0.15),
                      width: 1.5,
                    ),
                  ),
                ),
                padding: const EdgeInsets.only(left: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: visibleSubItems.map((sub) {
                    final isSubSelected = state.subScreenIndex == sub.index;
                    return InkWell(
                      onTap: () {
                        state.setSubScreen(sub.index);
                        onCloseDrawer?.call();
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                        margin: const EdgeInsets.only(bottom: 1.5),
                        decoration: BoxDecoration(
                          color: isSubSelected ? Colors.white.withValues(alpha: 0.1) : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                sub.label,
                                style: TextStyle(
                                  color: isSubSelected ? Colors.white : AppColors.sidebarTextMuted,
                                  fontSize: 12,
                                  fontWeight: isSubSelected ? FontWeight.w700 : FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (sub.badgeText != null) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: sub.badgeColor ?? AppColors.primaryBlue,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  sub.badgeText!,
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
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SidebarSubItem {
  final int index;
  final String label;
  final String? badgeText;
  final Color? badgeColor;
  final bool isVisible;

  const _SidebarSubItem({
    required this.index,
    required this.label,
    this.badgeText,
    this.badgeColor,
    this.isVisible = true,
  });
}
