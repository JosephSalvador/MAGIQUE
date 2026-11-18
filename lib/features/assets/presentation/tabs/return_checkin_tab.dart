import 'package:flutter/material.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/api_service.dart';
import '../../../../core/services/offline_sync_queue.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';

class ReturnCheckinTab extends StatefulWidget {
  final AppState state;
  final String? initialAssetShortTag;
  final int? initialQuantity;

  const ReturnCheckinTab({
    super.key,
    required this.state,
    this.initialAssetShortTag,
    this.initialQuantity,
  });

  @override
  State<ReturnCheckinTab> createState() => _ReturnCheckinTabState();
}

class _ReturnCheckinTabState extends State<ReturnCheckinTab> {
  String? _assetId;
  final TextEditingController _qtyController = TextEditingController(text: '1');
  bool _isDamaged = false;
  final TextEditingController _damageNotesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialQuantity != null) {
      _qtyController.text = widget.initialQuantity.toString();
    }
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _damageNotesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeItems = widget.state.assets.where((a) =>
        a.status == 'On Location (Gig)' || a.status == 'In Use' || a.status == 'Personal Custody').toList();

    // Check if initial tag matches
    if (_assetId == null && widget.initialAssetShortTag != null) {
      final match = activeItems.where((a) => a.displayTag == widget.initialAssetShortTag).firstOrNull;
      if (match != null) {
        _assetId = match.id;
      }
    }

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        // Return Gateway Card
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
                    Icon(Icons.assignment_turned_in_rounded, color: AppColors.primaryBlue, size: 24),
                    SizedBox(width: AppSpacing.sm),
                    Text(
                      'Kupokea Vifaa Vilivyorudi Stoo',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Kagua vifaa vinavyorudi kutoka kazini. Kama kimeharibika au kuvunjika, weka alama kipelekwe kwa fundi.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Select Asset
                const Text('Chagua Kifaa Kinachorudishwa', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                DropdownButtonFormField<String>(
                  value: _assetId ?? (activeItems.isNotEmpty ? activeItems.first.id : null),
                  isExpanded: true,
                  items: activeItems.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text(
                        '${a.displayTag} · ${a.name} (${a.assignedTo ?? "Kazi ya Nje"})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _assetId = val);
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Quantity
                const Text('Idadi ya Vifaa Vilivyorudi (Vipande)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _qtyController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '1'),
                ),
                const SizedBox(height: AppSpacing.base),

                // Damage Toggle
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Kifaa Kimeharibika / Kimevunjika?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  subtitle: const Text('Kikiwa kibovu kitapelekwa kwa fundi kutengenezwa. Malipo ya fundi yatawekwa baadaye risiti ikija.', style: TextStyle(fontSize: 11)),
                  value: _isDamaged,
                  onChanged: (val) => setState(() => _isDamaged = val),
                ),

                if (_isDamaged) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const Text('Maelezo ya Uharibifu (Kimeharibika vipi?)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpacing.xxs),
                  TextField(
                    controller: _damageNotesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Mfano: Lenzi imekwaruzika, waya umekatika, hakina sauti...',
                    ),
                  ),
                ],

                const SizedBox(height: AppSpacing.lg),

                ElevatedButton(
                  onPressed: () => _handleSubmitCheckin(activeItems),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isDamaged ? AppColors.warningAmber : AppColors.successGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(_isDamaged ? Icons.build_circle_outlined : Icons.check_circle_outline_rounded, size: 18),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        _isDamaged ? 'Peleka Kifaa kwa Fundi' : 'Kamilisha Kupokea Kifaa Salama',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Currently In-Field Hardware List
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
                  'Vifaa Vilivyopo Nje ya Stoo Hivi Sasa',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Vifaa vinavyosubiriwa kurudishwa na kukaguliwa stoo.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.base),

                if (activeItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('Vifaa vyote vimerudi salama stoo.')),
                  )
                else
                  for (final item in activeItems) ...[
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
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: AppRadius.radiusXs,
                            ),
                            child: Text(
                              item.displayTag,
                              style: const TextStyle(color: AppColors.primaryBlue, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                Text('Yupo naye: ${item.assignedTo ?? "Haijulikani"}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _assetId = item.id),
                            child: const Text('Chagua Hiki', style: TextStyle(fontWeight: FontWeight.w700)),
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

  void _handleSubmitCheckin(List<AssetItem> activeItems) {
    final assetId = _assetId ?? (activeItems.isNotEmpty ? activeItems.first.id : null);
    if (assetId == null) return;

    final qty = int.tryParse(_qtyController.text) ?? 1;

    final success = widget.state.checkInAsset(
      assetId: assetId,
      quantityReturned: qty,
      isDamaged: _isDamaged,
      damageNotes: _isDamaged ? _damageNotesController.text.trim() : null,
    );

    if (success) {
      final assetObj = widget.state.assets.firstWhere((a) => a.id == assetId, orElse: () => activeItems.first);

      try {
        ApiService.checkInAsset(
          assetTagOrCode: assetObj.displayTag,
          storeKeeperUserId: widget.state.currentPersona.businessUnitId ?? '11111111-1111-1111-1111-111111111111',
          quantityReturned: qty,
          isDamaged: _isDamaged,
          damageNotes: _isDamaged ? _damageNotesController.text.trim() : null,
          estimatedCostTzs: 0,
        );
      } catch (e) {
        OfflineSyncQueue().enqueue(OfflineActionType.checkin, {
          'assetTagOrCode': assetObj.displayTag,
          'storeKeeperUserId': widget.state.currentPersona.businessUnitId ?? '11111111-1111-1111-1111-111111111111',
          'quantityReturned': qty,
          'isDamaged': _isDamaged,
          'damageNotes': _isDamaged ? _damageNotesController.text.trim() : null,
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isDamaged
              ? 'Kifaa kimewekwa alama kama kibovu. Kimepelekwa kwenye orodha ya fundi.'
              : 'Kifaa kimepokelewa salama stoo! Vipande $qty vimerudishwa kwenye idadi ya vifaa vizima.'),
          backgroundColor: _isDamaged ? AppColors.warningAmber : AppColors.successGreen,
        ),
      );
      setState(() {});
    }
  }
}
