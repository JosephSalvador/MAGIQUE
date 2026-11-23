// Enterprise Asset Management Coordinator Scaffold
// Modernized with Interactive Metric Cards, Single Master Workspace, and Contextual Action Drawers.

import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';
import '../../shared/design_system/magique_ui_components.dart';
import '../../shared/widgets/common_widgets.dart';

// Modular Views
import 'presentation/components/mobile_request_bottom_sheet.dart';
import 'presentation/tabs/asset_master_tab.dart';
import 'presentation/tabs/concert_dispatch_tab.dart';
import 'presentation/tabs/holding_portfolio_tab.dart';
import 'presentation/tabs/industrial_label_tab.dart';
import 'presentation/tabs/my_in_hand_gear_tab.dart';
import 'presentation/tabs/quick_register_tab.dart';
import 'presentation/tabs/return_checkin_tab.dart';
import 'presentation/tabs/workshop_repairs_tab.dart';

enum AssetSubScreen {
  masterList,
  inCustody,
  repairs,
  summary,
  myGear,
  // Direct Action Workflows
  register,
  dispatch,
  returns,
  labels,
}

class AssetManagementScreen extends StatefulWidget {
  final AppState state;

  const AssetManagementScreen({super.key, required this.state});

  @override
  State<AssetManagementScreen> createState() => _AssetManagementScreenState();
}

class _AssetManagementScreenState extends State<AssetManagementScreen> {
  AssetItem? _inspectedAssetForLabel;
  String? _dispatchAssetId;
  String? _returnAssetShortTag;
  int? _returnAssetQuantity;
  AssetSubScreen _currentScreen = AssetSubScreen.masterList;

  @override
  void initState() {
    super.initState();
    final role = widget.state.currentRole;
    if (role == UserRole.employeeRequester) {
      _currentScreen = AssetSubScreen.myGear;
    } else {
      _currentScreen = AssetSubScreen.masterList;
    }
  }

  void _navigateTo(AssetSubScreen screen) {
    setState(() => _currentScreen = screen);
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.state.currentRole;
    final strings = AppStrings.of(widget.state.currentLanguage);
    final isSwahili = widget.state.isSwahili;
    final isEmployee = role == UserRole.employeeRequester;
    final isStorekeeper = role == UserRole.assetStoreKeeper;
    final isDirector = role == UserRole.managingDirector;

    // Dynamic Counts and Valuations
    final totalAssetsCount = widget.state.assets.length;
    final totalHoldingValue = widget.state.assets.fold(0.0, (sum, a) => sum + a.valueTzs);
    final totalBookValue = widget.state.assets.fold(0.0, (sum, a) => sum + a.currentBookValueTzs);
    final inCustodyCount = widget.state.assetCheckoutHistory.where((h) => h.returnedAt == null).length;
    final repairCount = widget.state.assets.where((a) => a.status == 'Workshop Repair' || a.isServiceDue).length;
    final myItemsCount = widget.state.assets.where((a) =>
        a.assignedTo != null && a.assignedTo!.contains(widget.state.currentPersona.name.split(' ')[0])).length;

    final isWorkflowActive = _currentScreen == AssetSubScreen.register ||
        _currentScreen == AssetSubScreen.dispatch ||
        _currentScreen == AssetSubScreen.returns ||
        _currentScreen == AssetSubScreen.labels;

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header with Action Toolbar
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ModulePageHeader(
                  eyebrow: _getEyebrowForRole(role, strings),
                  title: _getTitleForRole(role, strings),
                  subtitle: _getSubtitleForRole(role, strings),
                ),
              ),
              if (!isWorkflowActive)
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.end,
                  children: [
                    if (isEmployee)
                      ElevatedButton.icon(
                        onPressed: () => MobileRequestBottomSheet.show(context, widget.state),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                        label: Text(
                          isSwahili ? 'Omba Kifaa' : 'Request Item',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
                      ),
                    if (isStorekeeper || isDirector) ...[
                      ElevatedButton.icon(
                        onPressed: () => _navigateTo(AssetSubScreen.register),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: Text(
                          isSwahili ? 'Sajili Kifaa' : 'New Item',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _navigateTo(AssetSubScreen.dispatch),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        icon: const Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.primaryBlue),
                        label: Text(
                          isSwahili ? 'Kutoa Kazini' : 'Transfer',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _navigateTo(AssetSubScreen.returns),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        icon: const Icon(Icons.keyboard_return_rounded, size: 16, color: AppColors.tealAccent),
                        label: Text(
                          isSwahili ? 'Kupokea' : 'Receive',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _navigateTo(AssetSubScreen.labels),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        icon: const Icon(Icons.qr_code_2_rounded, size: 16, color: AppColors.purpleAccent),
                        label: Text(
                          isSwahili ? 'Stika' : 'Stickers',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // If inside a direct workflow, show Back navigation affordance
          if (isWorkflowActive) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _navigateTo(isEmployee ? AssetSubScreen.myGear : AssetSubScreen.masterList),
                    icon: const Icon(Icons.arrow_back_rounded, size: 16),
                    label: Text(
                      isSwahili ? 'Rudi Kwenye Vifaa' : 'Back to Inventory',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    _getWorkflowTitle(_currentScreen, isSwahili),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
          ] else ...[
            // LAYER 2: INTERACTIVE KPI METRIC STRIP (Click to Filter Table Below)
            if (isEmployee) ...[
              MagiqueInteractiveKpiStrip(
                cards: [
                  MagiqueInteractiveKpiCard(
                    label: isSwahili ? 'Vifaa Vyangu' : 'Items With Me',
                    value: '$myItemsCount Items',
                    subtitle: isSwahili ? 'Ulivyokabidhiwa wewe' : 'In your active custody',
                    icon: Icons.person_pin_rounded,
                    iconColor: AppColors.primaryBlue,
                    iconBg: AppColors.primaryBlueTint,
                    isSelected: _currentScreen == AssetSubScreen.myGear,
                    onTap: () => _navigateTo(AssetSubScreen.myGear),
                  ),
                  MagiqueInteractiveKpiCard(
                    label: isSwahili ? 'Vifaa Vyote Stoo' : 'All Store Items',
                    value: '$totalAssetsCount Items',
                    subtitle: isSwahili ? 'Katalogi kamili ya kampuni' : 'Full company directory',
                    icon: Icons.inventory_2_rounded,
                    iconColor: AppColors.tealAccent,
                    iconBg: AppColors.tealTint,
                    isSelected: _currentScreen == AssetSubScreen.masterList,
                    onTap: () => _navigateTo(AssetSubScreen.masterList),
                  ),
                ],
              ),
            ] else ...[
              MagiqueInteractiveKpiStrip(
                cards: [
                  MagiqueInteractiveKpiCard(
                    label: isSwahili ? 'Vifaa Vyote (All)' : 'All Registered Items',
                    value: '$totalAssetsCount Items',
                    subtitle: 'Current Worth: ${formatTzs(totalBookValue)}',
                    icon: Icons.inventory_2_rounded,
                    iconColor: AppColors.primaryBlue,
                    iconBg: AppColors.primaryBlueTint,
                    isSelected: _currentScreen == AssetSubScreen.masterList,
                    onTap: () => _navigateTo(AssetSubScreen.masterList),
                  ),
                  MagiqueInteractiveKpiCard(
                    label: isSwahili ? 'Vipo Kazini' : 'In Custody / Deployed',
                    value: '$inCustodyCount Items',
                    subtitle: isSwahili ? 'Kwenye shoo & miradi' : 'Active road deployments',
                    icon: Icons.local_shipping_outlined,
                    iconColor: AppColors.warningAmber,
                    iconBg: AppColors.warningBg,
                    isSelected: _currentScreen == AssetSubScreen.inCustody,
                    onTap: () => _navigateTo(AssetSubScreen.inCustody),
                  ),
                  MagiqueInteractiveKpiCard(
                    label: isSwahili ? 'Matengenezo (Fundi)' : 'Maintenance & Repairs',
                    value: '$repairCount Items',
                    subtitle: isSwahili ? 'Vinavyohitaji huduma' : 'Awaiting service/fundi',
                    icon: Icons.build_circle_outlined,
                    iconColor: repairCount > 0 ? AppColors.dangerRed : AppColors.successGreen,
                    iconBg: repairCount > 0 ? AppColors.dangerBg : AppColors.successGreen.withValues(alpha: 0.1),
                    badgeText: repairCount > 0 ? '$repairCount ATTN' : null,
                    badgeColor: AppColors.dangerRed,
                    isSelected: _currentScreen == AssetSubScreen.repairs,
                    onTap: () => _navigateTo(AssetSubScreen.repairs),
                  ),
                  MagiqueInteractiveKpiCard(
                    label: isSwahili ? 'Thamani & Uwekezaji' : 'Portfolio Valuation',
                    value: formatTzs(totalHoldingValue),
                    subtitle: 'Net Worth: ${formatTzs(totalBookValue)}',
                    icon: Icons.insights_rounded,
                    iconColor: AppColors.purpleAccent,
                    iconBg: AppColors.purpleTint,
                    isSelected: _currentScreen == AssetSubScreen.summary,
                    onTap: () => _navigateTo(AssetSubScreen.summary),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
          ],

          // LAYER 3: ACTIVE WORKSPACE
          _buildActiveView(_currentScreen),
        ],
      ),
    );
  }

  Widget _buildActiveView(AssetSubScreen screen) {
    switch (screen) {
      case AssetSubScreen.summary:
        return HoldingPortfolioTab(state: widget.state);

      case AssetSubScreen.masterList:
        return AssetMasterTab(
          state: widget.state,
          onPrintLabel: (asset) {
            setState(() => _inspectedAssetForLabel = asset);
            _navigateTo(AssetSubScreen.labels);
          },
          onQuickDispatch: (asset) {
            setState(() => _dispatchAssetId = asset.id);
            _navigateTo(AssetSubScreen.dispatch);
          },
        );

      case AssetSubScreen.inCustody:
      case AssetSubScreen.dispatch:
        return ConcertDispatchTab(
          state: widget.state,
          initialAssetId: _dispatchAssetId,
          onNavigateToReturn: (shortTag, qty) {
            setState(() {
              _returnAssetShortTag = shortTag;
              _returnAssetQuantity = qty;
            });
            _navigateTo(AssetSubScreen.returns);
          },
        );

      case AssetSubScreen.register:
        return QuickRegisterTab(
          state: widget.state,
          onRegistrationSuccess: () => _navigateTo(AssetSubScreen.masterList),
        );

      case AssetSubScreen.returns:
        return ReturnCheckinTab(
          state: widget.state,
          initialAssetShortTag: _returnAssetShortTag,
          initialQuantity: _returnAssetQuantity,
        );

      case AssetSubScreen.repairs:
        return WorkshopRepairsTab(state: widget.state);

      case AssetSubScreen.myGear:
        return MyInHandGearTab(state: widget.state);

      case AssetSubScreen.labels:
        return IndustrialLabelTab(
          state: widget.state,
          inspectedAsset: _inspectedAssetForLabel,
        );
    }
  }

  String _getWorkflowTitle(AssetSubScreen screen, bool isSwahili) {
    switch (screen) {
      case AssetSubScreen.register:
        return isSwahili ? 'Kusajili Kifaa Kipya' : 'Register New Item';
      case AssetSubScreen.dispatch:
        return isSwahili ? 'Kutoa Vifaa Kazini & Waybill' : 'Item Transfer & Dispatch Manifest';
      case AssetSubScreen.returns:
        return isSwahili ? 'Kupokea & Kukagua Vifaa' : 'Receive & Inspect Returned Items';
      case AssetSubScreen.labels:
        return isSwahili ? 'Uchapishaji wa Stika na Barcode' : 'Barcode & Sticker Studio';
      default:
        return '';
    }
  }

  String _getEyebrowForRole(UserRole role, AppStrings s) {
    switch (role) {
      case UserRole.managingDirector:
        return s.eyebrowOwner;
      case UserRole.assetStoreKeeper:
        return s.eyebrowStore;
      case UserRole.departmentHead:
        return s.eyebrowHead;
      case UserRole.employeeRequester:
        return s.eyebrowEmployee;
      case UserRole.inventoryAuditor:
        return s.eyebrowAuditor;
      default:
        return s.eyebrowDefault;
    }
  }

  String _getTitleForRole(UserRole role, AppStrings s) {
    switch (role) {
      case UserRole.managingDirector:
        return s.titleOwner;
      case UserRole.assetStoreKeeper:
        return s.titleStore;
      case UserRole.departmentHead:
        return s.titleHead;
      case UserRole.employeeRequester:
        return s.titleEmployee;
      case UserRole.inventoryAuditor:
        return s.titleAuditor;
      default:
        return s.titleDefault;
    }
  }

  String _getSubtitleForRole(UserRole role, AppStrings s) {
    switch (role) {
      case UserRole.managingDirector:
        return s.subtitleOwner;
      case UserRole.assetStoreKeeper:
        return s.subtitleStore;
      case UserRole.departmentHead:
        return s.subtitleHead;
      case UserRole.employeeRequester:
        return s.subtitleEmployee;
      default:
        return s.subtitleDefault;
    }
  }
}
