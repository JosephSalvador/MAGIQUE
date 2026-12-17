import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/csv_export_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';
import '../tabs/quick_register_tab.dart';

class AssetDataTable extends StatelessWidget {
  final List<AssetItem> assets;
  final Function(AssetItem asset) onPrintLabel;
  final Function(AssetItem asset) onViewAudit;
  final Function(AssetItem asset)? onQuickDispatch;
  final Function(AssetItem asset)? onRequest;
  final Function(List<AssetItem> selectedAssets)? onBatchPrint;
  final Function(List<AssetItem> selectedAssets)? onLanPrint;
  final VoidCallback? onClearFilters;
  final List<Widget>? extraToolbarActions;
  final Widget? trailingToolbarWidget;
  final AppState? state;
  final AppLanguage language;
  final bool showHeader;
  final bool showSearch;
  final bool isLoading;
  final MagiqueServerPaginationConfig? serverPagination;

  const AssetDataTable({
    super.key,
    required this.assets,
    required this.onPrintLabel,
    required this.onViewAudit,
    this.onQuickDispatch,
    this.onRequest,
    this.onBatchPrint,
    this.onLanPrint,
    this.onClearFilters,
    this.extraToolbarActions,
    this.trailingToolbarWidget,
    this.state,
    this.language = AppLanguage.english,
    this.showHeader = true,
    this.showSearch = true,
    this.isLoading = false,
    this.serverPagination,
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

  String _localizedStatusLabel(AssetItem asset, AppStrings s) {
    final normalized = asset.normalizedStatus;
    if (!s.isSwahili) {
      return StatusBadge.formatStatusText(normalized);
    }
    final formatted = StatusBadge.formatStatusText(normalized).toLowerCase();
    if (formatted == 'in store') return s.statusInStore;
    if (formatted == 'at event' || formatted == 'in use') return s.statusAtEvent;
    if (formatted == 'with staff') return s.statusWithStaff;
    if (formatted == 'in repair') return s.statusInRepair;
    if (formatted == 'damaged') return 'Kimeharibika';
    if (formatted == 'reserved') return 'Kimewekwa';
    if (formatted == 'retired') return 'Kimestaafishwa';
    return normalized;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(language);

    return MagiqueDataTable<AssetItem>(
      items: assets,
      itemId: (a) => a.id,
      title: showHeader ? s.assetMasterTitle : null,
      subtitle: null,
      selectable: true,
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: true,
      isSwahili: s.isSwahili,
      isLoading: isLoading,
      serverPagination: serverPagination,
      searchHint: showSearch ? s.searchGunHint : null,
      searchMatcher: showSearch
          ? (a, q) =>
              a.displayTag.toLowerCase().contains(q) ||
              a.code.toLowerCase().contains(q) ||
              a.name.toLowerCase().contains(q) ||
              a.serialNumber.toLowerCase().contains(q) ||
              a.category.toLowerCase().contains(q) ||
              (a.assignedTo != null && a.assignedTo!.toLowerCase().contains(q)) ||
              (a.currentProjectName != null && a.currentProjectName!.toLowerCase().contains(q))
          : null,
      showDensityToggle: showHeader,
      onClearExternalFilters: onClearFilters,
      emptyTitle: s.isSwahili ? 'Hakuna vifaa' : 'No assets',
      emptySubtitle: null,
      onRowTap: (asset) => AssetDetailDrawer.show(
        context,
        asset: asset,
        state: state,
        language: language,
        onPrintLabel: () => onPrintLabel(asset),
        onQuickDispatch: onQuickDispatch != null ? () => onQuickDispatch!(asset) : null,
        onRequest: onRequest != null ? () => onRequest!(asset) : null,
        onEdit: state != null ? () => QuickRegisterTab.showAdaptive(context, state!, assetToEdit: asset) : null,
      ),
      toolbarActions: showHeader
          ? [
              // Consolidated Export & Print Options (Single clean dropdown instead of 4 cluttered buttons)
        PopupMenuButton<String>(
          tooltip: s.isSwahili ? 'Chaguzi za Hamisha / Chapa' : 'Export & Print Registry',
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusMd,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          color: AppColors.cardSurface,
          elevation: 4,
          onSelected: (val) {
            if (val == 'csv') {
              _exportCsv(context, assets, s);
            } else if (val == 'excel') {
              final timestamp = DateTime.now().toIso8601String().split('T').first;
              CsvExportService.downloadFixedAssetRegisterCsv(
                assets,
                'Magique_Asset_Inventory_Register_$timestamp.csv',
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(s.isSwahili ? 'Orodha imepakuliwa' : 'List exported'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            } else if (val == 'batch_print' && onBatchPrint != null) {
              onBatchPrint!(assets);
            } else if (val == 'lan_print' && onLanPrint != null) {
              onLanPrint!(assets);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'excel',
              child: Row(
                children: [
                  const Icon(Icons.table_chart_rounded, size: 16, color: AppColors.tealAccent),
                  const SizedBox(width: 8),
                  Text(s.isSwahili ? 'Pakua Excel' : 'Export Excel'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'csv',
              child: Row(
                children: [
                  const Icon(Icons.download_rounded, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 8),
                  Text(s.isSwahili ? 'Pakua CSV' : 'Download CSV'),
                ],
              ),
            ),
            if (onBatchPrint != null)
              PopupMenuItem(
                value: 'batch_print',
                child: Row(
                  children: [
                    const Icon(Icons.print_rounded, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 8),
                    Text(s.btnBatchPrint),
                  ],
                ),
              ),
            if (onLanPrint != null)
              PopupMenuItem(
                value: 'lan_print',
                child: Row(
                  children: [
                    const Icon(Icons.lan_rounded, size: 16, color: AppColors.primaryBlue),
                    const SizedBox(width: 8),
                    Text(s.isSwahili ? 'Chapa Mtandao' : 'LAN Print'),
                  ],
                ),
              ),
          ],
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.ios_share_rounded, size: 15, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  s.isSwahili ? 'Hamisha' : 'Export',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
        if (extraToolbarActions != null) ...extraToolbarActions!,
        if (trailingToolbarWidget != null) trailingToolbarWidget!,
      ]
    : extraToolbarActions,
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
              s.isSwahili ? 'Chapa Mtandao (${selected.length})' : 'LAN Print (${selected.length})',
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
        onRequest: onRequest != null ? () => onRequest!(asset) : null,
        onViewAudit: () => AssetDetailDrawer.show(
          context,
          asset: asset,
          state: state,
          language: language,
          onPrintLabel: () => onPrintLabel(asset),
          onQuickDispatch: onQuickDispatch != null ? () => onQuickDispatch!(asset) : null,
          onRequest: onRequest != null ? () => onRequest!(asset) : null,
          onEdit: state != null ? () => QuickRegisterTab.showAdaptive(context, state!, assetToEdit: asset) : null,
        ),
      ),
      columns: [
        MagiqueTableColumn<AssetItem>(
          id: 'tag',
          label: s.colTag,
          sortable: true,
          comparator: (a, b) => a.displayTag.compareTo(b.displayTag),
          cellBuilder: (context, asset) => AssetTagBadge(tag: asset.displayTag),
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
                      decoration: BoxDecoration(color: AppColors.dangerRedBg, borderRadius: AppRadius.radiusXs),
                      child: Text(
                        s.isSwahili ? 'MATUNZO' : 'DUE',
                        style: const TextStyle(color: AppColors.dangerRed, fontSize: 9, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ] else if (asset.isLoaned) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(color: AppColors.warningAmberBg, borderRadius: AppRadius.radiusXs),
                      child: Text(
                        '${s.isSwahili ? 'MKOPO' : 'LOAN'}: ${asset.loanedToBusinessUnitName?.split(" ").first ?? "Sub"}',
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
                  s.isSwahili
                      ? '${s.bookValueLabel}: ${formatTzs(asset.currentBookValueTzs)}'
                      : 'Book: ${formatTzs(asset.currentBookValueTzs)}',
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
          comparator: (a, b) => a.normalizedStatus.compareTo(b.normalizedStatus),
          cellBuilder: (context, asset) => MagiqueStatusBadge.trafficLight(
            status: _localizedStatusLabel(asset, s),
            tone: asset.isUnderRepair
                ? TrafficLightTone.red
                : MagiqueStatusBadge.toneForStatus(asset.normalizedStatus),
          ),
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'available',
          label: s.colAvailable,
          numeric: true,
          sortable: true,
          comparator: (a, b) => a.computedAvailableQuantity.compareTo(b.computedAvailableQuantity),
          cellBuilder: (context, asset) => Text(
            '${asset.computedAvailableQuantity} / ${asset.totalQuantity}',
            style: AppTypography.tabularStyle(
              fontWeight: FontWeight.w700,
              color: asset.computedAvailableQuantity > 0 ? AppColors.successGreen : AppColors.dangerRed,
              fontSize: 12,
            ),
          ),
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'custodian',
          label: s.colCustodian,
          sortable: true,
          comparator: (a, b) => a.whoHasItDisplay.compareTo(b.whoHasItDisplay),
          cellBuilder: (context, asset) {
            if (asset.isAssigned) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.person_pin, size: 14, color: AppColors.primaryBlue),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    asset.whoHasItDisplay,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                ],
              );
            }
            if (asset.isUnderRepair) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.build_circle_outlined, size: 14, color: AppColors.dangerRed),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    asset.whoHasItDisplay,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.dangerRed),
                  ),
                ],
              );
            }
            return Text(s.inStoreStatus, style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5));
          },
        ),
        MagiqueTableColumn<AssetItem>(
          id: 'actions',
          label: s.colActions,
          isActionColumn: true,
          cellBuilder: (context, asset) {
            Widget? primary;
            if (onQuickDispatch != null && asset.isAvailableInStore) {
              primary = ElevatedButton.icon(
                onPressed: () => onQuickDispatch!(asset),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.send_rounded, size: 13),
                label: Text(s.tooltipQuickDispatch, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              );
            } else if (onRequest != null && asset.isAvailableInStore) {
              primary = ElevatedButton.icon(
                onPressed: () => onRequest!(asset),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.touch_app_rounded, size: 13),
                label: Text(
                  s.isSwahili ? 'Omba' : 'Request',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              );
            }

            return MagiqueRowActionMenu<AssetItem>(
              item: asset,
              primaryAction: primary,
              actions: [
                if (onRequest != null && asset.availableQuantity > 0 && !asset.damagePendingAssessment)
                  MagiqueRowAction<AssetItem>(
                    label: s.isSwahili ? 'Omba' : 'Request',
                    icon: Icons.touch_app_rounded,
                    color: AppColors.primaryBlue,
                    onTap: (item) => onRequest!(item),
                  ),
                MagiqueRowAction<AssetItem>(
                  label: s.isSwahili ? 'Angalia' : 'View',
                  icon: Icons.open_in_new_rounded,
                  color: AppColors.primaryBlue,
                  onTap: (item) => AssetDetailDrawer.show(
                    context,
                    asset: item,
                    state: state,
                    language: language,
                    onPrintLabel: () => onPrintLabel(item),
                    onQuickDispatch: onQuickDispatch != null ? () => onQuickDispatch!(item) : null,
                    onRequest: onRequest != null ? () => onRequest!(item) : null,
                    onEdit: state != null ? () => QuickRegisterTab.showAdaptive(context, state!, assetToEdit: item) : null,
                  ),
                ),
                if (state != null)
                  MagiqueRowAction<AssetItem>(
                    label: s.isSwahili ? 'Hariri' : 'Edit',
                    icon: Icons.edit_outlined,
                    color: AppColors.primaryBlue,
                    onTap: (item) => QuickRegisterTab.showAdaptive(context, state!, assetToEdit: item),
                  ),
                MagiqueRowAction<AssetItem>(
                  label: s.tooltipAudit,
                  icon: Icons.history_rounded,
                  onTap: (item) => onViewAudit(item),
                ),
                if (onBatchPrint != null || onLanPrint != null)
                  MagiqueRowAction<AssetItem>(
                    label: s.tooltipPrint,
                    icon: Icons.print_outlined,
                    onTap: (item) => onPrintLabel(item),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
