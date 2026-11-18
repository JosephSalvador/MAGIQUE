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
        'Hesabu ya Vifaa',
        'Orodha ya Vifaa',
        'Kutoa Vifaa Kazini',
        'Vifaa Vibovu / Fundi',
        'Chapa Stika ya Kifaa',
      ];
    } else if (role == UserRole.employeeRequester) {
      return ['Vifaa Nilivyonavyo', 'Orodha ya Vifaa'];
    } else if (role == UserRole.departmentHead) {
      return ['Hesabu ya Vifaa', 'Orodha ya Vifaa'];
    } else if (role == UserRole.assetStoreKeeper) {
      return [
        'Orodha ya Vifaa',
        'Sajili Kifaa Kipya',
        'Kutoa Vifaa Kazini',
        'Kupokea Vifaa Vilivyorudi',
        'Vifaa Vibovu / Fundi',
        'Chapa Stika ya Kifaa',
      ];
    } else {
      return ['Orodha ya Vifaa', 'Chapa Stika ya Kifaa'];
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
      case 'Hesabu ya Vifaa':
        return HoldingPortfolioTab(state: widget.state);

      case 'Orodha ya Vifaa':
        return AssetMasterTab(
          state: widget.state,
          onPrintLabel: (asset) {
            setState(() => _inspectedAssetForLabel = asset);
            _navigateToTab('Chapa Stika ya Kifaa', screenTabs);
          },
          onQuickDispatch: (asset) {
            setState(() => _dispatchAssetId = asset.id);
            _navigateToTab('Kutoa Vifaa Kazini', screenTabs);
          },
        );

      case 'Sajili Kifaa Kipya':
        return QuickRegisterTab(
          state: widget.state,
          onRegistrationSuccess: () => _navigateToTab('Orodha ya Vifaa', screenTabs),
        );

      case 'Kutoa Vifaa Kazini':
        return ConcertDispatchTab(
          state: widget.state,
          initialAssetId: _dispatchAssetId,
          onNavigateToReturn: (shortTag, qty) {
            setState(() {
              _returnAssetShortTag = shortTag;
              _returnAssetQuantity = qty;
            });
            _navigateToTab('Kupokea Vifaa Vilivyorudi', screenTabs);
          },
        );

      case 'Kupokea Vifaa Vilivyorudi':
        return ReturnCheckinTab(
          state: widget.state,
          initialAssetShortTag: _returnAssetShortTag,
          initialQuantity: _returnAssetQuantity,
        );

      case 'Vifaa Vibovu / Fundi':
        return WorkshopRepairsTab(state: widget.state);

      case 'Vifaa Nilivyonavyo':
        return MyInHandGearTab(state: widget.state);

      case 'Chapa Stika ya Kifaa':
        return IndustrialLabelTab(
          state: widget.state,
          inspectedAsset: _inspectedAssetForLabel,
        );

      default:
        return AssetMasterTab(
          state: widget.state,
          onPrintLabel: (asset) {
            setState(() => _inspectedAssetForLabel = asset);
            _navigateToTab('Chapa Stika ya Kifaa', screenTabs);
          },
        );
    }
  }

  String _getEyebrowForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'MAGIQUE GROUP • USIMAMIZI WA VIFAA NA THAMANI YAKE';
      case UserRole.assetStoreKeeper:
        return 'STOO YA VIFAA • KUTOA NA KUPOKEA VIFAA';
      case UserRole.departmentHead:
        return 'IDARA • MAOMBI NA UTHIBITISHO WA VIFAA';
      case UserRole.employeeRequester:
        return 'MFANYAKAZI • VIFAA NILIVYONAVYO MKONONI';
      case UserRole.inventoryAuditor:
        return 'UKAGUZI • KUHAKIKI VIFAA VYOTE VILIPO';
      default:
        return 'MAGIQUE GROUP • USIMAMIZI WA VIFAA';
    }
  }

  String _getTitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'Hesabu na Thamani ya Vifaa Vyote';
      case UserRole.assetStoreKeeper:
        return 'Kutoa, Kupokea na Kutengeneza Vifaa';
      case UserRole.departmentHead:
        return 'Maombi na Idhini ya Vifaa vya Kazi';
      case UserRole.employeeRequester:
        return 'Vifaa Nilivyokabidhiwa Mimi';
      case UserRole.inventoryAuditor:
        return 'Ukaguzi na Uhakiki wa Vifaa';
      default:
        return 'Usimamizi wa Vifaa vya Kampuni';
    }
  }

  String _getSubtitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'Thamani ya vifaa vya Magique Studios, Lounge, na Events. Vifaa vilivyopo kazini, stoo, na vile vinavyotengenezwa.';
      case UserRole.assetStoreKeeper:
        return 'Sajili vifaa vipya kwa urahisi, toa vifaa vya kwenda kazini, pokea vifaa vilivyorudi, na peleka vibovu kwa fundi.';
      case UserRole.departmentHead:
        return 'Kagua na kubali au kukataa maombi ya vifaa yaliyotumwa na wafanyakazi wa timu yako.';
      case UserRole.employeeRequester:
        return 'Orodha ya vifaa ulivyokabidhiwa na stoo kwa ajili ya kazi. Hakikisha vinarudi salama.';
      default:
        return 'Kufuatilia vifaa vyote, kuscan barcode na QR code, na kujua nani anacho chombo kipi.';
    }
  }
}
