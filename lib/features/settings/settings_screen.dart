import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/widgets/top_header_bar.dart';

class SettingsScreen extends StatelessWidget {
  final AppState state;

  const SettingsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: s.settingsEyebrow,
            title: s.settingsTitle,
            subtitle: s.settingsSubtitle,
          ),

          // Subsidiaries & Legal Entities Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.isSwahili
                                ? 'Makampuni na Idara za Magique Group'
                                : 'Magique Group Legal Entities & Subsidiaries',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            state.isSwahili
                                ? 'Orodha ya makampuni yote yaliyosajiliwa chini ya muundo wa holding.'
                                : 'All operating subsidiaries configured under the multi-company holding group.',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        onPressed: () => showRegisterCompanyDialog(context, state),
                        icon: const Icon(Icons.add_business_rounded, size: 16),
                        label: Text(s.btnRegisterNewCompany),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  for (final bu in state.businessUnits) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              bu.code,
                              style: const TextStyle(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  bu.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${bu.businessType} · ${bu.officeLocation}',
                                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'TIN: ${bu.tinNumber ?? "N/A"}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                                ),
                                if (bu.vrnNumber != null)
                                  Text(
                                    'VRN: ${bu.vrnNumber}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.successBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              state.isSwahili ? 'Inafanya Kazi' : 'Active Subsidiary',
                              style: const TextStyle(
                                color: AppColors.successGreen,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: AppColors.borderLight, height: 1),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Headquarters & Holding Details
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.settingsCardCompany,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSettingRow(s.settingsLabelOperatingCompany, 'Magical Network (Magique Group Ltd.)'),
                  _buildSettingRow(s.settingsLabelHQ, 'Mikocheni, Industrial Way Road, Suredi Street, Dar es Salaam'),
                  _buildSettingRow(s.settingsLabelTIN, '145-882-901'),
                  _buildSettingRow(s.settingsLabelVRN, 'VRN: 40-228193-X'),
                  _buildSettingRow(s.settingsLabelCurrency, s.isSwahili ? 'Shilingi ya Tanzania (TZS)' : 'Tanzanian Shilling (TZS)'),
                  _buildSettingRow(s.settingsLabelContact, 'info@magicalnetwork.co.tz · +255 686 430 127'),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Policies
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.settingsCardPolicies,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSwitchPolicy(s.settingsPolicyDualPin, s.settingsPolicyDualPinSub, true),
                  _buildSwitchPolicy(s.settingsPolicyBarTicket, s.settingsPolicyBarTicketSub, true),
                  _buildSwitchPolicy(s.settingsPolicyBlindAudit, s.settingsPolicyBlindAuditSub, true),
                  _buildSwitchPolicy(s.settingsPolicyInvoicing, s.settingsPolicyInvoicingSub, true),
                  _buildSwitchPolicy(s.settingsPolicyPinRotation, s.settingsPolicyPinRotationSub, true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w600)),
          Text(value, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildSwitchPolicy(String title, String subtitle, bool isEnabled) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ],
            ),
          ),
          Switch(
            value: isEnabled,
            activeThumbColor: AppColors.primaryBlue,
            onChanged: (val) {},
          ),
        ],
      ),
    );
  }
}
