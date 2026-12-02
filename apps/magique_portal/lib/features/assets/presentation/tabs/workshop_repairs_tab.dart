import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';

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
                final expandTabs = constraints.maxWidth >= 660;
                final tabs = [
                  _buildSubTab(0, 'Reactive Workshop Repairs (${damagedAssets.length})', Icons.build_circle_rounded, AppColors.primaryBlue, expanded: expandTabs),
                  _buildSubTab(1, 'Preventive Maintenance (PM) & Schedules (${pmLogs.length})', Icons.event_repeat_rounded, AppColors.tealAccent, expanded: expandTabs),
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

        // High Maintenance Drag Advisory Banner (If any asset repair drag exceeds 35% of cost)
        if (highDragAssets.isNotEmpty) ...[
          Container(
            padding: AppSpacing.paddingBase,
            margin: const EdgeInsets.only(bottom: AppSpacing.base),
            decoration: BoxDecoration(
              color: AppColors.warningBg,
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
                      const Text(
                        'High Maintenance Drag Advisory Detected',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.textPrimary),
                      ),
                      Text(
                        '${highDragAssets.length} asset(s) have accumulated repair costs exceeding 35% of their initial capital value (${highDragAssets.map((a) => a.displayTag).join(", ")}). Consider capital retirement.',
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
          _buildReactiveRepairsView(s, damagedAssets)
        else
          _buildPreventiveMaintenanceView(s, pmLogs),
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

  Widget _buildReactiveRepairsView(AppStrings s, List<AssetItem> damagedAssets) {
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
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  s.workshopSubtitle,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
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
                      decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: AppRadius.radiusPill),
                      child: Text(
                        '${damagedAssets.length} In Workshop',
                        style: const TextStyle(color: AppColors.dangerRed, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(s.repairsQueueSubtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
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
                            color: AppColors.successBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.3)),
                          ),
                          child: const Icon(Icons.verified_outlined, size: 36, color: AppColors.successGreen),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '100% Operational Fleet',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'All company equipment is currently in healthy working condition. No assets are flagged for workshop repairs.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.subtleSurface,
                            borderRadius: AppRadius.radiusMd,
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Row(
                            children: const [
                              Icon(Icons.info_outline_rounded, size: 15, color: AppColors.primaryBlue),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Damaged items flagged during returns will appear here automatically.',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                                ),
                              ),
                            ],
                          ),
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
                        color: AppColors.subtleSurface,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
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
                                  item.pendingRepairNotes ?? (item.conditionNotes ?? 'Assessment required'),
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () => setState(() => _repairAssetId = item.id),
                            child: const Text('Resolve', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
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

  Widget _buildPreventiveMaintenanceView(AppStrings s, List<PreventiveMaintenanceLog> pmLogs) {
    final allAssets = widget.state.assets;

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        // Schedule / Log PM Card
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
                      decoration: BoxDecoration(color: AppColors.tealTint, borderRadius: AppRadius.radiusMd),
                      child: const Icon(Icons.event_repeat_rounded, color: AppColors.tealAccent, size: 22),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Preventive Maintenance (PM) Logger', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          Text('Record scheduled routine service, calibrations, and sensor cleanings', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Asset Selector
                const Text('Select Equipment', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                DropdownButtonFormField<String>(
                  value: _pmAssetId ?? (allAssets.isNotEmpty ? allAssets.first.id : null),
                  isExpanded: true,
                  items: allAssets.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text('${a.displayTag} · ${a.name} (Next PM: ${a.nextServiceDueDate != null ? a.nextServiceDueDate!.toString().split(" ")[0] : "None"})', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _pmAssetId = val);
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Task Description
                const Text('Maintenance Procedure / Task', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _pmTaskController,
                  decoration: const InputDecoration(hintText: 'e.g. 500-Hour Fan Bearing & Optical Cleaning'),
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
                          const Text('Technician / Service Center', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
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
                          const Text('Service Cost (TZS)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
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
                            const SnackBar(content: Text('Scheduled PM Task successfully!'), backgroundColor: AppColors.primaryBlue),
                          );
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 16),
                        label: const Text('Schedule for Next Month'),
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
                            const SnackBar(content: Text('Logged Completed PM Service into Ledger!'), backgroundColor: AppColors.successGreen),
                          );
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.tealAccent, foregroundColor: Colors.white),
                        icon: const Icon(Icons.verified_rounded, size: 16),
                        label: const Text('Log Completed PM'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Active PM Schedules Table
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
                    const Text('Service & Calibration Ledger', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.tealTint, borderRadius: AppRadius.radiusPill),
                      child: Text(
                        '${pmLogs.length} Records',
                        style: const TextStyle(color: AppColors.tealAccent, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text('Auditable preventive maintenance procedures and routine service history', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                const SizedBox(height: AppSpacing.base),

                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: pmLogs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, idx) {
                    final log = pmLogs[idx];
                    final isOverdue = log.isOverdue;
                    final isDone = log.status == 'Completed';

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isDone ? AppColors.successBg : (isOverdue ? AppColors.dangerBg : AppColors.primaryBlueTint),
                              borderRadius: AppRadius.radiusXs,
                            ),
                            child: Text(
                              log.assetTag,
                              style: TextStyle(
                                color: isDone ? AppColors.successGreen : (isOverdue ? AppColors.dangerRed : AppColors.primaryBlue),
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${log.assetName} · ${log.taskDescription}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                                Text('Tech: ${log.technicianName} · Scheduled: ${log.scheduledDate.toString().split(" ")[0]}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                          ),
                          if (log.costTzs > 0)
                            Text(formatTzs(log.costTzs), style: AppTypography.tabularStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
                        ],
                      ),
                    );
                  },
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

    final settled = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: 'Authorize Repair Settlement',
      subtitle: 'Enter your 4-digit PIN to confirm workshop settlement of ${formatTzs(cost)}',
      authorizerLabel: widget.state.currentPersona.name,
      accentColor: AppColors.primaryBlue,
      icon: Icons.handyman_rounded,
      summaryReceipt: {
        'Asset': targetAsset.name,
        'Tag': targetAsset.shortTag,
        'Repair Cost': formatTzs(cost),
        'Invoice Ref': invoice,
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
        return const StepUpAuthOutcome<bool>(success: false, error: 'Failed to settle repair.');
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
