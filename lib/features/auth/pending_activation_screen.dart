import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common_widgets.dart';

class PendingActivationScreen extends StatelessWidget {
  final AppState state;

  const PendingActivationScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final persona = state.currentPersona;

    return Scaffold(
      backgroundColor: AppColors.workspaceBg,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.borderLight),
              ),
              child: Padding(
                padding: const EdgeInsets.all(36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Shield Icon with Warning Glow
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.warningAmber.withOpacity(0.3), width: 2),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.shield_outlined,
                          color: AppColors.warningAmber,
                          size: 38,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Badge: Zero-Trust Holding Queue
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.warningAmber.withOpacity(0.4)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.hourglass_top_rounded, color: AppColors.warningAmber, size: 14),
                          SizedBox(width: 6),
                          Text(
                            'ZERO-TRUST HOLDING QUEUE ACTIVE',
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

                    const Text(
                      'Account Awaiting Activation',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),

                    Text(
                      'Hello ${persona.name}, your registration was received successfully. In compliance with Magique Group Enterprise Security Policy, newly registered accounts have 0 module access until approved.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Details Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow('Applicant Name', persona.name),
                          const Divider(height: 18),
                          _buildDetailRow('Work Email', persona.email),
                          const Divider(height: 18),
                          _buildDetailRow('Provisional Code', 'REG-2026-089'),
                          const Divider(height: 18),
                          _buildDetailRow('Applied Department', persona.department),
                          const Divider(height: 18),
                          _buildDetailRow('Target Subsidiary', persona.businessUnitName ?? 'Magique Group'),
                          const Divider(height: 18),
                          _buildDetailRow('Office Location', persona.officeLocation ?? 'Oysterbay Promenade'),
                          const Divider(height: 18),
                          _buildDetailRow(
                            'Access Permissions',
                            '0 modules (Completely isolated)',
                            isWarning: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Enterprise Security Advice
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueTint.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primaryBlue.withOpacity(0.15)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline_rounded, color: AppColors.primaryBlue, size: 18),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Please contact your Department Head, System Administrator, or Managing Director to activate your staff credentials and assign your official employee code (EMP-XXX).',
                              style: TextStyle(
                                color: AppColors.primaryBlue,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => state.logout(),
                            icon: const Icon(Icons.logout_rounded, size: 16),
                            label: const Text('Sign Out'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              foregroundColor: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Verification query sent. Account is still awaiting administrator activation.'),
                                  backgroundColor: AppColors.warningAmber,
                                ),
                              );
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Refresh Status'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              backgroundColor: AppColors.primaryBlue,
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
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        Text(
          value,
          style: TextStyle(
            color: isWarning ? AppColors.warningAmber : AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
