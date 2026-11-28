import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

class SystemHubScreen extends StatelessWidget {
  final AppState state;

  const SystemHubScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final persona = state.currentPersona;
    final paidRevenue = state.invoices
        .where((inv) => inv.status.toLowerCase() == 'paid')
        .fold(0.0, (sum, inv) => sum + inv.totalAmount);
    final activeUsersCount = state.employees.length;
    final liveRecentLogs = state.securityAuditLogs.take(5).toList();
    final firstName = persona.name.split(' ').first.toUpperCase();
    final authorizedModules = persona.authorizedModules
        .where((m) => m != AppModule.systemHub && m != AppModule.settings)
        .toList();

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: s.hubEyebrow,
            title: s.hubTitle,
            subtitle: s.hubSubtitle,
          ),

          // Greeting Gradient Banner
          Container(
            padding: const EdgeInsets.all(24),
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
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.heroGradientStart.withOpacity(0.3),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 600;
                final content = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.greetingGoodMorning(firstName),
                      style: const TextStyle(
                        color: AppColors.cyanAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.hubQuestion,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.hubAuthorizedNote,
                      style: const TextStyle(
                        color: AppColors.sidebarTextMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                );

                final badge = Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withOpacity(0.12)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.verified_user_outlined, color: AppColors.cyanAccent, size: 20),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.hubSignedInAs,
                              style: const TextStyle(
                                color: AppColors.sidebarTextMuted,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                              ),
                            ),
                            Text(
                              persona.title,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.hubModulesCount(authorizedModules.length),
                              style: const TextStyle(
                                color: AppColors.cyanAccent,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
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
                      content,
                      const SizedBox(height: 18),
                      badge,
                    ],
                  );
                }

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: content),
                    const SizedBox(width: 20),
                    badge,
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 24),

          // Authorized Workspaces Grid
          ResponsiveGrid(
            desktopColumns: 2,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: 16,
            runSpacing: 16,
            children: [
              if (authorizedModules.contains(AppModule.executiveDashboard))
                _buildWorkspaceCard(
                  badgeLabel: s.hubAuthorizedWorkspaceBadge,
                  title: s.menuExecutiveDashboard,
                  description: s.hubCardExecDesc,
                  metaText: paidRevenue > 0
                      ? (s.isSwahili ? 'Mapato: ${formatTzs(paidRevenue)}' : 'Revenue: ${formatTzs(paidRevenue)}')
                      : (s.isSwahili ? 'Hakuna mapato yaliyorekodiwa' : 'TZS 0 Revenue'),
                  icon: Icons.trending_up_rounded,
                  iconColor: AppColors.primaryBlue,
                  iconBg: AppColors.primaryBlueTint,
                  onTap: () => state.navigateToModule(AppModule.executiveDashboard),
                ),
              if (authorizedModules.contains(AppModule.assetManagement))
                _buildWorkspaceCard(
                  badgeLabel: s.hubAuthorizedWorkspaceBadge,
                  title: s.menuAssetManagement,
                  description: s.hubCardAssetsDesc,
                  metaText: s.isSwahili
                      ? 'Vifaa ${state.visibleAssets.length} vimesajiliwa'
                      : '${state.visibleAssets.length} assets registered',
                  icon: Icons.inventory_2_outlined,
                  iconColor: AppColors.purpleAccent,
                  iconBg: AppColors.purpleTint,
                  onTap: () => state.navigateToModule(AppModule.assetManagement),
                ),
              if (authorizedModules.contains(AppModule.barInventory))
                _buildWorkspaceCard(
                  badgeLabel: s.hubAuthorizedWorkspaceBadge,
                  title: s.menuBarStock,
                  description: s.hubCardBarDesc,
                  metaText: state.barProducts.isNotEmpty
                      ? (s.isSwahili ? 'Bidhaa ${state.barProducts.length} zipo' : '${state.barProducts.length} bar products')
                      : (s.isSwahili ? 'Baa: Hakuna bidhaa' : '0 bar items recorded'),
                  icon: Icons.local_bar_outlined,
                  iconColor: AppColors.tealAccent,
                  iconBg: AppColors.tealTint,
                  onTap: () => state.navigateToModule(AppModule.barInventory),
                ),
              if (authorizedModules.contains(AppModule.invoiceManagement))
                _buildWorkspaceCard(
                  badgeLabel: s.hubAuthorizedWorkspaceBadge,
                  title: s.menuInvoices,
                  description: s.hubCardInvoicesDesc,
                  metaText: state.invoices.isNotEmpty
                      ? (s.isSwahili ? 'Ankara ${state.invoices.length} zipo' : '${state.invoices.length} active invoices')
                      : (s.isSwahili ? 'Hakuna ankara' : '0 invoices recorded'),
                  icon: Icons.receipt_long_outlined,
                  iconColor: AppColors.warningAmber,
                  iconBg: AppColors.warningBg,
                  onTap: () => state.navigateToModule(AppModule.invoiceManagement),
                ),
              if (authorizedModules.contains(AppModule.usersAccess))
                _buildWorkspaceCard(
                  badgeLabel: s.hubAuthorizedWorkspaceBadge,
                  title: s.menuUsersAccess,
                  description: s.hubCardUsersDesc,
                  metaText: s.isSwahili
                      ? 'Wafanyakazi $activeUsersCount wapo kazini'
                      : '$activeUsersCount active users',
                  icon: Icons.admin_panel_settings_outlined,
                  iconColor: AppColors.successGreen,
                  iconBg: AppColors.successBg,
                  onTap: () => state.navigateToModule(AppModule.usersAccess),
                ),
            ],
          ),

          const SizedBox(height: 24),

          // Your Recent Activity Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, boxConstraints) {
                      final isVeryNarrow = boxConstraints.maxWidth < 360;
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
                                  const Icon(Icons.lock_outline, size: 12, color: AppColors.textMuted),
                                  const SizedBox(width: 4),
                                  Text(
                                    s.hubPrivateToYou,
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
                              children: [
                                const Icon(Icons.lock_outline, size: 12, color: AppColors.textMuted),
                                const SizedBox(width: 4),
                                Text(
                                  s.hubPrivateToYou,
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
                  if (liveRecentLogs.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.textMuted),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              s.isSwahili
                                  ? 'Hakuna matukio yaliyorekodiwa hivi karibuni. Matendo ya mfumo yataonekana hapa.'
                                  : 'No recent activity records. Forensic system logs will appear here live.',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...liveRecentLogs.map((log) => Padding(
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
          ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceCard({
    required String badgeLabel,
    required String title,
    required String description,
    required String metaText,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F2544).withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            hoverColor: iconColor.withValues(alpha: 0.04),
            child: Stack(
              children: [
                // Top module color accent strip
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 3.5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [iconColor, iconColor.withValues(alpha: 0.25)],
                      ),
                    ),
                  ),
                ),
                // Soft corner wash
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [iconColor.withValues(alpha: 0.05), Colors.transparent],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: iconBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: iconColor.withValues(alpha: 0.22)),
                            ),
                            child: Icon(icon, color: iconColor, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              badgeLabel,
                              style: TextStyle(
                                color: iconColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                          Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.textMuted),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: iconBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: iconColor.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, size: 7, color: iconColor),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                metaText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: iconColor,
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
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
