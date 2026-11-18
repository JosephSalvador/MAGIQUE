import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/api_service.dart';
import '../../../../core/services/offline_sync_queue.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';

class ConcertDispatchTab extends StatefulWidget {
  final AppState state;
  final String? initialAssetId;
  final Function(String assetShortTag, int quantity) onNavigateToReturn;

  const ConcertDispatchTab({
    super.key,
    required this.state,
    this.initialAssetId,
    required this.onNavigateToReturn,
  });

  @override
  State<ConcertDispatchTab> createState() => _ConcertDispatchTabState();
}

class _ConcertDispatchTabState extends State<ConcertDispatchTab> {
  String? _assetId;
  String _custodian = 'Peter John';
  final TextEditingController _gigNameController = TextEditingController(text: 'Mlimani City Concert');
  final TextEditingController _qtyController = TextEditingController(text: '1');
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _assetId = widget.initialAssetId;
  }

  @override
  void dispose() {
    _gigNameController.dispose();
    _qtyController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final availableAssets = widget.state.assets.where((a) => a.availableQuantity > 0).toList();
    final activeDispatches = widget.state.assetCheckoutHistory.where((h) => h.returnedAt == null).toList();

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        // Dispatch Form Card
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
                    const Icon(Icons.local_shipping_rounded, color: AppColors.primaryBlue, size: 22),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        s.dispatchTitle,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  s.dispatchSubtitle,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Project / Gig Title
                Text(s.fieldJobName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _gigNameController,
                  decoration: InputDecoration(hintText: s.hintJobName),
                ),
                const SizedBox(height: AppSpacing.md),

                // Select Asset
                Text(s.fieldSelectAsset, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                DropdownButtonFormField<String>(
                  value: _assetId ?? (availableAssets.isNotEmpty ? availableAssets.first.id : null),
                  isExpanded: true,
                  items: availableAssets.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text(
                        '${a.displayTag} · ${a.name} (${widget.state.isSwahili ? "Zilivyopo: " : "Available: "}${a.availableQuantity})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _assetId = val);
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Qty & Custodian
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.fieldQuantityToLoad, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          TextField(
                            controller: _qtyController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: '1'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.fieldCustodian, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          DropdownButtonFormField<String>(
                            value: _custodian,
                            isExpanded: true,
                            items: [
                              'Peter John (Driver / Transport)',
                              'Asha Daniel (Live Sound Engineer)',
                              'Joel Mrema (Lead Cameraman)',
                              'Baraka Peter (Editor / DIT)',
                            ].map((name) {
                              final short = name.split(' (')[0];
                              return DropdownMenuItem(value: short, child: Text(name, overflow: TextOverflow.ellipsis));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _custodian = val);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Submit Button
                ElevatedButton(
                  onPressed: () => _handleSubmitDispatch(availableAssets, s),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.verified_user_rounded, size: 18),
                      const SizedBox(width: AppSpacing.sm),
                      Text(s.btnDispatchWithPin, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Active Dispatches Manifest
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
                Text(
                  s.activeDispatchesTitle,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  s.activeDispatchesSubtitle,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.base),

                if (activeDispatches.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text(s.emptyDispatches)),
                  )
                else
                  for (final item in activeDispatches) ...[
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
                              color: AppColors.warningBg,
                              borderRadius: AppRadius.radiusXs,
                            ),
                            child: Text(
                              item.shortTag,
                              style: const TextStyle(color: AppColors.warningAmber, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.assetName,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                                Text(
                                  '${item.quantity}x · ${s.custodianPrefix(item.custodianName)}${item.projectName != null ? " · ${item.projectName}" : ""}',
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => widget.onNavigateToReturn(item.shortTag, item.quantity),
                            child: Text(s.btnReturnShort, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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

  void _handleSubmitDispatch(List<AssetItem> availableAssets, AppStrings s) {
    final assetId = _assetId ?? (availableAssets.isNotEmpty ? availableAssets.first.id : null);
    if (assetId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.state.isSwahili ? 'Hakuna vifaa vilivyopo stoo vya kutoa.' : 'No available items to issue.')),
      );
      return;
    }

    final qty = int.tryParse(_qtyController.text) ?? 1;
    final gigName = _gigNameController.text.trim();
    final defaultJob = widget.state.isSwahili ? 'Kazi ya Nje' : 'Field Job';
    final assetObj = widget.state.assets.firstWhere((a) => a.id == assetId, orElse: () => availableAssets.first);

    _showEnterpriseDispatchPinDialog(
      asset: assetObj,
      quantity: qty,
      gigName: gigName.isNotEmpty ? gigName : defaultJob,
      custodian: _custodian,
      s: s,
      onConfirmed: () {
        final success = widget.state.dispatchAsset(
          assetId: assetId,
          custodianName: _custodian,
          purpose: 'GigOrProject',
          projectName: gigName.isNotEmpty ? gigName : defaultJob,
          quantity: qty,
        );

        if (success) {
          // Sync to PostgreSQL Backend API with Offline Queue Resilience
          try {
            ApiService.dispatchAsset(
              assetTagOrCode: assetObj.displayTag,
              custodianUserId: '11111111-1111-1111-1111-111111111111',
              purpose: 0,
              projectName: gigName.isNotEmpty ? gigName : defaultJob,
              quantity: qty,
            );
          } catch (e) {
            OfflineSyncQueue().enqueue(OfflineActionType.dispatch, {
              'assetTagOrCode': assetObj.displayTag,
              'custodianUserId': '11111111-1111-1111-1111-111111111111',
              'purpose': 0,
              'projectName': gigName.isNotEmpty ? gigName : defaultJob,
              'quantity': qty,
            });
          }

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(widget.state.isSwahili
                  ? 'Vifaa vimetolewa salama: vipande $qty kwenda kwa $_custodian kwa ajili ya $gigName!'
                  : 'Issued $qty units to $_custodian for $gigName!'),
              backgroundColor: AppColors.successGreen,
            ),
          );
          setState(() {});
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(widget.state.isSwahili
                  ? 'Huwezi kutoa: Idadi ya vifaa iliyopo stoo haitoshi.'
                  : 'Cannot issue: insufficient available quantity in store.'),
              backgroundColor: AppColors.dangerRed,
            ),
          );
        }
      },
    );
  }

  void _showEnterpriseDispatchPinDialog({
    required AssetItem asset,
    required int quantity,
    required String gigName,
    required String custodian,
    required AppStrings s,
    required VoidCallback onConfirmed,
  }) {
    final storeKeeperPinCtrl = TextEditingController(text: '1234');
    final custodianPinCtrl = TextEditingController(text: '1234');
    String? errorMessage;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
          title: Row(
            children: [
              Container(
                padding: AppSpacing.paddingSm,
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint,
                  borderRadius: AppRadius.radiusMd,
                ),
                child: const Icon(Icons.security_rounded, color: AppColors.primaryBlue, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.pinDialogTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    Text(s.pinDialogSubtitle, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: AppSpacing.paddingMd,
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('[${asset.displayTag}] ${asset.name}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      Text('${widget.state.isSwahili ? "IDADI" : "QTY"}: $quantity • ${widget.state.isSwahili ? "KAZI" : "JOB"}: $gigName',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                      Text('${widget.state.isSwahili ? "MPOKEAJI" : "RECIPIENT"}: $custodian',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.primaryBlue)),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.base),

                // Store Keeper PIN
                Text(s.pinLabelStoreKeeper, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: storeKeeperPinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '••••', counterText: ''),
                ),
                const SizedBox(height: AppSpacing.md),

                // Custodian PIN
                Text(s.pinLabelRecipient(custodian), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: custodianPinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '••••', counterText: ''),
                ),

                if (errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(errorMessage!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 11, fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(s.btnCancel)),
            ElevatedButton.icon(
              onPressed: () {
                if (storeKeeperPinCtrl.text != '1234' || custodianPinCtrl.text != '1234') {
                  setDlgState(() => errorMessage = s.pinInvalidMsg);
                  return;
                }
                Navigator.pop(context);
                onConfirmed();
              },
              icon: const Icon(Icons.verified, size: 16),
              label: Text(s.btnConfirmDispatch),
            ),
          ],
        ),
      ),
    );
  }
}
