import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/magique_ui.dart';

class WorkshopRepairsTab extends StatefulWidget {
  final AppState state;

  const WorkshopRepairsTab({super.key, required this.state});

  @override
  State<WorkshopRepairsTab> createState() => _WorkshopRepairsTabState();
}

class _WorkshopRepairsTabState extends State<WorkshopRepairsTab> {
  int _activeSubTab = 0; // 0: Reactive Repairs, 1: Preventive Maintenance (PM)

  // Reactive repair form controllers
  String? _repairAssetId;
  final TextEditingController _costController = TextEditingController(text: '450000');
  final TextEditingController _invoiceController = TextEditingController(text: 'INV-DAR-8842');
  final TextEditingController _notesController = TextEditingController(text: 'Fundi lens alignment & cleaned');

  // PM Form controllers
  String? _pmAssetId;
  final TextEditingController _pmTaskController = TextEditingController(text: 'Quarterly Sensor Clean & Calibration');
  final TextEditingController _pmTechController = TextEditingController(text: 'Juma Fundi Tech');
  final TextEditingController _pmCostController = TextEditingController(text: '120000');

  @override
  void dispose() {
    _costController.dispose();
    _invoiceController.dispose();
    _notesController.dispose();
    _pmTaskController.dispose();
    _pmTechController.dispose();
    _pmCostController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final isSwahili = widget.state.isSwahili;
    final damagedAssets = widget.state.assets.where((a) => a.isUnderRepair).toList();
    final highDragAssets = widget.state.assets.where((a) => a.hasHighMaintenanceDrag).toList();
    final pmLogs = widget.state.preventiveMaintenanceLogs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Sub-Tab Switcher
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.base),
          child: Material(
            color: AppColors.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.radiusLg,
              side: const BorderSide(color: AppColors.borderLight),
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final expandTabs = constraints.maxWidth >= 520;
                final tabs = [
                  _buildSubTab(
                    0,
                    '${s.repairsTitle} (${damagedAssets.length})',
                    Icons.build_circle_rounded,
                    damagedAssets.isNotEmpty ? AppColors.dangerRed : AppColors.successGreen,
                    expanded: expandTabs,
                  ),
                  _buildSubTab(
                    1,
                    '${isSwahili ? 'Matunzo' : 'Service Log'} (${pmLogs.length})',
                    Icons.event_repeat_rounded,
                    AppColors.primaryBlue,
                    expanded: expandTabs,
                  ),
                ];
                if (expandTabs) {
                  return Row(children: tabs);
                }
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: tabs),
                );
              },
            ),
          ),
        ),

        // High Repair Cost Alert (Amber traffic-light)
        if (highDragAssets.isNotEmpty) ...[
          Container(
            padding: AppSpacing.paddingBase,
            margin: const EdgeInsets.only(bottom: AppSpacing.base),
            decoration: BoxDecoration(
              color: AppColors.warningAmberBg,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.warningAmber.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: AppColors.warningAmber, size: 22),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSwahili ? 'Gharama Kubwa ya Matengenezo' : 'High Repair Cost',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.textPrimary),
                      ),
                      Text(
                        '${highDragAssets.length} ${isSwahili ? 'vifaa (>35%)' : 'items (>35%)'}: ${highDragAssets.map((a) => a.displayTag).join(", ")}',
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],

        // Active Tab View
        if (_activeSubTab == 0)
          _buildReactiveRepairsView(s, isSwahili, damagedAssets)
        else
          _buildPreventiveMaintenanceView(s, isSwahili, pmLogs),
      ],
    );
  }

  Widget _buildSubTab(int index, String label, IconData icon, Color color, {bool expanded = true}) {
    final isSelected = _activeSubTab == index;
    final tab = InkWell(
      onTap: () => setState(() => _activeSubTab = index),
      borderRadius: AppRadius.radiusLg,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: isSelected ? color : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: isSelected ? color : AppColors.textMuted),
            const SizedBox(width: 8),
            if (expanded)
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? AppColors.textPrimary : AppColors.textMuted,
                  ),
                ),
              )
            else
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? AppColors.textPrimary : AppColors.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
    return expanded ? Expanded(child: tab) : tab;
  }

  Widget _buildReactiveRepairsView(AppStrings s, bool isSwahili, List<AssetItem> damagedAssets) {
    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        // Settle Repair Invoice Form
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.build_circle_rounded, color: AppColors.primaryBlue, size: 24),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        s.workshopTitle,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Select Damaged Asset
                Text(s.fieldSelectDamagedAsset, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                DropdownButtonFormField<String>(
                  value: _repairAssetId ?? (damagedAssets.isNotEmpty ? damagedAssets.first.id : null),
                  isExpanded: true,
                  items: damagedAssets.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text('${a.displayTag} · ${a.name}', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _repairAssetId = val);
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Repair Cost
                Text(s.fieldRepairCost, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _costController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '450,000'),
                ),
                const SizedBox(height: AppSpacing.md),

                // Invoice Ref
                Text(s.fieldReceiptNo, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _invoiceController,
                  decoration: InputDecoration(hintText: s.hintReceiptNo),
                ),
                const SizedBox(height: AppSpacing.md),

                // Service Notes
                Text(s.fieldWorkDone, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _notesController,
                  decoration: InputDecoration(hintText: s.hintWorkDone),
                ),
                const SizedBox(height: AppSpacing.lg),

                ElevatedButton(
                  onPressed: damagedAssets.isEmpty ? null : () => _handleSettleRepair(damagedAssets, s),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.task_alt_rounded, size: 18),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          s.btnSettleRepair,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Damaged Assets Queue
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        s.repairsQueueTitle,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: damagedAssets.isNotEmpty ? AppColors.dangerRedBg : AppColors.successGreenBg,
                        borderRadius: AppRadius.radiusPill,
                      ),
                      child: Text(
                        '${damagedAssets.length}',
                        style: TextStyle(
                          color: damagedAssets.isNotEmpty ? AppColors.dangerRed : AppColors.successGreen,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.base),

                if (damagedAssets.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.successGreenBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.3)),
                          ),
                          child: const Icon(Icons.verified_outlined, size: 36, color: AppColors.successGreen),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          s.zeroRepairsMsg,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.textPrimary),
                        ),
                      ],
                    ),
                  )
                else
                  for (final item in damagedAssets) ...[
                    Container(
                      padding: AppSpacing.paddingMd,
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.dangerRedBg.withValues(alpha: 0.35),
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        children: [
                          AssetTagBadge(tag: item.displayTag),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                Text(
                                  item.pendingRepairNotes ?? (item.conditionNotes ?? s.repairPendingNote),
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () => setState(() => _repairAssetId = item.id),
                            child: Text(s.btnSelectThis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPreventiveMaintenanceView(AppStrings s, bool isSwahili, List<PreventiveMaintenanceLog> pmLogs) {
    final allAssets = widget.state.assets;

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        // Schedule / Log Service Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: AppSpacing.paddingSm,
                      decoration: BoxDecoration(color: AppColors.primaryBlueTint, borderRadius: AppRadius.radiusMd),
                      child: const Icon(Icons.event_repeat_rounded, color: AppColors.primaryBlue, size: 22),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        isSwahili ? 'Ratiba ya Matunzo' : 'Routine Service',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Asset Selector
                Text(s.fieldSelectAsset, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                DropdownButtonFormField<String>(
                  value: _pmAssetId ?? (allAssets.isNotEmpty ? allAssets.first.id : null),
                  isExpanded: true,
                  items: allAssets.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text('${a.displayTag} · ${a.name}', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _pmAssetId = val);
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Task Description
                Text(isSwahili ? 'Kazi ya Matunzo' : 'Service Task', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _pmTaskController,
                  decoration: InputDecoration(
                    hintText: isSwahili ? 'mf. Usafishaji wa lenzi' : 'e.g. Sensor clean',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Technician & Cost
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isSwahili ? 'Fundi' : 'Technician', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          TextField(controller: _pmTechController),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.fieldRepairCost, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          TextField(controller: _pmCostController, keyboardType: TextInputType.number),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final assetId = _pmAssetId ?? (allAssets.isNotEmpty ? allAssets.first.id : null);
                          if (assetId == null) return;
                          widget.state.schedulePreventiveMaintenance(
                            assetId: assetId,
                            taskDescription: _pmTaskController.text.trim(),
                            scheduledDate: DateTime.now().add(const Duration(days: 30)),
                            technicianName: _pmTechController.text.trim(),
                          );
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isSwahili ? 'Ratiba imehifadhiwa' : 'Service scheduled'),
                              backgroundColor: AppColors.primaryBlue,
                            ),
                          );
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 16),
                        label: Text(isSwahili ? 'Mwezi Ujao' : 'Next Month'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final assetId = _pmAssetId ?? (allAssets.isNotEmpty ? allAssets.first.id : null);
                          if (assetId == null) return;
                          final cost = double.tryParse(_pmCostController.text) ?? 0.0;
                          widget.state.logPreventiveMaintenance(
                            assetId: assetId,
                            taskDescription: _pmTaskController.text.trim(),
                            technicianName: _pmTechController.text.trim(),
                            costTzs: cost,
                          );
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isSwahili ? 'Matunzo yamehifadhiwa' : 'Service logged'),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.successGreen, foregroundColor: Colors.white),
                        icon: const Icon(Icons.verified_rounded, size: 16),
                        label: Text(isSwahili ? 'Hifadhi' : 'Log Service'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Service History Card (Traffic-light: Green Done, Amber Scheduled, Red Overdue)
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSwahili ? 'Kumbukumbu ya Matunzo' : 'Service History',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.primaryBlueTint, borderRadius: AppRadius.radiusPill),
                      child: Text(
                        '${pmLogs.length}',
                        style: const TextStyle(color: AppColors.primaryBlue, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.base),

                MagiqueDataTable<PreventiveMaintenanceLog>(
                  items: pmLogs,
                    itemId: (log) => '${log.assetTag}_${log.scheduledDate.toIso8601String()}_${log.taskDescription}',
                    title: isSwahili ? 'Kumbukumbu ya Matunzo' : 'Service History',
                    availablePageSizes: const [5, 10, 20],
                    initialPageSize: 5,
                    initialSortColumnIndex: 3,
                    initialSortAscending: false,
                    searchHint: isSwahili ? 'Tafuta stika, kifaa, au fundi...' : 'Search tag, asset, or technician...',
                    searchMatcher: (log, q) =>
                        log.assetTag.toLowerCase().contains(q) ||
                        log.assetName.toLowerCase().contains(q) ||
                        log.taskDescription.toLowerCase().contains(q) ||
                        log.technicianName.toLowerCase().contains(q),
                    mobileCardBuilder: (context, log) {
                      final isOverdue = log.isOverdue;
                      final isDone = log.status == 'Completed';
                      final tone = isDone
                          ? TrafficLightTone.green
                          : (isOverdue ? TrafficLightTone.red : TrafficLightTone.amber);
                      return Container(
                        padding: AppSpacing.paddingBase,
                        decoration: BoxDecoration(
                          color: AppColors.cardSurface,
                          borderRadius: AppRadius.radiusLg,
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(log.assetTag, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                                MagiqueStatusBadge.trafficLight(status: log.status, tone: tone),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('${log.assetName} · ${log.taskDescription}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                            Text('${log.technicianName} · ${log.scheduledDate.toString().split(" ")[0]}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                      );
                    },
                    columns: [
                      MagiqueTableColumn<PreventiveMaintenanceLog>(
                        id: 'tag',
                        label: isSwahili ? 'STIKA' : 'TAG',
                        sortable: true,
                        comparator: (a, b) => a.assetTag.compareTo(b.assetTag),
                        cellBuilder: (context, log) => Text(log.assetTag, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                      ),
                      MagiqueTableColumn<PreventiveMaintenanceLog>(
                        id: 'task',
                        label: isSwahili ? 'KIFAA & KAZI' : 'ASSET & TASK',
                        sortable: true,
                        comparator: (a, b) => a.assetName.compareTo(b.assetName),
                        cellBuilder: (context, log) => Text(
                          '${log.assetName} · ${log.taskDescription}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
                      ),
                      MagiqueTableColumn<PreventiveMaintenanceLog>(
                        id: 'tech',
                        label: isSwahili ? 'FUNDI' : 'TECHNICIAN',
                        sortable: true,
                        comparator: (a, b) => a.technicianName.compareTo(b.technicianName),
                        cellBuilder: (context, log) => Text(log.technicianName, style: const TextStyle(fontSize: 12)),
                      ),
                      MagiqueTableColumn<PreventiveMaintenanceLog>(
                        id: 'date',
                        label: isSwahili ? 'TAREHE' : 'DATE',
                        sortable: true,
                        comparator: (a, b) => a.scheduledDate.compareTo(b.scheduledDate),
                        cellBuilder: (context, log) => Text(
                          log.scheduledDate.toString().split(' ')[0],
                          style: AppTypography.tabularStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                      ),
                      MagiqueTableColumn<PreventiveMaintenanceLog>(
                        id: 'status',
                        label: isSwahili ? 'HALI' : 'STATUS',
                        sortable: true,
                        comparator: (a, b) => a.status.compareTo(b.status),
                        cellBuilder: (context, log) {
                          final tone = log.status == 'Completed'
                              ? TrafficLightTone.green
                              : (log.isOverdue ? TrafficLightTone.red : TrafficLightTone.amber);
                          return MagiqueStatusBadge.trafficLight(status: log.status, tone: tone);
                        },
                      ),
                      MagiqueTableColumn<PreventiveMaintenanceLog>(
                        id: 'cost',
                        label: isSwahili ? 'GHARAMA' : 'COST',
                        numeric: true,
                        sortable: true,
                        comparator: (a, b) => a.costTzs.compareTo(b.costTzs),
                        cellBuilder: (context, log) => Text(
                          log.costTzs > 0 ? formatTzs(log.costTzs) : '—',
                          style: AppTypography.tabularStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleSettleRepair(List<AssetItem> damagedAssets, AppStrings s) async {
    final assetId = _repairAssetId ?? (damagedAssets.isNotEmpty ? damagedAssets.first.id : null);
    if (assetId == null) return;

    final targetAsset = damagedAssets.firstWhere((a) => a.id == assetId, orElse: () => damagedAssets.first);
    final cost = double.tryParse(_costController.text.replaceAll(',', '')) ?? 0.0;
    final invoice = _invoiceController.text.trim();
    final notes = _notesController.text.trim();
    final isSwahili = widget.state.isSwahili;

    final settled = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: isSwahili ? 'Idhinisha Malipo' : 'Authorize Pay',
      authorizerLabel: widget.state.currentPersona.name,
      accentColor: AppColors.primaryBlue,
      icon: Icons.handyman_rounded,
      isSwahili: isSwahili,
      summaryReceipt: {
        s.fieldTargetAsset: targetAsset.name,
        s.colTag: targetAsset.shortTag,
        s.fieldRepairCost: formatTzs(cost),
        s.fieldReceiptNo: invoice,
      },
      onAuthorize: (pin) async {
        final success = widget.state.settleRepairInvoice(
          assetId: assetId,
          repairCostTzs: cost,
          invoiceRef: invoice,
          notes: notes,
        );
        if (success) {
          return const StepUpAuthOutcome<bool>(success: true, data: true);
        }
        return StepUpAuthOutcome<bool>(
          success: false,
          error: isSwahili ? 'Imeshindwa kulipa' : 'Payment failed',
        );
      },
    );

    if (settled == true && mounted) {
      setState(() => _repairAssetId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.settleSuccessMsg(invoice)),
          backgroundColor: AppColors.successGreen,
        ),
      );
    }
  }
}
