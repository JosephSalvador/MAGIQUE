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
                      'Kurekebisha Vifaa Vibovu & Malipo ya Fundi',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Ingiza gharama halisi na risiti kutoka kwa fundi. Kifaa kitarekebishwa na kurudishwa kwenye orodha ya vifaa vizima stoo.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Select Damaged Asset
                const Text('Chagua Kifaa Kilichopo kwa Fundi', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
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
                const Text('Gharama ya Fundi (TZS)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _costController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '450,000'),
                ),
                const SizedBox(height: AppSpacing.md),

                // Invoice Ref
                const Text('Namba ya Risiti ya Fundi', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _invoiceController,
                  decoration: const InputDecoration(hintText: 'Mfano: RISITI-FUNDI-44, INV-DAR-8842'),
                ),
                const SizedBox(height: AppSpacing.md),

                // Service Notes
                const Text('Kazi Aliyofanya Fundi', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _notesController,
                  decoration: const InputDecoration(hintText: 'Mfano: Lenzi imesafishwa na kurudishwa sawa, waya mpya umewekwa'),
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
                      Text('Thibitisha Malipo & Rudisha Kifaa Stoo', style: TextStyle(fontWeight: FontWeight.w700)),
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
                  'Orodha ya Vifaa Vilivyopo kwa Fundi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Vifaa vilivyoharibika vinavyosubiri kutengenezwa au kulipiwa.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.base),

                if (damagedAssets.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('Hakuna kifaa kibovu kwa sasa. Vifaa vyote ni vizima!')),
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
                                Text(item.pendingRepairNotes ?? 'Kinangoja kupelekwa kwa fundi', style: const TextStyle(color: AppColors.dangerRed, fontSize: 11)),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _assetId = item.id),
                            child: const Text('Lipa Fundi', style: TextStyle(fontWeight: FontWeight.w700)),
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
          content: Text('Malipo ya fundi yamethibitishwa (${formatTzs(cost)}). Kifaa kimerudishwa stoo kikiwa kizima!'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      setState(() {});
    }
  }
}
