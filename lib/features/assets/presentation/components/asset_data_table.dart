import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/csv_export_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../shared/design_system/magique_ui_components.dart';
import '../../../../shared/widgets/common_widgets.dart';
import 'asset_card_item.dart';
import 'asset_detail_drawer.dart';

class AssetDataTable extends StatelessWidget {
  final List<AssetItem> assets;
  final Function(AssetItem asset) onPrintLabel;
  final Function(AssetItem asset) onViewAudit;
  final Function(AssetItem asset)? onQuickDispatch;
  final Function(List<AssetItem> selectedAssets)? onBatchPrint;
  final Function(List<AssetItem> selectedAssets)? onLanPrint;
  final VoidCallback? onClearFilters;
  final List<Widget>? extraToolbarActions;
  final AppLanguage language;

  const AssetDataTable({
    super.key,
    required this.assets,
    required this.onPrintLabel,
    required this.onViewAudit,
    this.onQuickDispatch,
    this.onBatchPrint,
    this.onLanPrint,
    this.onClearFilters,
    this.extraToolbarActions,
    this.language = AppLanguage.english,
  });

  void _exportCsv(BuildContext context, List<AssetItem> exportList, AppStrings s) {
    final timestamp = DateTime.now().toIso8601String().split('T').first;
    CsvExportService.downloadAssetsCsv(
      exportList,
      'Magique_Assets_Registry_$timestamp.csv',
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s.isSwahili
              ? 'Faili la CSV la vifaa ${exportList.length} limepakuliwa.'
              : 'Exported ${exportList.length} assets to CSV.',
        ),
        backgroundColor: AppColors.successGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(language);

    return MagiqueDataTable<AssetItem>(
      items: assets,
      itemId: (a) => a.id,
      title: s.isSwahili ? 'Orodha ya Vifaa' : 'Asset Registry',
      subtitle: s.isSwahili
          ? 'Bonyeza safu kuona maelezo kamili na historia ya kifaa'
          : 'Click any row to inspect full specifications, depreciation, and custody trail',
      selectable: true,
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: true,
      isSwahili: s.isSwahili,
      onClearExternalFilters: onClearFilters,
      emptyTitle: s.isSwahili ? 'Hakuna vifaa vilivyopatikana' : 'No assets found',
      emptySubtitle: s.isSwahili
          ? 'Sajili kifaa kipya au rekebisha vigezo vya utafutaji.'
          : 'Register new assets or adjust search filters.',
      onRowTap: (asset) => AssetDetailDrawer.show(
        context,
        asset: asset,
        language: language,
        onPrintLabel: () => onPrintLabel(asset),
        onQuickDispatch: onQuickDispatch != null ? () => onQuickDispatch!(asset) : null,
      ),
      toolbarActions: [
        if (onLanPrint != null)
          OutlinedButton.icon(
            onPressed: assets.isEmpty ? null : () => onLanPrint!(assets),
            icon: const Icon(Icons.lan_rounded, size: 15, color: AppColors.primaryBlue),
            label: const Text(
              'LAN Print',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              visualDensity: VisualDensity.compact,
            ),
          ),
        if (onBatchPrint != null)
          OutlinedButton.icon(
            onPressed: assets.isEmpty ? null : () => onBatchPrint!(assets),
            icon: const Icon(Icons.print_rounded, size: 15),
            label: Text(
              s.btnBatchPrint,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              visualDensity: VisualDensity.compact,
            ),
          ),
        OutlinedButton.icon(
          onPressed: assets.isEmpty ? null : () => _exportCsv(context, assets, s),
          icon: const Icon(Icons.download_rounded, size: 15),
          label: Text(
            s.isSwahili ? 'CSV' : 'Export CSV',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            visualDensity: VisualDensity.compact,
          ),
        ),
        OutlinedButton.icon(
          onPressed: assets.isEmpty
              ? null
              : () {
                  final timestamp = DateTime.now().toIso8601String().split('T').first;
                  CsvExportService.downloadFixedAssetRegisterCsv(
                    assets,
                    'Magique_Asset_Inventory_Register_$timestamp.csv',
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Exported Company Asset Inventory List!'),
                      backgroundColor: AppColors.successGreen,
                    ),
                  );
                },
          icon: const Icon(Icons.table_chart_rounded, size: 15, color: AppColors.tealAccent),
          label: const Text(
            'Export List (Excel)',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            visualDensity: VisualDensity.compact,
          ),
        ),
        if (extraToolbarActions != null) ...extraToolbarActions!,
      ],
      bulkActionsBuilder: (context, selected, clearSelection) => [
        if (onBatchPrint != null)
          ElevatedButton.icon(
            onPressed: () {
              onBatchPrint!(selected);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.print_rounded, size: 15),
            label: Text(
              s.isSwahili ? 'Chapa Stika (${selected.length})' : 'Print Stickers (${selected.length})',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        if (onLanPrint != null)
          OutlinedButton.icon(
            onPressed: () {
              onLanPrint!(selected);
            },
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.cardSurface,
            ),
            icon: const Icon(Icons.lan_rounded, size: 15, color: AppColors.primaryBlue),
            label: Text(
              'LAN Print (${selected.length})',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () {
            _exportCsv(context, selected, s);
            clearSelection();
          },
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            visualDensity: VisualDensity.compact,
            backgroundColor: AppColors.cardSurface,
          ),
          icon: const Icon(Icons.download_rounded, size: 15),
          label: Text(
            'CSV (${selected.length})',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
      mobileCardBuilder: (context, asset) => AssetCardItem(
        asset: asset,
        language: language,
        onPrintLabel: () => onPrintLabel(asset),
        onQuickDispatch: onQuickDispatch != null ? () => onQuickDispatch!(asset) : null,
        onViewAudit: () => AssetDetailDrawer.show(
          context,
          asset: asset,
          language: language,
          onPrintLabel: () => onPrintLabel(asset),
          onQuickDispatch: onQuickDispatch != null ? () => onQuickDispatch!(asset) : null,
        ),
      ),
      columns: [
        MagiqueTableColumn<AssetItem>(
          id: 'tag',
          label: s.colTag,
          sortable: true,
          comparator: (a, b) => a.displayTag.compareTo(b.displayTag),
          cellBuilder: (context, asset) => Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs + 1),
            decoration: BoxDecoration(
              color: AppColors.primaryBlueTint,
              borderRadius: AppRadius.radiusXs,
            ),
            child: Text(
              asset.displayTag,
              style: AppTypography.tabularStyle(
                color: AppColors.primaryBlue,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
          ),
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'name',
          label: s.colName,
          sortable: true,
          comparator: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          cellBuilder: (context, asset) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      asset.name,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.textPrimary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (asset.isServiceDue) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: AppRadius.radiusXs),
                      child: const Text('SERVICE DUE', style: TextStyle(color: AppColors.dangerRed, fontSize: 9, fontWeight: FontWeight.w800)),
                    ),
                  ] else if (asset.isLoaned) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: AppRadius.radiusXs),
                      child: Text(
                        'LOAN: ${asset.loanedToBusinessUnitName?.split(" ").first ?? "Sub"}',
                        style: const TextStyle(color: AppColors.warningAmber, fontSize: 9, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                asset.isBulk ? s.bulkItemBadge : 'SN: ${asset.serialNumber}',
                style: AppTypography.tabularStyle(
                  color: AppColors.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'category',
          label: s.colCategory,
          sortable: true,
          comparator: (a, b) => a.category.toLowerCase().compareTo(b.category.toLowerCase()),
          cellBuilder: (context, asset) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(asset.category, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary)),
              Text(
                s.assetClassLabel(asset.assetClass),
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
              ),
            ],
          ),
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'value',
          label: s.colValue,
          numeric: true,
          sortable: true,
          comparator: (a, b) => a.valueTzs.compareTo(b.valueTzs),
          cellBuilder: (context, asset) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatTzs(asset.valueTzs),
                style: AppTypography.tabularStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
              if (asset.currentBookValueTzs < asset.valueTzs)
                Text(
                  'Book: ${formatTzs(asset.currentBookValueTzs)}',
                  style: AppTypography.tabularStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
            ],
          ),
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'status',
          label: s.colStatus,
          sortable: true,
          comparator: (a, b) => a.status.compareTo(b.status),
          cellBuilder: (context, asset) => StatusBadge(status: asset.status),
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'available',
          label: s.colAvailable,
          numeric: true,
          sortable: true,
          comparator: (a, b) => a.availableQuantity.compareTo(b.availableQuantity),
          cellBuilder: (context, asset) => Text(
            '${asset.availableQuantity} / ${asset.totalQuantity}',
            style: AppTypography.tabularStyle(
              fontWeight: FontWeight.w700,
              color: asset.availableQuantity > 0 ? AppColors.successGreen : AppColors.dangerRed,
              fontSize: 12,
            ),
          ),
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'custodian',
          label: s.colCustodian,
          sortable: true,
          comparator: (a, b) => (a.assignedTo ?? '').compareTo(b.assignedTo ?? ''),
          cellBuilder: (context, asset) => asset.assignedTo != null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person_pin, size: 14, color: AppColors.primaryBlue),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      '${asset.assignedTo}${asset.currentProjectName != null ? " (${asset.currentProjectName})" : ""}',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                )
              : Text(s.inStoreStatus, style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'actions',
          label: s.colActions,
          isActionColumn: true,
          cellBuilder: (context, asset) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.open_in_new_rounded, size: 16, color: AppColors.primaryBlue),
                tooltip: s.isSwahili ? 'Angalia Maelezo' : 'Inspect Details',
                visualDensity: VisualDensity.compact,
                onPressed: () => AssetDetailDrawer.show(
                  context,
                  asset: asset,
                  language: language,
                  onPrintLabel: () => onPrintLabel(asset),
                  onQuickDispatch: onQuickDispatch != null ? () => onQuickDispatch!(asset) : null,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.history_rounded, size: 16, color: AppColors.textSecondary),
                tooltip: s.tooltipAudit,
                visualDensity: VisualDensity.compact,
                onPressed: () => onViewAudit(asset),
              ),
              IconButton(
                icon: const Icon(Icons.print_outlined, size: 16, color: AppColors.textSecondary),
                tooltip: s.tooltipPrint,
                visualDensity: VisualDensity.compact,
                onPressed: () => onPrintLabel(asset),
              ),
              if (onQuickDispatch != null && asset.availableQuantity > 0 && !asset.damagePendingAssessment)
                IconButton(
                  icon: const Icon(Icons.send_rounded, size: 15, color: AppColors.primaryBlue),
                  tooltip: s.tooltipQuickDispatch,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onQuickDispatch!(asset),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
