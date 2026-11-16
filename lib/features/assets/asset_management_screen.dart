// Enterprise Asset Management Coordinator Scaffold
// Modularized following global tier-1 clean architecture standards.

import 'package:flutter/material.dart';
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

  List<String> _getScreenTabsForRole(UserRole role) {
    if (role == UserRole.managingDirector) {
      return [
        'Holding Portfolio',
        'Asset Master & Scanner',
        'Gig & Concert Dispatch',
        'Workshop & Repairs',
        'Hybrid Label Viewer',
      ];
    } else if (role == UserRole.employeeRequester) {
      return ['My In-Hand Gear', 'Asset Master & Scanner'];
    } else if (role == UserRole.departmentHead) {
      return ['Holding Portfolio', 'Asset Master & Scanner'];
    } else if (role == UserRole.assetStoreKeeper) {
      return [
        'Asset Master & Scanner',
        'Fast 30-Sec Register',
        'Gig & Concert Dispatch',
        'Return Check-In',
        'Workshop & Repairs',
        'Hybrid Label Viewer',
      ];
    } else {
      return ['Asset Master & Scanner', 'Hybrid Label Viewer'];
    }
  }

  void _navigateToTab(String tabName, List<String> screenTabs) {
    final idx = screenTabs.indexOf(tabName);
    if (idx != -1) {
      widget.state.setSubScreen(idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.state.currentRole;
    final screenTabs = _getScreenTabsForRole(role);
    final currentIndex = widget.state.subScreenIndex.clamp(0, screenTabs.length - 1);
    final activeTab = screenTabs[currentIndex];

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: _getEyebrowForRole(role),
            title: _getTitleForRole(role),
            subtitle: _getSubtitleForRole(role),
          ),

          // Sub-screen Navigation Tabs
          ModuleScreensBar(
            screens: screenTabs,
            selectedIndex: currentIndex,
            onSelected: (idx) => widget.state.setSubScreen(idx),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Active Modular Tab View
          _buildActiveTab(activeTab, screenTabs),
        ],
      ),
    );
  }

  Widget _buildActiveTab(String tabName, List<String> screenTabs) {
    switch (tabName) {
      case 'Holding Portfolio':
        return HoldingPortfolioTab(state: widget.state);

      case 'Asset Master & Scanner':
        return AssetMasterTab(
          state: widget.state,
          onPrintLabel: (asset) {
            setState(() => _inspectedAssetForLabel = asset);
            _navigateToTab('Hybrid Label Viewer', screenTabs);
          },
          onQuickDispatch: (asset) {
            setState(() => _dispatchAssetId = asset.id);
            _navigateToTab('Gig & Concert Dispatch', screenTabs);
          },
        );

      case 'Fast 30-Sec Register':
        return QuickRegisterTab(
          state: widget.state,
          onRegistrationSuccess: () => _navigateToTab('Asset Master & Scanner', screenTabs),
        );

      case 'Gig & Concert Dispatch':
        return ConcertDispatchTab(
          state: widget.state,
          initialAssetId: _dispatchAssetId,
          onNavigateToReturn: (shortTag, qty) {
            setState(() {
              _returnAssetShortTag = shortTag;
              _returnAssetQuantity = qty;
            });
            _navigateToTab('Return Check-In', screenTabs);
          },
        );

      case 'Return Check-In':
        return ReturnCheckinTab(
          state: widget.state,
          initialAssetShortTag: _returnAssetShortTag,
          initialQuantity: _returnAssetQuantity,
        );

      case 'Workshop & Repairs':
        return WorkshopRepairsTab(state: widget.state);

      case 'My In-Hand Gear':
        return MyInHandGearTab(state: widget.state);

      case 'Hybrid Label Viewer':
        return IndustrialLabelTab(
          state: widget.state,
          inspectedAsset: _inspectedAssetForLabel,
        );

      default:
        return AssetMasterTab(
          state: widget.state,
          onPrintLabel: (asset) {
            setState(() => _inspectedAssetForLabel = asset);
            _navigateToTab('Hybrid Label Viewer', screenTabs);
          },
        );
    }
  }

  String _getEyebrowForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'EXECUTIVE CONSOLIDATED AUDIT & HOLDING VALUATION';
      case UserRole.assetStoreKeeper:
        return 'STORE LOGISTICS & CHAIN OF CUSTODY DISPATCH';
      case UserRole.departmentHead:
        return 'DEPARTMENT REQUISITION & APPROVAL GATEWAY';
      case UserRole.employeeRequester:
        return 'PERSONAL FIELD GEAR & EQUIPMENT CHECKOUT';
      case UserRole.inventoryAuditor:
        return 'INDEPENDENT COMPLIANCE & PHYSICAL VERIFICATION';
      default:
        return 'MAGIQUE GROUP ASSET MANAGEMENT';
    }
  }

  String _getTitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'Holding Assets & Capitalization Portfolio';
      case UserRole.assetStoreKeeper:
        return 'Store Logistics, Concert Dispatches & Repairs';
      case UserRole.departmentHead:
        return 'Department Equipment Bookings & Approvals';
      case UserRole.employeeRequester:
        return 'My Active Gear & Equipment Requests';
      case UserRole.inventoryAuditor:
        return 'Multi-Company Physical Audit & Verification';
      default:
        return 'Hardware & Equipment Ledger';
    }
  }

  String _getSubtitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'Consolidated valuation across Magique Studios, Lounge, and Events. Real-time capitalization, field utilization, and repair claims.';
      case UserRole.assetStoreKeeper:
        return 'Fast 30-sec registration, concert truck packing, barcode/QR gun scanning, and deferred repair cost settlement.';
      case UserRole.departmentHead:
        return 'Review, approve, or reject equipment booking requisitions submitted by team members.';
      case UserRole.employeeRequester:
        return 'Hardware currently checked out in your custody with argon-signed handover receipts.';
      default:
        return 'Comprehensive inventory tracking, optical scanning, and chain-of-custody verification.';
    }
  }
}
