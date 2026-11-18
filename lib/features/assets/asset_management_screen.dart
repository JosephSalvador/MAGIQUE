// Enterprise Asset Management Coordinator Scaffold
// Modularized following global tier-1 clean architecture standards.

import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

// Modular Tabs
import 'presentation/tabs/asset_master_tab.dart';
import 'presentation/tabs/concert_dispatch_tab.dart';
import 'presentation/tabs/holding_portfolio_tab.dart';
import 'presentation/tabs/industrial_label_tab.dart';
import 'presentation/tabs/my_in_hand_gear_tab.dart';
import 'presentation/tabs/quick_register_tab.dart';
import 'presentation/tabs/return_checkin_tab.dart';
import 'presentation/tabs/workshop_repairs_tab.dart';

enum AssetSubScreen {
  summary,
  masterList,
  register,
  dispatch,
  returns,
  repairs,
  myGear,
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

  List<AssetSubScreen> _getScreensForRole(UserRole role) {
    if (role == UserRole.managingDirector) {
      return [
        AssetSubScreen.summary,
        AssetSubScreen.masterList,
        AssetSubScreen.dispatch,
        AssetSubScreen.repairs,
        AssetSubScreen.labels,
      ];
    } else if (role == UserRole.employeeRequester) {
      return [AssetSubScreen.myGear, AssetSubScreen.masterList];
    } else if (role == UserRole.departmentHead) {
      return [AssetSubScreen.summary, AssetSubScreen.masterList];
    } else if (role == UserRole.assetStoreKeeper) {
      return [
        AssetSubScreen.masterList,
        AssetSubScreen.register,
        AssetSubScreen.dispatch,
        AssetSubScreen.returns,
        AssetSubScreen.repairs,
        AssetSubScreen.labels,
      ];
    } else {
      return [AssetSubScreen.masterList, AssetSubScreen.labels];
    }
  }

  String _getScreenTitle(AssetSubScreen screen, AppStrings s) {
    switch (screen) {
      case AssetSubScreen.summary:
        return s.tabItemsSummary;
      case AssetSubScreen.masterList:
        return s.tabAllItems;
      case AssetSubScreen.register:
        return s.tabRegisterNew;
      case AssetSubScreen.dispatch:
        return s.tabDispatch;
      case AssetSubScreen.returns:
        return s.tabReturn;
      case AssetSubScreen.repairs:
        return s.tabRepairs;
      case AssetSubScreen.myGear:
        return s.tabMyItems;
      case AssetSubScreen.labels:
        return s.tabPrintSticker;
    }
  }

  void _navigateToScreen(AssetSubScreen screen, List<AssetSubScreen> screens) {
    final idx = screens.indexOf(screen);
    if (idx != -1) {
      widget.state.setSubScreen(idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.state.currentRole;
    final strings = AppStrings.of(widget.state.currentLanguage);
    final screens = _getScreensForRole(role);
    final screenTitles = screens.map((sc) => _getScreenTitle(sc, strings)).toList();
    final currentIndex = widget.state.subScreenIndex.clamp(0, screens.length - 1);
    final activeScreen = screens[currentIndex];

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: _getEyebrowForRole(role, strings),
            title: _getTitleForRole(role, strings),
            subtitle: _getSubtitleForRole(role, strings),
          ),

          // Sub-screen Navigation Tabs
          ModuleScreensBar(
            screens: screenTitles,
            selectedIndex: currentIndex,
            onSelected: (idx) => widget.state.setSubScreen(idx),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Active Modular Tab View
          _buildActiveTab(activeScreen, screens),
        ],
      ),
    );
  }

  Widget _buildActiveTab(AssetSubScreen screen, List<AssetSubScreen> screens) {
    switch (screen) {
      case AssetSubScreen.summary:
        return HoldingPortfolioTab(state: widget.state);

      case AssetSubScreen.masterList:
        return AssetMasterTab(
          state: widget.state,
          onPrintLabel: (asset) {
            setState(() => _inspectedAssetForLabel = asset);
            _navigateToScreen(AssetSubScreen.labels, screens);
          },
          onQuickDispatch: (asset) {
            setState(() => _dispatchAssetId = asset.id);
            _navigateToScreen(AssetSubScreen.dispatch, screens);
          },
        );

      case AssetSubScreen.register:
        return QuickRegisterTab(
          state: widget.state,
          onRegistrationSuccess: () => _navigateToScreen(AssetSubScreen.masterList, screens),
        );

      case AssetSubScreen.dispatch:
        return ConcertDispatchTab(
          state: widget.state,
          initialAssetId: _dispatchAssetId,
          onNavigateToReturn: (shortTag, qty) {
            setState(() {
              _returnAssetShortTag = shortTag;
              _returnAssetQuantity = qty;
            });
            _navigateToScreen(AssetSubScreen.returns, screens);
          },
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
