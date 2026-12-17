import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';

class PendingActivationScreen extends StatelessWidget {
  final AppState state;

  const PendingActivationScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final persona = state.currentPersona;
    final s = AppStrings.of(state.currentLanguage);
    final sw = state.isSwahili;

    return Scaffold(
      backgroundColor: AppColors.workspaceBg,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.borderLight),
              ),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Amber Traffic-Light Icon
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: AppColors.warningAmberBg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.warningAmber.withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.hourglass_top_rounded,
                          color: AppColors.warningAmber,
                          size: 34,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    MagiqueStatusBadge.trafficLight(
                      status: s.statusWaitingApproval,
                      tone: TrafficLightTone.amber,
                    ),
                    const SizedBox(height: 14),

                    Text(
                      sw ? 'Akaunti Inasubiri' : 'Pending Account',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      sw ? 'Wasiliana na Admin kukubali' : 'Contact Admin for approval',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Compact Details Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow(sw ? 'Jina' : 'Name', persona.name),
                          const Divider(height: 18),
                          _buildDetailRow(s.loginEmailLabel, persona.email),
                          const Divider(height: 18),
                          _buildDetailRow(sw ? 'Idara' : 'Department', persona.department),
                          const Divider(height: 18),
                          _buildDetailRow(
                            sw ? 'Kampuni' : 'Company',
                            persona.businessUnitName ?? 'Magique Group',
                          ),
                          const Divider(height: 18),
                          _buildDetailRow(
                            sw ? 'Hali' : 'Status',
                            s.statusWaitingApproval,
                            isWarning: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Action Buttons (48px minimum touch height)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => state.logout(),
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: Text(s.signOutTooltip),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              foregroundColor: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(s.statusWaitingApproval),
                                  backgroundColor: AppColors.warningAmber,
                                ),
                              );
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: Text(s.refreshLabel),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isWarning = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isWarning ? AppColors.warningAmber : AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
