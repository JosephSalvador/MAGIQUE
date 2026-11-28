import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/hardware_scanner_service.dart';
import '../../../../core/services/industrial_label_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';
import '../components/asset_card_item.dart';
import '../components/asset_data_table.dart';
import '../components/asset_detail_drawer.dart';
import '../components/audit_timeline_dialog.dart';
import '../components/batch_print_dialog.dart';
import '../components/direct_network_print_dialog.dart';
import '../components/optical_scanner_modal.dart';
import '../components/asset_cycle_count_dialog.dart';
import '../components/mobile_request_bottom_sheet.dart';

class AssetMasterTab extends StatefulWidget {
  final AppState state;
  final Function(AssetItem asset) onPrintLabel;
  final Function(AssetItem asset)? onQuickDispatch;
  final Function(AssetItem asset)? onRequest;

  const AssetMasterTab({
    super.key,
    required this.state,
    required this.onPrintLabel,
    this.onQuickDispatch,
    this.onRequest,
  });

  @override
  State<AssetMasterTab> createState() => _AssetMasterTabState();
}

class _AssetMasterTabState extends State<AssetMasterTab> {
  AssetClass _selectedClass = AssetClass.all;
  // Null means adaptive default: Table View on Desktop/Tablet, Card View on Mobile
  bool? _userSelectedTableView;

  @override
  void initState() {
    super.initState();
    // Zero-Click Hardware Barcode Gun Listener
    HardwareScannerService.instance.registerListener('asset_master_tab', (scannedBarcode) {
      if (!mounted) return;
      _handleSearchOrScanSubmission(scannedBarcode);
    });
  }

  void _handleSearchOrScanSubmission(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    final matched = widget.state.lookupAssetByScan(trimmed);
    if (matched != null) {
      // Check if it belongs to current business unit or foreign subsidiary
      final isForeign = matched.businessUnitId != widget.state.currentPersona.businessUnitId &&
          !widget.state.currentPersona.isGroupOwner;

      final isRequester = !widget.state.currentPersona.hasCapability(UserCapability.dispatchAssets) ||
          widget.state.currentRole == UserRole.employeeRequester;

      AssetDetailDrawer.show(
        context,
        asset: matched,
        language: widget.state.currentLanguage,
        onPrintLabel: () => widget.onPrintLabel(matched),
        onQuickDispatch: widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(matched) : null,
        onRequest: (widget.onRequest != null || isRequester)
            ? () => (widget.onRequest != null ? widget.onRequest!(matched) : MobileRequestBottomSheet.show(context, widget.state, preselectedAsset: matched))
            : null,
      );

      if (isForeign) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.info_outline, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.state.isSwahili
                        ? 'Kifaa hiki kinamilikiwa na tawi la ${matched.businessUnitName} (${matched.officeLocation}).'
                        : 'This equipment is registered under ${matched.businessUnitName} (${matched.officeLocation}).',
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.primaryBlue,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } else {
      // Check if user is looking for an unregistered item or searching by name
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.state.isSwahili
                      ? 'Tag au barcode "$trimmed" haijasajiliwa kwenye mfumo.'
                      : 'Asset tag or barcode "$trimmed" is not registered in the system.',
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.dangerRed,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('asset_master_tab');
    super.dispose();
  }

  IconData _iconForClass(AssetClass ac) {
    switch (ac) {
      case AssetClass.all:
        return Icons.all_inclusive_rounded;
      case AssetClass.mediaAndProduction:
        return Icons.videocam_rounded;
      case AssetClass.itAndOffice:
        return Icons.laptop_mac_rounded;
      case AssetClass.hospitalityAndMachinery:
        return Icons.precision_manufacturing_rounded;
      case AssetClass.vehiclesAndFleet:
        return Icons.directions_car_rounded;
      case AssetClass.bulkAndConsumables:
        return Icons.inventory_2_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final isRequester = !widget.state.currentPersona.hasCapability(UserCapability.dispatchAssets) ||
        widget.state.currentRole == UserRole.employeeRequester;
    final effectiveOnRequest = widget.onRequest ??
        (isRequester
            ? (AssetItem a) => MobileRequestBottomSheet.show(context, widget.state, preselectedAsset: a)
            : null);

    final assets = widget.state.visibleAssetsByClass(_selectedClass);
    final isTableView = _userSelectedTableView ?? !Responsive.isMobile(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Smart Asset Class Filter Chips & View Mode Switcher
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final ac in [
                      AssetClass.all,
                      AssetClass.mediaAndProduction,
                      AssetClass.itAndOffice,
                      AssetClass.hospitalityAndMachinery,
                      AssetClass.vehiclesAndFleet,
                      AssetClass.bulkAndConsumables,
                    ]) ...[
                      // Only show chip if it's 'All' or has at least 1 asset in this category
                      if (ac == AssetClass.all ||
                          widget.state.visibleAssets.any((a) => a.assetClass == ac)) ...[
                        Builder(builder: (context) {
                          final count = ac == AssetClass.all
                              ? widget.state.visibleAssets.length
                              : widget.state.visibleAssets.where((a) => a.assetClass == ac).length;
                          final isSelected = _selectedClass == ac;

                          return Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.xs),
                            child: FilterChip(
                              avatar: Icon(
                                _iconForClass(ac),
                                size: 14,
                                color: isSelected ? Colors.white : AppColors.primaryBlue,
                              ),
                              label: Text(
                                '${s.assetClassLabel(ac)} ($count)',
                                style: const TextStyle(fontSize: 12),
                              ),
                              selected: isSelected,
                              selectedColor: AppColors.primaryBlue,
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.white : AppColors.textPrimary,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              ),
                              onSelected: (val) {
                                if (val) setState(() => _selectedClass = ac);
                              },
                            ),
                          );
                        }),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.table_chart_rounded,
                      size: 18,
                      color: isTableView ? AppColors.primaryBlue : AppColors.textMuted,
                    ),
                    tooltip: s.tooltipTableView,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _userSelectedTableView = true),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.grid_view_rounded,
                      size: 18,
                      color: !isTableView ? AppColors.primaryBlue : AppColors.textMuted,
                    ),
                    tooltip: s.tooltipCardView,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _userSelectedTableView = false),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.base),

        // Asset Catalog: Enterprise Table (Desktop Default) or Card Grid
        if (isTableView)
          AssetDataTable(
            assets: assets,
            language: widget.state.currentLanguage,
            trailingToolbarWidget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => OpticalScannerModal.show(context, widget.state, (asset) {
                    AssetDetailDrawer.show(
                      context,
                      asset: asset,
                      language: widget.state.currentLanguage,
                      onPrintLabel: () => widget.onPrintLabel(asset),
                      onQuickDispatch:
                          widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(asset) : null,
                      onRequest: effectiveOnRequest != null ? () => effectiveOnRequest(asset) : null,
                    );
                  }),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18, color: AppColors.primaryBlue),
                  tooltip: s.btnScanCamera,
                  visualDensity: VisualDensity.compact,
                ),
                if (widget.state.currentPersona.hasCapability(UserCapability.viewSecurityAuditLogs) ||
                    widget.state.currentPersona.hasCapability(UserCapability.createAssets) ||
                    widget.state.currentRole == UserRole.inventoryAuditor)
                  TextButton.icon(
                    onPressed: () => AssetCycleCountDialog.show(context, widget.state),
                    icon: const Icon(Icons.fact_check_rounded, size: 15, color: AppColors.tealAccent),
                    label: Text(
                      widget.state.isSwahili ? 'Audit' : 'Audit Stock',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.textPrimary),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
            onPrintLabel: widget.state.currentPersona.hasCapability(UserCapability.printLabels)
                ? widget.onPrintLabel
                : (_) {},
            onQuickDispatch: widget.state.currentPersona.hasCapability(UserCapability.dispatchAssets)
                ? widget.onQuickDispatch
                : null,
            onRequest: effectiveOnRequest,
            onViewAudit: (a) => AuditTimelineDialog.show(context, a, language: widget.state.currentLanguage),
            onBatchPrint: widget.state.currentPersona.hasCapability(UserCapability.printLabels)
                ? (selected) => BatchPrintDialog.show(
                      context,
                      selected,
                      IndustrialLabelFormat.square50,
                      language: widget.state.currentLanguage,
                    )
                : null,
            onLanPrint: widget.state.currentPersona.hasCapability(UserCapability.printLabels)
                ? (selected) => DirectNetworkPrintDialog.show(
                      context,
                      assets: selected,
                      language: widget.state.currentLanguage,
                    )
                : null,
            onClearFilters: _selectedClass != AssetClass.all
                ? () {
                    setState(() {
                      _selectedClass = AssetClass.all;
                    });
                  }
                : null,
          )
        else if (assets.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            alignment: Alignment.center,
            child: Column(
              children: [
                const Icon(Icons.inventory_2_outlined, size: 48, color: AppColors.textMuted),
                const SizedBox(height: AppSpacing.base),
                Text(
                  s.isSwahili ? 'Hakuna vifaa vilivyopatikana' : 'No assets found',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  s.isSwahili ? 'Sajili kifaa kipya au rekebisha vigezo vya utafutaji.' : 'Register new assets or adjust search filters.',
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
              ],
            ),
          )
        else
          ResponsiveGrid(
            desktopColumns: 3,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: AppSpacing.base,
            runSpacing: AppSpacing.base,
            children: assets.map<Widget>((a) {
              return AssetCardItem(
                asset: a,
                language: widget.state.currentLanguage,
                onPrintLabel: () => widget.onPrintLabel(a),
                onQuickDispatch: widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(a) : null,
                onRequest: effectiveOnRequest != null ? () => effectiveOnRequest(a) : null,
                onViewAudit: () => AssetDetailDrawer.show(
                  context,
                  asset: a,
                  language: widget.state.currentLanguage,
                  onPrintLabel: () => widget.onPrintLabel(a),
                  onQuickDispatch: widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(a) : null,
                  onRequest: effectiveOnRequest != null ? () => effectiveOnRequest(a) : null,
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}
