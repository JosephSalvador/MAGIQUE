import 'package:flutter/material.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/api_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';

class WorkshopRepairsTab extends StatefulWidget {
  final AppState state;

  const WorkshopRepairsTab({super.key, required this.state});

  @override
  State<WorkshopRepairsTab> createState() => _WorkshopRepairsTabState();
}

class _WorkshopRepairsTabState extends State<WorkshopRepairsTab> {
  String? _assetId;
  final TextEditingController _costController = TextEditingController(text: '450000');
  final TextEditingController _invoiceController = TextEditingController(text: 'INV-DAR-8842');
  final TextEditingController _notesController = TextEditingController(text: 'Fundi lens alignment & cleaned');

  @override
  void dispose() {
    _costController.dispose();
    _invoiceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final damagedAssets = widget.state.assets.where((a) =>
        a.status == 'Workshop Repair' || a.damagePendingAssessment || a.status == 'Damaged').toList();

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
                const Row(
                  children: [
                    Icon(Icons.build_circle_rounded, color: AppColors.primaryBlue, size: 24),
                    SizedBox(width: AppSpacing.sm),
                    Text(
                      'Settle Workshop Repair Invoice',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Enter actual fundi receipt/quote (TZS). Closes damage liability and restores gear to Available status.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Select Damaged Asset
                const Text('Select Asset in Repair', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                DropdownButtonFormField<String>(
                  value: _assetId ?? (damagedAssets.isNotEmpty ? damagedAssets.first.id : null),
                  isExpanded: true,
                  items: damagedAssets.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text('${a.displayTag} · ${a.name}', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _assetId = val);
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Repair Cost
                const Text('Actual Repair Cost (TZS)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _costController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '450,000'),
                ),
                const SizedBox(height: AppSpacing.md),

                // Invoice Ref
                const Text('Fundi / Service Center Invoice #', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _invoiceController,
                  decoration: const InputDecoration(hintText: 'e.g. INV-SONY-99201, RECEIPT-FUNDI-44'),
                ),
                const SizedBox(height: AppSpacing.md),

                // Service Notes
                const Text('Service Work Done Notes', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _notesController,
                  decoration: const InputDecoration(hintText: 'e.g. Lens group replaced and calibrated, tested fine'),
                ),
                const SizedBox(height: AppSpacing.lg),

                ElevatedButton(
                  onPressed: () => _handleSettleRepair(damagedAssets),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_rounded, size: 18),
                      SizedBox(width: AppSpacing.sm),
                      Text('Settle Invoice & Return to Available', style: TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Damaged Hardware Queue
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
                const Text(
                  'Hardware in Repair / Workshop',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Equipment undergoing inspection or waiting for parts.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.base),

                if (damagedAssets.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('Zero gear in repair. 100% of equipment operational!')),
                  )
                else
                  for (final item in damagedAssets) ...[
                    Container(
                      padding: AppSpacing.paddingMd,
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.dangerBg,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                            decoration: BoxDecoration(
                              color: AppColors.dangerRed,
                              borderRadius: AppRadius.radiusXs,
                            ),
                            child: Text(
                              item.displayTag,
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                Text(item.pendingRepairNotes ?? 'Workshop Assessment Pending', style: const TextStyle(color: AppColors.dangerRed, fontSize: 11)),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _assetId = item.id),
                            child: const Text('Settle', style: TextStyle(fontWeight: FontWeight.w700)),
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

  void _handleSettleRepair(List<AssetItem> damagedAssets) {
    final assetId = _assetId ?? (damagedAssets.isNotEmpty ? damagedAssets.first.id : null);
    if (assetId == null) return;

    final cost = double.tryParse(_costController.text.replaceAll(',', '')) ?? 0.0;
    final invoice = _invoiceController.text.trim();

    final success = widget.state.settleRepairInvoice(
      assetId: assetId,
      repairCostTzs: cost,
      invoiceRef: invoice.isNotEmpty ? invoice : 'INV-SETTLED',
      notes: _notesController.text.trim(),
    );

    if (success) {
      final assetObj = widget.state.assets.firstWhere((a) => a.id == assetId, orElse: () => damagedAssets.first);
      ApiService.settleRepairInvoice(
        tagOrCode: assetObj.displayTag,
        actualRepairCostTzs: cost,
        invoiceRef: invoice.isNotEmpty ? invoice : 'INV-SETTLED',
        notes: _notesController.text.trim(),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Repair settled (${formatTzs(cost)}). Item restored to Available inventory!'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      setState(() {});
    }
  }
}
