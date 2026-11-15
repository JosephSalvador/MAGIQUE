import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

class SettingsScreen extends StatelessWidget {
  final AppState state;

  const SettingsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: 'SYSTEM CONFIGURATION',
            title: 'Organization & Security Settings',
            subtitle: 'Company metadata, loss prevention policies, and audit configurations',
          ),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Company Details & Legal Entity',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSettingRow('Operating Company', 'Magical Network (Magique Group Ltd.)'),
                  _buildSettingRow('Physical Headquarters', 'Mikocheni, Industrial Way Road, Suredi Street, Dar es Salaam'),
                  _buildSettingRow('Tax Identification (TIN)', '145-882-901'),
                  _buildSettingRow('VAT Registration Number', 'VRN: 40-228193-X'),
                  _buildSettingRow('Primary Operating Currency', 'Tanzanian Shilling (TZS)'),
                  _buildSettingRow('Corporate Contact', 'info@magicalnetwork.co.tz · +255 686 430 127'),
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
                  const Text(
                    'Security & Chain-of-Custody Policies',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSwitchPolicy('Enforce Dual-PIN Equipment Sign-Off', 'Store Keeper + Employee must both enter PIN', true),
                  _buildSwitchPolicy('Strict No Ticket No Pour Bar Protocol', 'Bartenders cannot dispense drinks without POS ticket', true),
                  _buildSwitchPolicy('Blind Physical Audits', 'Mask theoretical inventory figures from auditors until locked', true),
                  _buildSwitchPolicy('Immutable Sequential Invoicing', 'Disallow invoice deletion and gaps in number sequences', true),
                  _buildSwitchPolicy('90-Day Staff PIN Rotation', 'Require employees to rotate authorization PINs every quarter', true),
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
