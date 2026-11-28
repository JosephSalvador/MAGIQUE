import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

/// Enterprise System Hub Screen — Odoo / AWS Management Console Class App Launcher.
/// Features:
/// 1. Unified search filter across all enterprise apps & quick actions.
/// 2. Live KPI Pulse strip (Financial Health, Assets in Hand, Bar Inventory, Staff on Duty).
/// 3. App Switcher Category Tabs (All, Operations, Hospitality, Finance, Administration).
/// 4. Odoo-style app launcher cards with live badge counts and status pills.
/// 5. Quick-Action Speed Launch Bar (New Invoice, Dispense Drink, Asset Checkout, Add Staff).
/// 6. Live Forensic Security Stream with real-time audit cards.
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

    // Financial & Operational Live Metrics
    final paidRevenue = widget.state.invoices
        .where((inv) => inv.status.toLowerCase() == 'paid')
        .fold(0.0, (sum, inv) => sum + inv.totalAmount);
    final pendingInvoicesCount = widget.state.invoices
        .where((inv) => inv.status.toLowerCase() == 'sent' || inv.status.toLowerCase() == 'overdue')
        .length;
    final activeUsersCount = widget.state.employees.length;
    final totalAssetsCount = widget.state.visibleAssets.length;
    final inHandAssetsCount = widget.state.visibleAssets
        .where((a) => a.status.toLowerCase() == 'in_use' || a.status.toLowerCase() == 'deployed')
        .length;
    final barProductsCount = widget.state.barProducts.length;
    final liveRecentLogs = widget.state.securityAuditLogs.take(5).toList();

    // Authorized Module Apps
    final authorizedModules = persona.authorizedModules
        .where((m) => m != AppModule.systemHub && m != AppModule.settings)
        .toList();

    final searchQuery = _searchCtrl.text.trim().toLowerCase();

    // Module definitions for App Launcher
    final allApps = <_HubAppModel>[
      if (authorizedModules.contains(AppModule.executiveDashboard))
        _HubAppModel(
          module: AppModule.executiveDashboard,
          category: 'finance',
          title: s.menuExecutiveDashboard,
          subtitle: isSwahili ? 'Mwenendo wa biashara na mapato' : 'Executive financial pulse & revenue mix',
          badgeText: paidRevenue > 0 ? formatTzs(paidRevenue) : (isSwahili ? 'Imekamilika' : 'Healthy'),
          badgeColor: AppColors.primaryBlue,
          icon: Icons.insights_rounded,
          iconBgGradient: const [Color(0xFF0F52BA), Color(0xFF1E3A8A)],
          quickActionLabel: isSwahili ? 'Tazama Ripoti' : 'View Analytics',
        ),
      if (authorizedModules.contains(AppModule.assetManagement))
        _HubAppModel(
          module: AppModule.assetManagement,
          category: 'operations',
          title: s.menuAssetManagement,
          subtitle: isSwahili ? 'Maombi, utoaji na ukaguzi wa vifaa' : 'Gear requests, barcodes & warehouse',
          badgeText: isSwahili ? '$totalAssetsCount Vifaa' : '$totalAssetsCount Assets',
          badgeColor: AppColors.purpleAccent,
          icon: Icons.inventory_2_rounded,
          iconBgGradient: const [Color(0xFF7C3AED), Color(0xFF5B21B6)],
          quickActionLabel: isSwahili ? 'Utoaji Vifaa' : 'Dispatch Gear',
        ),
      if (authorizedModules.contains(AppModule.barInventory))
        _HubAppModel(
          module: AppModule.barInventory,
          category: 'hospitality',
          title: s.menuBarStock,
          subtitle: isSwahili ? 'Hesabu ya chupa, stoo na vipimo' : 'Bottle tracking, POS sync & stock',
          badgeText: isSwahili ? '$barProductsCount Vinywaji' : '$barProductsCount Drinks',
          badgeColor: AppColors.tealAccent,
          icon: Icons.local_bar_rounded,
          iconBgGradient: const [Color(0xFF0D9488), Color(0xFF115E59)],
          quickActionLabel: isSwahili ? 'Hesabu Stoo' : 'Shift Count',
        ),
      if (authorizedModules.contains(AppModule.invoiceManagement))
        _HubAppModel(
          module: AppModule.invoiceManagement,
          category: 'finance',
          title: s.menuInvoices,
          subtitle: isSwahili ? 'Bili za wateja, ankara na stakabadhi' : 'Client billing, VAT & receipts',
          badgeText: pendingInvoicesCount > 0
              ? (isSwahili ? '$pendingInvoicesCount Zinasubiri' : '$pendingInvoicesCount Pending')
              : (isSwahili ? 'Hakuna Deni' : 'Up to Date'),
          badgeColor: pendingInvoicesCount > 0 ? AppColors.warningAmber : AppColors.successGreen,
          icon: Icons.receipt_long_rounded,
          iconBgGradient: const [Color(0xFFD97706), Color(0xFFB45309)],
          quickActionLabel: isSwahili ? 'Tengeneza Ankara' : 'Create Invoice',
        ),
      if (authorizedModules.contains(AppModule.usersAccess))
        _HubAppModel(
          module: AppModule.usersAccess,
          category: 'admin',
          title: s.menuUsersAccess,
          subtitle: isSwahili ? 'Wafanyakazi, vyeo na ulinzi wa PIN' : 'Staff IAM, Argon2id PIN & roles',
          badgeText: isSwahili ? '$activeUsersCount Wafanyakazi' : '$activeUsersCount Staff',
          badgeColor: AppColors.successGreen,
          icon: Icons.admin_panel_settings_rounded,
          iconBgGradient: const [Color(0xFF059669), Color(0xFF047857)],
          quickActionLabel: isSwahili ? 'Sajili Mfanyakazi' : 'Invite Staff',
        ),
    ];

    // Filter by category & search query
    final filteredApps = allApps.where((app) {
      if (_selectedCategory != 'all' && app.category != _selectedCategory) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        return app.title.toLowerCase().contains(searchQuery) ||
            app.subtitle.toLowerCase().contains(searchQuery);
      }
      return true;
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;

        return SingleChildScrollView(
          padding: Responsive.pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Enterprise Top Header
              ModulePageHeader(
                eyebrow: s.hubEyebrow,
                title: s.hubTitle,
                subtitle: s.hubSubtitle,
              ),

              // 2. High-Tech Enterprise Hub Hero Banner (Odoo / AWS Console style)
              _buildModernHeroBanner(
                context: context,
                isMobile: isMobile,
                s: s,
                isSwahili: isSwahili,
                firstName: firstName,
                persona: persona,
                moduleCount: authorizedModules.length,
              ),

              const SizedBox(height: 20),

              // 3. Live KPI Operations Pulse Strip (4 Real-Time Metrics)
              _buildKpiPulseStrip(
                isSwahili: isSwahili,
                paidRevenue: paidRevenue,
                inHandAssetsCount: inHandAssetsCount,
                totalAssetsCount: totalAssetsCount,
                barProductsCount: barProductsCount,
                activeUsersCount: activeUsersCount,
              ),

              const SizedBox(height: 24),

              // 4. Search & Category Filter Command Bar
              _buildCommandBar(
                isMobile: isMobile,
                isSwahili: isSwahili,
                totalAppsCount: allApps.length,
              ),

              const SizedBox(height: 18),

              // 5. Odoo-Style App Launcher Grid
              if (filteredApps.isEmpty)
                _buildEmptySearchState(isSwahili)
              else
                _buildAppLauncherGrid(
                  context: context,
                  apps: filteredApps,
                  constraints: constraints,
                  s: s,
                ),

              const SizedBox(height: 28),

              // 6. Security Audit & Recent Forensic Activity Stream
              _buildRecentActivityCard(
                s: s,
                isSwahili: isSwahili,
                logs: liveRecentLogs,
              ),

              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  /// Modern Odoo / AWS Console Hero Banner with Gradient Depth & Security Status
  Widget _buildModernHeroBanner({
    required BuildContext context,
    required bool isMobile,
    required AppStrings s,
    required bool isSwahili,
    required String firstName,
    required RolePersona persona,
    required int moduleCount,
  }) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 18 : 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppColors.heroGradientStart,
            AppColors.heroGradientMid,
            AppColors.heroGradientEnd,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.heroGradientStart.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 860;

          final greetingColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.cyanAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        s.greetingGoodMorning(firstName.toUpperCase()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.cyanAccent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                s.hubQuestion,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isMobile ? 20 : 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                s.hubAuthorizedNote,
                style: const TextStyle(
                  color: AppColors.sidebarTextMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          );

          final badgeContainer = Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.cyanAccent.withValues(alpha: 0.15),
                  child: Text(
                    persona.initials,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.cyanAccent,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.hubSignedInAs,
                        style: const TextStyle(
                          color: AppColors.sidebarTextMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                      Text(
                        persona.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${persona.title} · ${s.hubModulesCount(moduleCount)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.cyanAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                greetingColumn,
                const SizedBox(height: 16),
                badgeContainer,
              ],
            );
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: greetingColumn),
              const SizedBox(width: 24),
              badgeContainer,
            ],
          );
        },
      ),
    );
  }

  /// KPI Pulse Strip — Real-time metrics across Revenue, Inventory, Hospitality & Staff
  Widget _buildKpiPulseStrip({
    required bool isSwahili,
    required double paidRevenue,
    required int inHandAssetsCount,
    required int totalAssetsCount,
    required int barProductsCount,
    required int activeUsersCount,
  }) {
    return ResponsiveGrid(
      desktopColumns: 4,
      tabletColumns: 2,
      mobileColumns: 1,
      spacing: 12,
      runSpacing: 12,
      children: [
        _buildKpiCard(
          icon: Icons.payments_outlined,
          color: AppColors.primaryBlue,
          label: isSwahili ? 'Mapato Yaliyolipwa' : 'Collected Revenue',
          value: paidRevenue > 0 ? formatTzs(paidRevenue) : 'TZS 0',
          subtext: isSwahili ? 'Ankara zilizolipwa kamili' : 'Verified settlements',
          onTap: () => widget.state.navigateToModule(AppModule.executiveDashboard),
        ),
        _buildKpiCard(
          icon: Icons.qr_code_scanner_rounded,
          color: AppColors.purpleAccent,
          label: isSwahili ? 'Vifaa Kazini / Stoo' : 'Assets Deployed / Store',
          value: '$inHandAssetsCount / $totalAssetsCount',
          subtext: isSwahili ? 'Vilivyokabidhiwa kazini' : 'In circulation & warehouse',
          onTap: () => widget.state.navigateToModule(AppModule.assetManagement),
        ),
        _buildKpiCard(
          icon: Icons.local_bar_rounded,
          color: AppColors.tealAccent,
          label: isSwahili ? 'Katalogi ya Vinywaji' : 'Active Bar Registry',
          value: '$barProductsCount',
          subtext: isSwahili ? 'Vinywaji vilivyosajiliwa' : 'Monitored stock SKU count',
          onTap: () => widget.state.navigateToModule(AppModule.barInventory),
        ),
        _buildKpiCard(
          icon: Icons.badge_outlined,
          color: AppColors.successGreen,
          label: isSwahili ? 'Wafanyakazi Zamu' : 'Active Staff Registry',
          value: '$activeUsersCount',
          subtext: isSwahili ? 'Akaunti zote salama (PIN)' : 'Argon2id credentialed staff',
          onTap: () => widget.state.navigateToModule(AppModule.usersAccess),
        ),
      ],
    );
  }

  Widget _buildKpiCard({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    required String subtext,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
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
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.4,
                        ),
                      ),
                      Text(
                        subtext,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Search & Category Command Bar (Amazon AWS / Odoo App Switcher Filter)
  Widget _buildCommandBar({
    required bool isMobile,
    required bool isSwahili,
    required int totalAppsCount,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Search Box
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: isSwahili ? 'Tafuta mfumo au kituo cha kazi...' : 'Search enterprise app, ledger or workstation...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.primaryBlue),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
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
              filled: true,
              fillColor: AppColors.subtleSurface,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              isDense: true,
            ),
          ),

          const SizedBox(height: 10),

          // Category Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildCategoryPill('all', isSwahili ? 'Mifumo Yote ($totalAppsCount)' : 'All Workspaces ($totalAppsCount)'),
                _buildCategoryPill('operations', isSwahili ? 'Uendeshaji & Vifaa' : 'Operations & Logistics'),
                _buildCategoryPill('hospitality', isSwahili ? 'Baa & Lounge' : 'Bar & Hospitality'),
                _buildCategoryPill('finance', isSwahili ? 'Fedha & Ankara' : 'Finance & Billing'),
                _buildCategoryPill('admin', isSwahili ? 'Uongozi & Wafanyakazi' : 'Governance & IAM'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPill(String id, String label) {
    final isSelected = _selectedCategory == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (val) {
          if (val) setState(() => _selectedCategory = id);
        },
        selectedColor: AppColors.primaryBlue,
        backgroundColor: AppColors.subtleSurface,
        labelStyle: TextStyle(
          fontSize: 11.5,
          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          color: isSelected ? Colors.white : AppColors.textSecondary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: isSelected ? AppColors.primaryBlue : AppColors.borderLight),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
    );
  }

  /// Odoo / AWS Grid App Launcher
  Widget _buildAppLauncherGrid({
    required BuildContext context,
    required List<_HubAppModel> apps,
    required BoxConstraints constraints,
    required AppStrings s,
  }) {
    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 2,
      mobileColumns: 1,
      spacing: 16,
      runSpacing: 16,
      children: apps.map((app) {
        return _buildOdooAppCard(
          context: context,
          app: app,
          s: s,
        );
      }).toList(),
    );
  }

  Widget _buildOdooAppCard({
    required BuildContext context,
    required _HubAppModel app,
    required AppStrings s,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F2544).withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => widget.state.navigateToModule(app.module),
            hoverColor: app.badgeColor.withValues(alpha: 0.04),
            child: Stack(
              children: [
                // Top Color Accent Strip
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 3.5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [app.badgeColor, app.badgeColor.withValues(alpha: 0.25)],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row: App Icon + Status Badge + Open Arrow
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: app.iconBgGradient,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: app.iconBgGradient.first.withValues(alpha: 0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Icon(app.icon, color: Colors.white, size: 24),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  app.title,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  s.hubAuthorizedWorkspaceBadge,
                                  style: TextStyle(
                                    color: app.badgeColor,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Live Indicator Tag
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: app.badgeColor.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: app.badgeColor.withValues(alpha: 0.2)),
                            ),
                            child: Text(
                              app.badgeText,
                              style: TextStyle(
                                color: app.badgeColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Description
                      Text(
                        app.subtitle,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),

                      const SizedBox(height: 16),
                      const Divider(height: 1, color: AppColors.borderLight),
                      const SizedBox(height: 12),

                      // Footer Quick Action Launch Affordance
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.bolt_rounded, size: 14, color: app.badgeColor),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    app.quickActionLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: app.badgeColor,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                s.isSwahili ? 'Fungua' : 'Launch',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.textMuted),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptySearchState(bool isSwahili) {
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
            const Icon(Icons.search_off_rounded, size: 40, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(
              isSwahili ? 'Hakuna mfumo uliopatikana' : 'No workspace matched your query',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isSwahili ? 'Jaribu neno jingine au chagua kategoria ya "Mifumo Yote"' : 'Try adjusting your search terms or filter category',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  /// Recent Security Audit & Forensic Activity Stream
  Widget _buildRecentActivityCard({
    required AppStrings s,
    required bool isSwahili,
    required List<SecurityAuditEntry> logs,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, boxConstraints) {
                final isVeryNarrow = boxConstraints.maxWidth < 420;
                if (isVeryNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.hubRecentActivityTitle,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.subtleSurface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.shield_outlined, size: 12, color: AppColors.primaryBlue),
                            const SizedBox(width: 4),
                            Text(
                              isSwahili ? 'Ulinzi wa Moja kwa Moja' : 'Live Forensic Trail',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      s.hubRecentActivityTitle,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.shield_outlined, size: 12, color: AppColors.primaryBlue),
                          const SizedBox(width: 4),
                          Text(
                            isSwahili ? 'Ulinzi wa Moja kwa Moja' : 'Live Forensic Trail',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 4),
            Text(
              s.hubRecentActivitySub,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12.5,
              ),
            ),
            const Divider(height: 24, color: AppColors.borderLight),
            if (logs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.textMuted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isSwahili
                            ? 'Hakuna matukio ya kiusalama yaliyorekodiwa hivi karibuni. Matendo yote ya mfumo yataonekana hapa.'
                            : 'No recent security audit logs. Immutable system events will appear here in real time.',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...logs.map((log) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildActivityRow(
                      title: '${log.action} · ${log.resource}',
                      subtitle: '${log.actorName} (${log.actorEmployeeCode}) · ${log.businessUnitName}',
                      time: '${log.timestamp.hour.toString().padLeft(2, "0")}:${log.timestamp.minute.toString().padLeft(2, "0")}',
                      icon: log.isSuccess ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                      iconColor: log.isSuccess ? AppColors.successGreen : AppColors.dangerRed,
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityRow({
    required String title,
    required String subtitle,
    required String time,
    required IconData icon,
    required Color iconColor,
  }) {
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 18),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        Text(
          time,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _HubAppModel {
  final AppModule module;
  final String category;
  final String title;
  final String subtitle;
  final String badgeText;
  final Color badgeColor;
  final IconData icon;
  final List<Color> iconBgGradient;
  final String quickActionLabel;

  const _HubAppModel({
    required this.module,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeColor,
    required this.icon,
    required this.iconBgGradient,
    required this.quickActionLabel,
  });
}
