// Enterprise Asset Management Coordinator Scaffold
// Modernized with Interactive Metric Cards, Single Master Workspace, and Contextual Action Drawers.

import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';

// Modular Views
import 'presentation/components/minimal_gate_pass_dialog.dart';
import 'presentation/components/mobile_request_bottom_sheet.dart';
import 'presentation/tabs/asset_master_tab.dart';
import 'presentation/tabs/concert_dispatch_tab.dart';
import 'presentation/tabs/holding_portfolio_tab.dart';
import 'presentation/tabs/incoming_requisitions_tab.dart';
import 'presentation/tabs/industrial_label_tab.dart';
import 'presentation/tabs/my_in_hand_gear_tab.dart';
import 'presentation/tabs/quick_register_tab.dart';
import 'presentation/tabs/return_checkin_tab.dart';
import 'presentation/tabs/workshop_repairs_tab.dart';

enum AssetSubScreen {
  masterList,
  requisitions,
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
    _applySubScreenFromState();
  }

  @override
  void didUpdateWidget(covariant AssetManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _applySubScreenFromState();
  }

  void _applySubScreenFromState() {
    final role = widget.state.currentRole;
    final persona = widget.state.currentPersona;
    if (role == UserRole.employeeRequester) {
      _currentScreen = widget.state.subScreenIndex == 1
          ? AssetSubScreen.masterList
          : AssetSubScreen.myGear;
      return;
    }
    // Subscreen index mapped from Cloudflare-style sidebar with capability enforcement
    switch (widget.state.subScreenIndex) {
      case 0:
        _currentScreen = AssetSubScreen.masterList;
        break;
      case 1:
        _currentScreen = AssetSubScreen.requisitions;
        break;
      case 2:
        _currentScreen = (persona.hasCapability(UserCapability.dispatchAssets) || persona.isGroupOwner)
            ? AssetSubScreen.dispatch
            : AssetSubScreen.masterList;
        break;
      case 3:
        _currentScreen = (persona.hasCapability(UserCapability.checkInAssets) || persona.isGroupOwner)
            ? AssetSubScreen.returns
            : AssetSubScreen.masterList;
        break;
      case 4:
        _currentScreen = (persona.hasCapability(UserCapability.sendToRepair) || persona.isGroupOwner)
            ? AssetSubScreen.repairs
            : AssetSubScreen.masterList;
        break;
      case 5:
        _currentScreen = (persona.hasCapability(UserCapability.printLabels) || persona.isGroupOwner)
            ? AssetSubScreen.labels
            : AssetSubScreen.masterList;
        break;
      case 6:
        _currentScreen = (persona.hasCapability(UserCapability.viewAssetFinancials) || persona.isGroupOwner)
            ? AssetSubScreen.summary
            : AssetSubScreen.masterList;
        break;
      default:
        _currentScreen = AssetSubScreen.masterList;
    }
  }

  void _navigateTo(AssetSubScreen screen) {
    setState(() => _currentScreen = screen);
    switch (screen) {
      case AssetSubScreen.masterList:
        widget.state.setSubScreen(0);
        break;
      case AssetSubScreen.requisitions:
        widget.state.setSubScreen(1);
        break;
      case AssetSubScreen.dispatch:
        widget.state.setSubScreen(2);
        break;
      case AssetSubScreen.returns:
        widget.state.setSubScreen(3);
        break;
      case AssetSubScreen.repairs:
        widget.state.setSubScreen(4);
        break;
      case AssetSubScreen.labels:
        widget.state.setSubScreen(5);
        break;
      case AssetSubScreen.summary:
        widget.state.setSubScreen(6);
        break;
      case AssetSubScreen.myGear:
        widget.state.setSubScreen(0);
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.state.currentRole;
    final isSwahili = widget.state.isSwahili;
    final isEmployee = role == UserRole.employeeRequester;

    final isWorkflowActive = _currentScreen == AssetSubScreen.register ||
        _currentScreen == AssetSubScreen.dispatch ||
        _currentScreen == AssetSubScreen.returns ||
        _currentScreen == AssetSubScreen.labels;

    final actionButtons = <Widget>[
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
        )
      else if (widget.state.currentPersona.hasCapability(UserCapability.createAssets))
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

      // Secondary Quick-Actions Popover Menu
      if (!isEmployee &&
          (widget.state.currentPersona.hasCapability(UserCapability.dispatchAssets) ||
              widget.state.currentPersona.hasCapability(UserCapability.checkInAssets) ||
              widget.state.currentPersona.hasCapability(UserCapability.printLabels)))
        PopupMenuButton<AssetSubScreen>(
          tooltip: isSwahili ? 'Vitendo vya ziada' : 'Operational Workflows',
          onSelected: _navigateTo,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusMd,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          color: AppColors.cardSurface,
          elevation: 4,
          itemBuilder: (ctx) => [
            if (widget.state.currentPersona.hasCapability(UserCapability.dispatchAssets))
              PopupMenuItem(
                value: AssetSubScreen.dispatch,
                child: Row(
                  children: [
                    const Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.primaryBlue),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isSwahili ? 'Kutoa (Transfer)' : 'Transfer / Dispatch',
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            if (widget.state.currentPersona.hasCapability(UserCapability.checkInAssets))
              PopupMenuItem(
                value: AssetSubScreen.returns,
                child: Row(
                  children: [
                    const Icon(Icons.keyboard_return_rounded, size: 16, color: AppColors.tealAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isSwahili ? 'Kupokea' : 'Receive Return',
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            if (widget.state.currentPersona.hasCapability(UserCapability.printLabels))
              PopupMenuItem(
                value: AssetSubScreen.labels,
                child: Row(
                  children: [
                    const Icon(Icons.qr_code_2_rounded, size: 16, color: AppColors.purpleAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isSwahili ? 'Stika' : 'Sticker Studio',
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.bolt_rounded, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  isSwahili ? 'Vitendo' : 'Workflows',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: AppColors.textPrimary),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
    ];

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // If inside a direct workflow, show Back navigation affordance
          if (isWorkflowActive) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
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
                  Text(
                    _getWorkflowTitle(_currentScreen, isSwahili),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
          ] else ...[
            // LAYER 1: CLEAN WORKFLOW ACTIONS STRIP (Directly above active view for other tabs)
            if (actionButtons.isNotEmpty && _currentScreen != AssetSubScreen.masterList) ...[
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actionButtons,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ],

          // LAYER 2: ACTIVE WORKSPACE
          _buildActiveView(_currentScreen, actionButtons),
        ],
      ),
    );
  }

  Widget _buildActiveView(AssetSubScreen screen, List<Widget> actionButtons) {
    final isSwahili = widget.state.isSwahili;
    switch (screen) {
      case AssetSubScreen.requisitions:
        return IncomingRequisitionsTab(
          state: widget.state,
          onApprovedForDispatch: (assetId) {
            setState(() => _dispatchAssetId = assetId);
            _navigateTo(AssetSubScreen.dispatch);
          },
        );

      case AssetSubScreen.summary:
        return HoldingPortfolioTab(state: widget.state);

      case AssetSubScreen.masterList:
        return AssetMasterTab(
          state: widget.state,
          actionButtons: actionButtons,
          onPrintLabel: (asset) {
            setState(() => _inspectedAssetForLabel = asset);
            _navigateTo(AssetSubScreen.labels);
          },
          onQuickDispatch: (asset) {
            // Instant 1-click handover for available item right from catalog
            _showInstantCatalogHandover(context, asset, isSwahili);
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

  void _showInstantCatalogHandover(BuildContext context, AssetItem asset, bool isSwahili) {
    String selectedCustodian = 'Peter John';
    final projectCtrl = TextEditingController(text: isSwahili ? 'Kazi ya Nje' : 'Field Production');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
          contentPadding: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF071120),
                        Color(0xFF0E1F38),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue.withValues(alpha: 0.2),
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.5)),
                        ),
                        child: const Icon(Icons.handshake_rounded, color: AppColors.primaryBlue, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isSwahili ? 'KUKABIDHI KIFAA STOO' : 'DISPATCH HANDOVER',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isSwahili ? 'Makabidhiano & Pasi ya Getini' : 'Handover & Gate Pass',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),

                // Form & Equipment summary
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Equipment Chip
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.subtleSurface,
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlueTint,
                                borderRadius: AppRadius.radiusXs,
                              ),
                              child: Text(
                                asset.displayTag,
                                style: const TextStyle(
                                  color: AppColors.primaryBlue,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    asset.name,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (asset.isSerialized)
                                    Text('SN: ${asset.serialNumber}', style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                            const Text('1x', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Custodian Picker
                      Text(
                        isSwahili ? 'Mpokeaji (Custodian)' : 'Authorized Custodian',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<String>(
                        value: selectedCustodian,
                        isExpanded: true,
                        items: [
                          'Peter John',
                          'Asha Daniel',
                          'Joel Mrema',
                          'Baraka Peter',
                          'Juma Rashid',
                        ].map((name) => DropdownMenuItem(value: name, child: Text(name))).toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedCustodian = val);
                        },
                      ),
                      const SizedBox(height: 12),

                      // Purpose / Project
                      Text(
                        isSwahili ? 'Kazi / Tukio' : 'Project / Purpose',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      TextField(
                        controller: projectCtrl,
                        decoration: InputDecoration(
                          hintText: isSwahili ? 'Ingiza jina la kazi au tukio...' : 'Enter project or gig name...',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),

                // Actions
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(
                    color: AppColors.subtleSurface,
                    border: Border(top: BorderSide(color: AppColors.borderLight)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(isSwahili ? 'Ghairi' : 'Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();

                          final passNum = 'WB-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

                          widget.state.dispatchAsset(
                            assetId: asset.id,
                            custodianName: selectedCustodian,
                            purpose: 'GigOrProject',
                            projectName: projectCtrl.text.trim(),
                            quantity: 1,
                            waybillNumber: passNum,
                          );

                          setState(() {});

                          MinimalGatePassDialog.show(
                            context: context,
                            waybillNumber: passNum,
                            custodian: selectedCustodian,
                            gigName: projectCtrl.text.trim(),
                            issuedAt: DateTime.now(),
                            issuedBy: '${widget.state.currentPersona.name} (Store)',
                            items: [
                              GatePassItemPreview(
                                tag: asset.displayTag,
                                name: asset.name,
                                quantity: 1,
                                serialNumber: asset.isSerialized ? asset.serialNumber : null,
                              ),
                            ],
                            onPrint: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Gate Pass printed via ESC/POS receipt thermal printer!'),
                                  backgroundColor: AppColors.successGreen,
                                ),
                              );
                            },
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                        icon: const Icon(Icons.verified_user_rounded, size: 16),
                        label: Text(
                          isSwahili ? 'Thibitisha & Toa Pasi' : 'Confirm & Issue Gate Pass',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
