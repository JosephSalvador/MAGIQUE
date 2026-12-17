import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';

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
  int _activeMode = 0; // 0: Quick Scan, 1: By Event, 2: Single Return
  String? _assetId;
  int _qtyReturned = 1;
  bool _isDamaged = false;
  final TextEditingController _damageNotesController = TextEditingController();

  final List<String> _rapidScanLog = [];
  String? _selectedGigForBulkReturn;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuantity != null && widget.initialQuantity! > 0) {
      _qtyReturned = widget.initialQuantity!;
    }

    final activeGigs = _getActiveGigs();
    if (activeGigs.isNotEmpty) {
      _selectedGigForBulkReturn = activeGigs.first;
    }

    HardwareScannerService.instance.registerListener('return_checkin_tab', (scannedBarcode) {
      if (!mounted) return;
      _handleBarcodeScan(scannedBarcode);
    });
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('return_checkin_tab');
    _damageNotesController.dispose();
    super.dispose();
  }

  List<String> _getActiveGigs() {
    return widget.state.assetCheckoutHistory
        .where((h) => h.returnedAt == null && h.projectName != null && h.projectName!.isNotEmpty)
        .map((h) => h.projectName!)
        .toSet()
        .toList();
  }

  void _handleBarcodeScan(String barcode) {
    final sw = widget.state.isSwahili;
    final matched = widget.state.lookupAssetByScan(barcode);
    if (matched == null) {
      _showFeedback(sw ? 'Haikupatikana: $barcode' : 'Not found: $barcode', isError: true);
      return;
    }

    if (_activeMode == 0) {
      final success = widget.state.checkInAsset(
        assetId: matched.displayTag,
        quantityReturned: 1,
        isDamaged: _isDamaged,
        damageNotes: _isDamaged
            ? (_damageNotesController.text.trim().isNotEmpty
                ? _damageNotesController.text.trim()
                : (sw ? 'Kimeharibika' : 'Damaged'))
            : null,
      );

      setState(() {
        final timeStr = TimeOfDay.now().format(context);
        if (success) {
          final statusTag = sw ? (_isDamaged ? 'IMEHARIBIKA' : 'SAWA') : (_isDamaged ? 'DAMAGED' : 'OK');
          _rapidScanLog.insert(
            0,
            '$timeStr · [${matched.displayTag}] ${matched.name} ($statusTag)',
          );
          _showFeedback(
            sw ? 'Imerudi: ${matched.name}' : 'Returned: ${matched.name}',
            isSuccess: true,
          );
        } else {
          _showFeedback(
            sw ? 'Tayari ipo stoo: ${matched.name}' : 'Already in store: ${matched.name}',
            isError: true,
          );
        }
      });
    } else {
      setState(() {
        _assetId = matched.id;
        if (matched.trackingType == AssetTrackingType.serialized) {
          _qtyReturned = 1;
        }
      });
      _showFeedback('${matched.name} (${matched.displayTag})');
    }
  }

  void _showFeedback(String message, {bool isSuccess = false, bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? AppColors.dangerRed
            : (isSuccess ? AppColors.successGreen : AppColors.primaryBlue),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final sw = widget.state.isSwahili;
    final activeItems = widget.state.assets
        .where((a) =>
            a.status == 'On Location (Gig)' ||
            a.status == 'In Use' ||
            a.status == 'Personal Custody' ||
            a.status == 'Inter-Company Loan')
        .toList();

    if (_assetId == null && widget.initialAssetShortTag != null) {
      final match = activeItems.where((a) => a.displayTag == widget.initialAssetShortTag).firstOrNull;
      if (match != null) {
        _assetId = match.id;
      }
    }

    final activeGigs = _getActiveGigs();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Mode Selector Bar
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
                final expandTabs = constraints.maxWidth >= 600;
                final tabs = [
                  _buildModeTab(
                    0,
                    sw ? 'Skani Haraka' : 'Quick Scan',
                    Icons.qr_code_scanner_rounded,
                    AppColors.tealAccent,
                    expanded: expandTabs,
                  ),
                  _buildModeTab(
                    1,
                    sw ? 'Kwa Tukio (${activeGigs.length})' : 'By Event (${activeGigs.length})',
                    Icons.all_inbox_rounded,
                    AppColors.primaryBlue,
                    expanded: expandTabs,
                  ),
                  _buildModeTab(
                    2,
                    sw ? 'Kifaa Kimoja' : 'Single Return',
                    Icons.assignment_turned_in_rounded,
                    AppColors.successGreen,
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

        ResponsiveGrid(
          desktopColumns: 2,
          tabletColumns: 1,
          mobileColumns: 1,
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.lg,
          children: [
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.radiusLg,
                side: const BorderSide(color: AppColors.borderLight),
              ),
              child: Padding(
                padding: AppSpacing.paddingXl,
                child: _activeMode == 0
                    ? _buildRapidIngestView(s, sw)
                    : (_activeMode == 1
                        ? _buildBulkGigReturnView(s, sw, activeGigs)
                        : _buildSingleReturnView(s, sw, activeItems)),
              ),
            ),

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
                            _activeMode == 0
                                ? (sw ? 'Yaliyorudi' : 'Returned Log')
                                : s.outOfStoreTitle,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        MagiqueStatusBadge.trafficLight(
                          status: _activeMode == 0
                              ? '${_rapidScanLog.length}'
                              : (sw ? '${activeItems.length} Nje' : '${activeItems.length} Out'),
                          tone: _activeMode == 0
                              ? TrafficLightTone.green
                              : (activeItems.isEmpty ? TrafficLightTone.green : TrafficLightTone.amber),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.base),

                    if (_activeMode == 0) ...[
                      if (_rapidScanLog.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: Column(
                              children: [
                                const Icon(Icons.barcode_reader, size: 34, color: AppColors.textMuted),
                                const SizedBox(height: 8),
                                Text(
                                  sw ? 'Skani stika kurejesha' : 'Scan asset to return',
                                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _rapidScanLog.length.clamp(0, 8),
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final log = _rapidScanLog[idx];
                            final isDamaged = log.contains('DAMAGED') || log.contains('IMEHARIBIKA');
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  Icon(
                                    isDamaged ? Icons.warning_rounded : Icons.check_circle_rounded,
                                    color: isDamaged ? AppColors.dangerRed : AppColors.successGreen,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(log, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                    ] else ...[
                      if (activeItems.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.successGreenBg,
                            borderRadius: AppRadius.radiusMd,
                            border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.3)),
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.check_circle_outline_rounded, size: 32, color: AppColors.successGreen),
                              const SizedBox(height: 10),
                              Text(
                                s.allItemsAccounted,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.successGreen),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 48,
                                child: OutlinedButton.icon(
                                  onPressed: () => widget.state.syncAllLiveDataFromApi(),
                                  icon: const Icon(Icons.sync_rounded, size: 15),
                                  label: Text(s.refreshLabel),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final item in activeItems.take(7)) ...[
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
                                        '${item.assignedTo ?? (sw ? 'Kwenye Kazi' : 'At Event')} · ${item.currentProjectName ?? _localizedOutStatus(item.normalizedStatus, s)}',
                                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  height: 48,
                                  child: TextButton(
                                    onPressed: () {
                                      setState(() {
                                        _assetId = item.id;
                                        _activeMode = 2;
                                      });
                                    },
                                    child: Text(s.btnSelectThis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _localizedOutStatus(String normalized, AppStrings s) {
    final lower = normalized.trim().toLowerCase();
    if (lower == 'personal custody' || lower == 'with staff') return s.statusWithStaff;
    if (lower == 'on location (gig)' || lower == 'in use' || lower == 'at event') return s.statusAtEvent;
    if (lower == 'workshop repair' || lower == 'maintenance' || lower == 'damaged' || lower == 'in repair') {
      return s.statusInRepair;
    }
    if (lower == 'available' || lower == 'in store') return s.statusInStore;
    return normalized;
  }

  Widget _buildModeTab(int modeIndex, String label, IconData icon, Color color, {bool expanded = true}) {
    final isSelected = _activeMode == modeIndex;
    final tabContent = InkWell(
      onTap: () => setState(() => _activeMode = modeIndex),
      borderRadius: AppRadius.radiusLg,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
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
            Icon(icon, size: 17, color: isSelected ? color : AppColors.textMuted),
            const SizedBox(width: 8),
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
            ),
          ],
        ),
      ),
    );
    return expanded ? Expanded(child: tabContent) : tabContent;
  }

  Widget _buildRapidIngestView(AppStrings s, bool sw) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: AppSpacing.paddingSm,
              decoration: BoxDecoration(color: AppColors.tealTint, borderRadius: AppRadius.radiusMd),
              child: const Icon(Icons.qr_code_scanner_rounded, color: AppColors.tealAccent, size: 22),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                s.quickReturnLabel,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.base),

        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.tealAccent.withValues(alpha: 0.05),
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.tealAccent.withValues(alpha: 0.35), width: 1.5),
          ),
          child: Column(
            children: [
              const Icon(Icons.barcode_reader, size: 42, color: AppColors.tealAccent),
              const SizedBox(height: AppSpacing.sm),
              Text(
                sw ? 'Kiskani Tayari' : 'Scanner Ready',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: 300,
                child: TextField(
                  decoration: InputDecoration(
                    hintText: sw ? 'Andika stika (MQ-)...' : 'Type tag (MQ-)...',
                    prefixIcon: const Icon(Icons.keyboard_alt_outlined, size: 18),
                    isDense: true,
                  ),
                  onSubmitted: (val) {
                    if (val.trim().isNotEmpty) _handleBarcodeScan(val.trim());
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.base),

        Material(
          color: _isDamaged ? AppColors.dangerRedBg : AppColors.subtleSurface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusMd,
            side: BorderSide(
              color: _isDamaged ? AppColors.dangerRed.withValues(alpha: 0.4) : AppColors.borderLight,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            title: Text(
              s.switchDamaged,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _isDamaged ? AppColors.dangerRed : AppColors.textPrimary,
              ),
            ),
            value: _isDamaged,
            activeColor: AppColors.dangerRed,
            onChanged: (val) => setState(() => _isDamaged = val),
          ),
        ),
      ],
    );
  }

  Widget _buildBulkGigReturnView(AppStrings s, bool sw, List<String> activeGigs) {
    final selectedGig = _selectedGigForBulkReturn;
    final gigItems = selectedGig != null
        ? widget.state.assetCheckoutHistory.where((h) => h.projectName == selectedGig && h.returnedAt == null).toList()
        : <AssetCheckoutRecord>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: AppSpacing.paddingSm,
              decoration: BoxDecoration(color: AppColors.primaryBlueTint, borderRadius: AppRadius.radiusMd),
              child: const Icon(Icons.all_inbox_rounded, color: AppColors.primaryBlue, size: 22),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                sw ? 'Rudisha Zote' : 'Bulk Return',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.base),

        if (activeGigs.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 30),
            child: Center(
              child: Text(
                s.allItemsAccounted,
                style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600),
              ),
            ),
          )
        else ...[
          DropdownButtonFormField<String>(
            value: _selectedGigForBulkReturn ?? activeGigs.first,
            decoration: InputDecoration(labelText: s.fieldJobName),
            items: activeGigs.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
            onChanged: (val) => setState(() => _selectedGigForBulkReturn = val),
          ),
          const SizedBox(height: AppSpacing.md),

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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(selectedGig ?? '', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    Text('${gigItems.length}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primaryBlue)),
                  ],
                ),
                const SizedBox(height: 8),
                for (final g in gigItems)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        AssetTagBadge(tag: g.shortTag, fontSize: 10.5),
                        const SizedBox(width: 8),
                        Expanded(child: Text(g.assetName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                        Text('${g.quantity}x', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.base),

          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: gigItems.isEmpty
                  ? null
                  : () {
                      final count = widget.state.bulkCheckInGig(_selectedGigForBulkReturn!);
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(sw ? 'Vimerudi: $count' : 'Returned: $count'),
                          backgroundColor: AppColors.successGreen,
                        ),
                      );
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.successGreen,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: Text(
                sw ? 'Pokea Zote (${gigItems.length})' : 'Return All (${gigItems.length})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSingleReturnView(AppStrings s, bool sw, List<AssetItem> activeItems) {
    final selectedId = _assetId ?? (activeItems.isNotEmpty ? activeItems.first.id : null);
    final selectedAsset = activeItems.where((a) => a.id == selectedId).firstOrNull;
    final maxReturn = selectedAsset != null
        ? (selectedAsset.totalQuantity - selectedAsset.computedAvailableQuantity).clamp(1, 999)
        : 99;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.assignment_turned_in_rounded, color: AppColors.primaryBlue, size: 22),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(s.returnTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.base),

        Text(s.fieldSelectReturnAsset, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpacing.xxs),
        DropdownButtonFormField<String>(
          value: selectedId,
          isExpanded: true,
          items: activeItems.map((a) {
            final assignedStr = a.assignedTo ?? (sw ? 'Kwenye Kazi' : 'At Event');
            return DropdownMenuItem(
              value: a.id,
              child: Text(
                '${a.displayTag} · ${a.name} (${s.custodianPrefix(assignedStr)})',
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _assetId = val;
                _qtyReturned = 1;
              });
            }
          },
        ),
        const SizedBox(height: AppSpacing.md),

        MagiqueQuickStepper(
          label: s.fieldQtyReturned,
          value: _qtyReturned.clamp(1, maxReturn),
          min: 1,
          max: maxReturn,
          onChanged: (v) => setState(() => _qtyReturned = v),
        ),
        const SizedBox(height: AppSpacing.base),

        Material(
          color: _isDamaged ? AppColors.dangerRedBg : AppColors.subtleSurface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusMd,
            side: BorderSide(
              color: _isDamaged ? AppColors.dangerRed.withValues(alpha: 0.4) : AppColors.borderLight,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            title: Text(
              s.switchDamaged,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _isDamaged ? AppColors.dangerRed : AppColors.textPrimary,
              ),
            ),
            value: _isDamaged,
            activeColor: AppColors.dangerRed,
            onChanged: (val) => setState(() => _isDamaged = val),
          ),
        ),

        if (_isDamaged) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(s.fieldDamageNotes, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpacing.xxs),
          TextField(
            controller: _damageNotesController,
            maxLines: 2,
            decoration: InputDecoration(hintText: s.hintDamageNotes),
          ),
        ],
        const SizedBox(height: AppSpacing.base),

        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            onPressed: activeItems.isEmpty
                ? null
                : () {
                    if (selectedId == null) return;
                    final assetObj = widget.state.assets.firstWhere((a) => a.id == selectedId, orElse: () => activeItems.first);
                    final success = widget.state.checkInAsset(
                      assetId: selectedId,
                      quantityReturned: _qtyReturned,
                      isDamaged: _isDamaged,
                      damageNotes: _damageNotesController.text.trim().isNotEmpty
                          ? _damageNotesController.text.trim()
                          : null,
                    );

                    if (success) {
                      setState(() {
                        _assetId = null;
                        _qtyReturned = 1;
                        _damageNotesController.clear();
                        _isDamaged = false;
                      });
                      _showFeedback(sw ? 'Imerudi: ${assetObj.name}' : 'Returned: ${assetObj.name}', isSuccess: true);
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: _isDamaged ? AppColors.dangerRed : AppColors.successGreen,
              foregroundColor: Colors.white,
            ),
            icon: Icon(_isDamaged ? Icons.build_circle_outlined : Icons.check_circle_outline_rounded, size: 18),
            label: Text(
              _isDamaged ? s.btnRouteToRepair : s.btnCompleteCleanReturn,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}
