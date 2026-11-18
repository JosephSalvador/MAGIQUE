import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/industrial_label_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';
import '../components/asset_card_item.dart';
import '../components/asset_data_table.dart';
import '../components/audit_timeline_dialog.dart';
import '../components/batch_print_dialog.dart';
import '../components/optical_scanner_modal.dart';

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
  bool _isTableView = false;
  int _sortColumnIndex = 0;
  bool _sortAscending = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    var assets = widget.state.visibleAssets;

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
                      AuditTimelineDialog.show(context, matched);
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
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
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.base),

        // Company Scope Chips & View Controls
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (widget.state.currentPersona.isGroupOwner)
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    ChoiceChip(
                      label: Text(s.allCompaniesChip),
                      selected: widget.state.selectedBusinessUnitId == null,
                      onSelected: (_) => widget.state.selectBusinessUnit(null),
                    ),
                    for (final bu in widget.state.businessUnits)
                      ChoiceChip(
                        label: Text(bu.code),
                        selected: widget.state.selectedBusinessUnitId == bu.id,
                        onSelected: (_) => widget.state.selectBusinessUnit(bu.id),
                      ),
                  ],
                ),
              )
            else
              Text(
                s.itemsActiveInStore(assets.length),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textSecondary),
              ),

            // Batch Print & View Mode Switcher
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => BatchPrintDialog.show(
                    context,
                    assets,
                    IndustrialLabelFormat.standardEquipment,
                    language: widget.state.currentLanguage,
                  ),
                  icon: const Icon(Icons.print_rounded, size: 16),
                  label: Text(s.btnBatchPrint, style: const TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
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
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.grid_view_rounded,
                          size: 18,
                          color: !_isTableView ? AppColors.primaryBlue : AppColors.textMuted,
                        ),
                        tooltip: s.tooltipCardView,
                        onPressed: () => setState(() => _isTableView = false),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.table_chart_rounded,
                          size: 18,
                          color: _isTableView ? AppColors.primaryBlue : AppColors.textMuted,
                        ),
                        tooltip: s.tooltipTableView,
                        onPressed: () => setState(() => _isTableView = true),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.base),

        // Data Table or Responsive Card Grid
        if (_isTableView)
          AssetDataTable(
            assets: assets,
            language: widget.state.currentLanguage,
            sortColumnIndex: _sortColumnIndex,
            sortAscending: _sortAscending,
            onSort: (idx, asc) => setState(() {
              _sortColumnIndex = idx;
              _sortAscending = asc;
            }),
            onPrintLabel: widget.onPrintLabel,
            onViewAudit: (a) => AuditTimelineDialog.show(context, a, language: widget.state.currentLanguage),
          )
        else
          ResponsiveGrid(
            desktopColumns: 3,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: AppSpacing.base,
            runSpacing: AppSpacing.base,
            children: assets.map((a) {
              return AssetCardItem(
                asset: a,
                language: widget.state.currentLanguage,
                onPrintLabel: () => widget.onPrintLabel(a),
                onQuickDispatch: widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(a) : null,
                onViewAudit: () => AuditTimelineDialog.show(context, a, language: widget.state.currentLanguage),
              );
            }).toList(),
          ),
      ],
    );
  }
}
