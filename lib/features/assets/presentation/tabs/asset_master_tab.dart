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

class AssetMasterTab extends StatefulWidget {
  final AppState state;
  final Function(AssetItem asset) onPrintLabel;
  final Function(AssetItem asset)? onQuickDispatch;

  const AssetMasterTab({
    super.key,
    required this.state,
    required this.onPrintLabel,
    this.onQuickDispatch,
  });

  @override
  State<AssetMasterTab> createState() => _AssetMasterTabState();
}

class _AssetMasterTabState extends State<AssetMasterTab> {
  final TextEditingController _searchController = TextEditingController();
  String _activeSearchQuery = '';
  AssetClass _selectedClass = AssetClass.all;
  // Null means adaptive default: Table View on Desktop/Tablet, Card View on Mobile
  bool? _userSelectedTableView;

  @override
  void initState() {
    super.initState();
    // Zero-Click Hardware Barcode Gun Listener
    HardwareScannerService.instance.registerListener('asset_master_tab', (scannedBarcode) {
      if (!mounted) return;
      setState(() {
        _searchController.text = scannedBarcode;
        _activeSearchQuery = scannedBarcode;
      });
      final matched = widget.state.lookupAssetByScan(scannedBarcode);
      if (matched != null) {
        AssetDetailDrawer.show(
          context,
          asset: matched,
          language: widget.state.currentLanguage,
          onPrintLabel: () => widget.onPrintLabel(matched),
          onQuickDispatch: widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(matched) : null,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.state.currentLanguage == AppLanguage.swahili
                  ? 'Kifaa chenye tag "$scannedBarcode" hakijapatikana.'
                  : 'Asset with tag "$scannedBarcode" not found.',
            ),
            backgroundColor: AppColors.primaryBlue,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('asset_master_tab');
    _searchController.dispose();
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
    var assets = widget.state.visibleAssetsByClass(_selectedClass);

    if (_activeSearchQuery.trim().isNotEmpty) {
      final q = _activeSearchQuery.trim().toLowerCase();
      assets = assets.where((a) {
        return a.displayTag.toLowerCase().contains(q) ||
            a.code.toLowerCase().contains(q) ||
            a.name.toLowerCase().contains(q) ||
            a.serialNumber.toLowerCase().contains(q) ||
            a.category.toLowerCase().contains(q) ||
            (a.assignedTo != null && a.assignedTo!.toLowerCase().contains(q)) ||
            (a.currentProjectName != null && a.currentProjectName!.toLowerCase().contains(q));
      }).toList();
    }

    final isTableView = _userSelectedTableView ?? !Responsive.isMobile(context);
    final hasActiveFilters = _activeSearchQuery.trim().isNotEmpty || _selectedClass != AssetClass.all;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Universal Barcode Gun / QR Scanner Input Box
        Container(
          padding: AppSpacing.paddingBase,
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.3), width: 1.5),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              const Icon(Icons.qr_code_scanner_rounded, color: AppColors.primaryBlue, size: 28),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: s.searchGunHint,
                    hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    suffixIcon: _activeSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _activeSearchQuery = '');
                            },
                          )
                        : null,
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  onChanged: (val) => setState(() => _activeSearchQuery = val),
                  onSubmitted: (val) {
                    final matched = widget.state.lookupAssetByScan(val);
                    if (matched != null) {
                      AssetDetailDrawer.show(
                        context,
                        asset: matched,
                        language: widget.state.currentLanguage,
                        onPrintLabel: () => widget.onPrintLabel(matched),
                        onQuickDispatch:
                            widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(matched) : null,
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // Gun Listener Status Indicator
              if (!Responsive.isMobile(context)) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.successGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.4)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.barcode_reader, size: 14, color: AppColors.successGreen),
                      SizedBox(width: 4),
                      Text(
                        'Laser Gun Live',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.successGreen),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              ElevatedButton.icon(
                onPressed: () => OpticalScannerModal.show(context, widget.state, (asset) {
                  setState(() {
                    _searchController.text = asset.displayTag;
                    _activeSearchQuery = asset.displayTag;
                  });
                }),
                icon: const Icon(Icons.videocam_rounded, size: 16),
                label: Text(s.btnScanCamera, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              ),
              const SizedBox(width: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => AssetCycleCountDialog.show(context, widget.state),
                icon: const Icon(Icons.fact_check_rounded, size: 16, color: AppColors.tealAccent),
                label: const Text('Stocktake Audit', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Asset Class Filter Chips + View Mode Switcher (Consolidated single row, no duplicate company scope)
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
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.xs),
                        child: FilterChip(
                          avatar: Icon(
                            _iconForClass(ac),
                            size: 14,
                            color: _selectedClass == ac ? Colors.white : AppColors.primaryBlue,
                          ),
                          label: Text(s.assetClassLabel(ac), style: const TextStyle(fontSize: 12)),
                          selected: _selectedClass == ac,
                          selectedColor: AppColors.primaryBlue,
                          labelStyle: TextStyle(
                            color: _selectedClass == ac ? Colors.white : AppColors.textPrimary,
                            fontWeight: _selectedClass == ac ? FontWeight.w700 : FontWeight.w500,
                          ),
                          onSelected: (val) {
                            if (val) setState(() => _selectedClass = ac);
                          },
                        ),
                      ),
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
            onPrintLabel: widget.onPrintLabel,
            onQuickDispatch: widget.onQuickDispatch,
            onViewAudit: (a) => AuditTimelineDialog.show(context, a, language: widget.state.currentLanguage),
            onBatchPrint: (selected) => BatchPrintDialog.show(
              context,
              selected,
              IndustrialLabelFormat.standardEquipment,
              language: widget.state.currentLanguage,
            ),
            onLanPrint: (selected) => DirectNetworkPrintDialog.show(
              context,
              assets: selected,
              language: widget.state.currentLanguage,
            ),
            onClearFilters: hasActiveFilters
                ? () {
                    _searchController.clear();
                    setState(() {
                      _activeSearchQuery = '';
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
                onViewAudit: () => AssetDetailDrawer.show(
                  context,
                  asset: a,
                  language: widget.state.currentLanguage,
                  onPrintLabel: () => widget.onPrintLabel(a),
                  onQuickDispatch: widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(a) : null,
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}
