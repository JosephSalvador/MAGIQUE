import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../shared/widgets/common_widgets.dart';

class AssetDataTable extends StatelessWidget {
  final List<AssetItem> assets;
  final int sortColumnIndex;
  final bool sortAscending;
  final Function(int columnIndex, bool ascending) onSort;
  final Function(AssetItem asset) onPrintLabel;
  final Function(AssetItem asset) onViewAudit;
  final AppLanguage language;

  const AssetDataTable({
    super.key,
    required this.assets,
    required this.sortColumnIndex,
    required this.sortAscending,
    required this.onSort,
    required this.onPrintLabel,
    required this.onViewAudit,
    this.language = AppLanguage.english,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(language);
    final sortedAssets = List<AssetItem>.from(assets);
    sortedAssets.sort((a, b) {
      int cmp = 0;
      switch (sortColumnIndex) {
        case 0:
          cmp = a.displayTag.compareTo(b.displayTag);
          break;
        case 1:
          cmp = a.name.compareTo(b.name);
          break;
        case 2:
          cmp = a.category.compareTo(b.category);
          break;
        case 3:
          cmp = a.valueTzs.compareTo(b.valueTzs);
          break;
        case 4:
          cmp = a.status.compareTo(b.status);
          break;
        default:
          cmp = a.displayTag.compareTo(b.displayTag);
      }
      return sortAscending ? cmp : -cmp;
    });

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderLight),
        boxShadow: AppShadows.card,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.radiusLg,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            sortColumnIndex: sortColumnIndex,
            sortAscending: sortAscending,
            headingRowColor: WidgetStateProperty.all(AppColors.subtleSurface),
            horizontalMargin: AppSpacing.lg,
            columnSpacing: AppSpacing.xl,
            columns: [
              DataColumn(
                label: Text(s.colTag, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                onSort: onSort,
              ),
              DataColumn(
                label: Text(s.colName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                onSort: onSort,
              ),
              DataColumn(
                label: Text(s.colCategory, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                onSort: onSort,
              ),
              DataColumn(
                label: Text(s.colValue, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                numeric: true,
                onSort: onSort,
              ),
              DataColumn(
                label: Text(s.colStatus, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                onSort: onSort,
              ),
              DataColumn(
                label: Text(s.colAvailable, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
              ),
              DataColumn(
                label: Text(s.colCustodian, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
              ),
              DataColumn(
                label: Text(s.colActions, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
              ),
            ],
            rows: sortedAssets.map((asset) {
              final isBulk = asset.trackingType == AssetTrackingType.bulkQuantity;
              return DataRow(
                cells: [
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueTint,
                        borderRadius: AppRadius.radiusXs,
                      ),
                      child: Text(
                        asset.displayTag,
                        style: const TextStyle(
                          color: AppColors.primaryBlue,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(asset.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                        Text(
                          isBulk ? s.bulkItemBadge : 'SN: ${asset.serialNumber}',
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  DataCell(Text(asset.category, style: const TextStyle(fontSize: 12))),
                  DataCell(
                    Text(
                      formatTzs(asset.valueTzs),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.textPrimary),
                    ),
                  ),
                  DataCell(StatusBadge(status: asset.status)),
                  DataCell(
                    Text(
                      '${asset.availableQuantity} / ${asset.totalQuantity}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: asset.availableQuantity > 0 ? AppColors.successGreen : AppColors.dangerRed,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  DataCell(
                    asset.assignedTo != null
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.person_pin, size: 14, color: AppColors.primaryBlue),
                              const SizedBox(width: AppSpacing.xs),
                              Text(
                                '${asset.assignedTo}${asset.currentProjectName != null ? " (${asset.currentProjectName})" : ""}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ],
                          )
                        : Text(s.inStoreStatus, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.history_rounded, size: 16, color: AppColors.primaryBlue),
                          tooltip: s.tooltipAudit,
                          onPressed: () => onViewAudit(asset),
                        ),
                        IconButton(
                          icon: const Icon(Icons.print_outlined, size: 16, color: AppColors.textSecondary),
                          tooltip: s.tooltipPrint,
                          onPressed: () => onPrintLabel(asset),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
