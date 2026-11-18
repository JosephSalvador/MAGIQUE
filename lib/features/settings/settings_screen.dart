import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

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
