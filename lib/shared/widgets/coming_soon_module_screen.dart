import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import 'common_widgets.dart';

class ComingSoonModuleScreen extends StatelessWidget {
  final AppState state;
  final String moduleTitle;
  final String moduleEyebrow;
  final String moduleDescription;
  final IconData moduleIcon;
  final Color accentColor;
  final List<String> plannedFeatures;

  const ComingSoonModuleScreen({
    super.key,
    required this.state,
    required this.moduleTitle,
    required this.moduleEyebrow,
    required this.moduleDescription,
    required this.moduleIcon,
    this.accentColor = AppColors.primaryBlue,
    required this.plannedFeatures,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ModulePageHeader(
            eyebrow: moduleEyebrow,
            title: moduleTitle,
            subtitle: moduleDescription,
          ),
          const SizedBox(height: 24),
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.borderLight),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.12),
                          shape: BoxShape.circle,
                          border: Border.all(color: accentColor.withOpacity(0.3), width: 2),
                        ),
                        child: Center(
                          child: Icon(moduleIcon, color: accentColor, size: 40),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.warningAmber.withOpacity(0.4)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.hourglass_top_rounded, color: AppColors.warningAmber, size: 16),
                            SizedBox(width: 8),
                            Text(
                              'PHASE 2 WORKSTREAM — COMING SOON',
                              style: TextStyle(
                                color: AppColors.warningAmber,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        moduleTitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        moduleDescription,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13.5,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 28),
                      const Divider(color: AppColors.borderLight),
                      const SizedBox(height: 20),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Upcoming Specifications & Features',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final feature in plannedFeatures) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                margin: const EdgeInsets.only(top: 3),
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryBlueTint,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.check, size: 12, color: AppColors.primaryBlue),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  feature,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => state.navigateToModule(AppModule.assetManagement),
                            icon: const Icon(Icons.inventory_2_outlined, size: 16),
                            label: const Text('Go to Live Asset Management'),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () => state.navigateToModule(AppModule.usersAccess),
                            icon: const Icon(Icons.shield_outlined, size: 16),
                            label: const Text('Go to RBAC & IAM Control'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
