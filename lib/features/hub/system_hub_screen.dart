import 'package:flutter/material.dart';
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
    final persona = state.currentPersona;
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
            eyebrow: 'MAGIQUE BUSINESS OS',
            title: 'Main System Hub',
            subtitle: 'Choose an authorized workspace to continue',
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
                      'GOOD MORNING, $firstName',
                      style: const TextStyle(
                        color: AppColors.cyanAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'What would you like to manage today?',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Your workspace only shows modules authorized for your role.',
                      style: TextStyle(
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
                            const Text(
                              'SIGNED IN AS',
                              style: TextStyle(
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
                              '${authorizedModules.length} MODULES ENABLED',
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
                  title: 'Executive Dashboard',
                  description: 'Director oversight, financial performance, loss exposure, and revenue mix.',
                  metaText: 'TZS 86.4M monthly revenue',
                  icon: Icons.trending_up_rounded,
                  iconColor: AppColors.primaryBlue,
                  iconBg: AppColors.primaryBlueTint,
                  onTap: () => state.navigateToModule(AppModule.executiveDashboard),
                ),
              if (authorizedModules.contains(AppModule.assetManagement))
                _buildWorkspaceCard(
                  title: 'Asset Management',
                  description: 'Requests, secure checkout, returns, and damage control. High-value gear tracking.',
                  metaText: '126 assets registered',
                  icon: Icons.inventory_2_outlined,
                  iconColor: AppColors.purpleAccent,
                  iconBg: AppColors.purpleTint,
                  onTap: () => state.navigateToModule(AppModule.assetManagement),
                ),
              if (authorizedModules.contains(AppModule.barInventory))
                _buildWorkspaceCard(
                  title: 'Bar Stock Control (Coming Soon)',
                  description: 'POS, transfers, blind counts, GRNs, and reconciliation. Dual-store station stock tracking.',
                  metaText: 'Phase 2 Workstream',
                  icon: Icons.local_bar_outlined,
                  iconColor: AppColors.tealAccent,
                  iconBg: AppColors.tealTint,
                  onTap: () => state.navigateToModule(AppModule.barInventory),
                ),
              if (authorizedModules.contains(AppModule.invoiceManagement))
                _buildWorkspaceCard(
                  title: 'Invoice Management (Coming Soon)',
                  description: 'Clients, invoices, payments, electronic receipts, and receivables. TRA/EFD compliance.',
                  metaText: 'Phase 2 Workstream',
                  icon: Icons.receipt_long_outlined,
                  iconColor: AppColors.warningAmber,
                  iconBg: AppColors.warningBg,
                  onTap: () => state.navigateToModule(AppModule.invoiceManagement),
                ),
              if (authorizedModules.contains(AppModule.usersAccess))
                _buildWorkspaceCard(
                  title: 'Users & Access',
                  description: 'Staff accounts, roles, passwords, and authorization PINs. Security compliance.',
                  metaText: '24 active users',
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
                            const Text(
                              'Your Recent Activity',
                              style: TextStyle(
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
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_outline, size: 12, color: AppColors.textMuted),
                                  SizedBox(width: 4),
                                  Text(
                                    'Private to you',
                                    style: TextStyle(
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
                          const Text(
                            'Your Recent Activity',
                            style: TextStyle(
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
                            child: const Row(
                              children: [
                                Icon(Icons.lock_outline, size: 12, color: AppColors.textMuted),
                                SizedBox(width: 4),
                                Text(
                                  'Private to you',
                                  style: TextStyle(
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
                  const Text(
                    'Actions performed using this account',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                  const Divider(height: 24, color: AppColors.borderLight),
                  _buildActivityRow(
                    title: 'Secure login completed',
                    subtitle: 'Chrome · Mikocheni, Dar es Salaam, Tanzania',
                    time: 'Just now',
                    icon: Icons.check_circle_outline_rounded,
                    iconColor: AppColors.successGreen,
                  ),
                  const SizedBox(height: 12),
                  _buildActivityRow(
                    title: 'Previous session ended securely',
                    subtitle: 'No unresolved security alerts',
                    time: 'Yesterday',
                    icon: Icons.verified_outlined,
                    iconColor: AppColors.primaryBlue,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceCard({
    required String title,
    required String description,
    required String metaText,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(20),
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
                    ),
                    child: Icon(icon, color: iconColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'AUTHORIZED WORKSPACE',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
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
              const Divider(color: AppColors.borderLight, height: 1),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      metaText,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Open module',
                        style: TextStyle(
                          color: AppColors.primaryBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, color: AppColors.primaryBlue, size: 14),
                    ],
                  ),
                ],
              ),
            ],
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
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11.5,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          time,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
