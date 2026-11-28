import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/hardware_scanner_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/common_widgets.dart';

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
  int _activeMode = 0; // 0: Rapid Scanner Ingest, 1: Bulk Return by Gig, 2: Single Inspection
  String? _assetId;
  final TextEditingController _qtyController = TextEditingController(text: '1');
  bool _isDamaged = false;
  final TextEditingController _damageNotesController = TextEditingController();

  // Rapid Scan Activity Log
  final List<String> _rapidScanLog = [];

  // Bulk Return Selected Gig
  String? _selectedGigForBulkReturn;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuantity != null) {
      _qtyController.text = widget.initialQuantity.toString();
    }

    // Default gig for bulk return
    final activeGigs = _getActiveGigs();
    if (activeGigs.isNotEmpty) {
      _selectedGigForBulkReturn = activeGigs.first;
    }

    // Zero-Click Hardware Barcode Gun Listener
    HardwareScannerService.instance.registerListener('return_checkin_tab', (scannedBarcode) {
      if (!mounted) return;
      _handleBarcodeScan(scannedBarcode);
    });
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('return_checkin_tab');
    _qtyController.dispose();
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
    final matched = widget.state.lookupAssetByScan(barcode);
    if (matched == null) {
      _showFeedback('Scanned tag "$barcode" not found in registry.', isError: true);
      return;
    }

    if (_activeMode == 0) {
      // Rapid Ingest Mode: Automatically checks in 1 unit instantly!
      final success = widget.state.checkInAsset(
        assetId: matched.displayTag,
        quantityReturned: 1,
        isDamaged: _isDamaged,
        damageNotes: _isDamaged ? (_damageNotesController.text.trim().isNotEmpty ? _damageNotesController.text.trim() : 'Flagged damaged during rapid unload') : null,
      );

      setState(() {
        final timeStr = TimeOfDay.now().format(context);
        if (success) {
          _rapidScanLog.insert(
            0,
            '$timeStr · [${matched.displayTag}] ${matched.name} checked into ${matched.storageLocationNote ?? "Warehouse"} (${_isDamaged ? "DAMAGED" : "INTACT"})',
          );
          _showFeedback('Rapid Check-In: "${matched.name}" restored to store inventory!', isSuccess: true);
        } else {
          _showFeedback('Failed to return "${matched.name}": Item may already be marked Available.', isError: true);
        }
      });
    } else {
      // Sets selected asset in the form
      setState(() {
        _assetId = matched.id;
        if (matched.trackingType == AssetTrackingType.serialized) {
          _qtyController.text = '1';
        }
      });
      _showFeedback('Selected "${matched.name} (${matched.displayTag})"');
    }
  }

  void _showFeedback(String message, {bool isSuccess = false, bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.dangerRed : (isSuccess ? AppColors.successGreen : AppColors.primaryBlue),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final activeItems = widget.state.assets.where((a) =>
        a.status == 'On Location (Gig)' || a.status == 'In Use' || a.status == 'Personal Custody' || a.status == 'Inter-Company Loan').toList();

    // Check if initial tag matches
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
                final expandTabs = constraints.maxWidth >= 760;
                final tabs = [
                  _buildModeTab(0, 'Rapid Laser Ingest (Truck Unload)', Icons.flash_on_rounded, AppColors.tealAccent, expanded: expandTabs),
                  _buildModeTab(1, 'Bulk Return by Gig / Project (${activeGigs.length})', Icons.all_inbox_rounded, AppColors.primaryBlue, expanded: expandTabs),
                  _buildModeTab(2, 'Single Item Inspection', Icons.search_rounded, AppColors.purpleAccent, expanded: expandTabs),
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

        // Main Content Area
        ResponsiveGrid(
          desktopColumns: 2,
          tabletColumns: 1,
          mobileColumns: 1,
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.lg,
          children: [
            // Left Card: Mode Action Gateway
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.radiusLg,
                side: const BorderSide(color: AppColors.borderLight),
              ),
              child: Padding(
                padding: AppSpacing.paddingXl,
                child: _activeMode == 0
                    ? _buildRapidIngestView(s)
                    : (_activeMode == 1 ? _buildBulkGigReturnView(s, activeGigs) : _buildSingleReturnView(s, activeItems)),
              ),
            ),

            // Right Card: In-Field Assets or Live Scan Log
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
                            _activeMode == 0 ? 'Live Check-In Activity Stream' : 'Currently Deployed in Field',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: AppColors.primaryBlueTint, borderRadius: AppRadius.radiusPill),
                          child: Text(
                            _activeMode == 0 ? '${_rapidScanLog.length} Ingested' : '${activeItems.length} in Custody',
                            style: const TextStyle(color: AppColors.primaryBlue, fontSize: 11, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      _activeMode == 0
                          ? 'Real-time ledger of items restored to store custody during this unload shift'
                          : 'Assets currently on gigs, in personal work custody, or on inter-company loans',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: AppSpacing.base),

                    if (_activeMode == 0) ...[
                      if (_rapidScanLog.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(Icons.barcode_reader, size: 36, color: AppColors.textMuted),
                                SizedBox(height: 8),
                                Text('Scan returned items with the barcode gun to watch this feed.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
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
                            final isDamaged = log.contains('DAMAGED');
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  Icon(isDamaged ? Icons.warning_rounded : Icons.check_circle_rounded, color: isDamaged ? AppColors.warningAmber : AppColors.successGreen, size: 16),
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
                                child: const Icon(Icons.check_circle_outline_rounded, size: 32, color: AppColors.successGreen),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                s.isSwahili ? 'Vifaa Vyote Vipo Ghalani' : '100% In-Store Custody',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                s.isSwahili
                                    ? 'Hakuna vifaa vilivyo nje kwa sasa. Vifaa vyote vya kampuni viko salama stoo.'
                                    : 'Zero assets currently deployed in the field. All company equipment is safely accounted for in warehouse storage.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 14),
                              OutlinedButton.icon(
                                onPressed: () {
                                  // Switch to dispatch view or refresh
                                  widget.state.syncAllLiveDataFromApi();
                                },
                                icon: const Icon(Icons.sync_rounded, size: 15),
                                label: Text(s.isSwahili ? 'Sasisha Hali ya Stoo' : 'Refresh Inventory Status'),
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
                                        '${item.assignedTo ?? "Field Job"} • ${item.currentProjectName ?? item.status}',
                                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _assetId = item.id;
                                      _activeMode = 2; // Switch to single inspection
                                    });
                                  },
                                  child: const Text('Inspect Return', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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

  Widget _buildModeTab(int modeIndex, String label, IconData icon, Color color, {bool expanded = true}) {
    final isSelected = _activeMode == modeIndex;
    final tabContent = InkWell(
      onTap: () => setState(() => _activeMode = modeIndex),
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
    return expanded ? Expanded(child: tabContent) : tabContent;
  }

  Widget _buildRapidIngestView(AppStrings s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: AppSpacing.paddingSm,
              decoration: BoxDecoration(color: AppColors.tealTint, borderRadius: AppRadius.radiusMd),
              child: const Icon(Icons.flash_on_rounded, color: AppColors.tealAccent, size: 24),
            ),
            const SizedBox(width: AppSpacing.md),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Rapid Shipment Inbound Scanner Radar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text('Every barcode gun beep instantly checks in 1 item unit into store inventory', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Big Scanner Ingest Target
        Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppColors.tealAccent.withValues(alpha: 0.05),
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.tealAccent.withValues(alpha: 0.35), width: 1.5),
          ),
          child: Column(
            children: [
              const Icon(Icons.barcode_reader, size: 48, color: AppColors.tealAccent),
              const SizedBox(height: AppSpacing.sm),
              const Text('Scanner Gun Ready & Listening', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.textPrimary)),
              const SizedBox(height: 4),
              const Text('Pull the trigger on incoming item tags to ingest immediately', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: 320,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Or enter tag manually & press Enter...',
                    prefixIcon: Icon(Icons.keyboard_alt_outlined, size: 18),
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
        const SizedBox(height: AppSpacing.lg),

        // Quick Ingest Condition Switch (Material ancestor prevents ListTile splash assertion)
        Material(
          color: AppColors.subtleSurface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusMd,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: AppSpacing.paddingMd,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Flag Incoming Items as Damaged', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              subtitle: const Text('Toggle ON if inspecting a drop/damage return from concert', style: TextStyle(fontSize: 11)),
              value: _isDamaged,
              activeColor: AppColors.warningAmber,
              onChanged: (val) => setState(() => _isDamaged = val),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBulkGigReturnView(AppStrings s, List<String> activeGigs) {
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
              child: const Icon(Icons.all_inbox_rounded, color: AppColors.primaryBlue, size: 24),
            ),
            const SizedBox(width: AppSpacing.md),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bulk Gig & Tour Equipment Check-In', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text('Check in all equipment checked out for an entire production gig with a single authorization', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        if (activeGigs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: Text('No active concert or gig dispatches currently in the field.', style: TextStyle(color: AppColors.textMuted))),
          )
        else ...[
          DropdownButtonFormField<String>(
            value: _selectedGigForBulkReturn ?? activeGigs.first,
            decoration: const InputDecoration(labelText: 'Select Returning Gig / Production Job'),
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
                    Text('DEPLOYED ITEMS FOR $selectedGig', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textMuted)),
                    Text('${gigItems.length} lines deployed', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryBlue)),
                  ],
                ),
                const SizedBox(height: 8),
                for (final g in gigItems) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Text('[${g.shortTag}]', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: AppColors.primaryBlue)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(g.assetName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                        Text('${g.quantity}x', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          ElevatedButton.icon(
            onPressed: gigItems.isEmpty
                ? null
                : () {
                    final count = widget.state.bulkCheckInGig(_selectedGigForBulkReturn!);
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Bulk Ingest Complete: Successfully returned $count items from "$_selectedGigForBulkReturn"!'),
                        backgroundColor: AppColors.successGreen,
                      ),
                    );
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.successGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            ),
            icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
            label: Text('Check-In All ${gigItems.length} Items Intact', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ],
    );
  }

  Widget _buildSingleReturnView(AppStrings s, List<AssetItem> activeItems) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.assignment_turned_in_rounded, color: AppColors.primaryBlue, size: 24),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                s.returnTitle,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(s.returnSubtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        const SizedBox(height: AppSpacing.lg),

        // Select Asset
        Text(s.fieldSelectReturnAsset, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpacing.xxs),
        DropdownButtonFormField<String>(
          value: _assetId ?? (activeItems.isNotEmpty ? activeItems.first.id : null),
          isExpanded: true,
          items: activeItems.map((a) {
            final assignedStr = a.assignedTo ?? (widget.state.isSwahili ? 'Kazi ya Nje' : 'Field Job');
            return DropdownMenuItem(
              value: a.id,
              child: Text(
                '${a.displayTag} · ${a.name} (${s.custodianPrefix(assignedStr)})',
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
        Text(s.fieldQtyReturned, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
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
          title: Text(s.switchDamaged, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          subtitle: Text(s.switchDamagedSubtitle, style: const TextStyle(fontSize: 11)),
          value: _isDamaged,
          onChanged: (val) => setState(() => _isDamaged = val),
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

        const SizedBox(height: AppSpacing.lg),

        ElevatedButton(
          onPressed: () {
            final assetId = _assetId ?? (activeItems.isNotEmpty ? activeItems.first.id : null);
            if (assetId == null) return;
            final qty = int.tryParse(_qtyController.text) ?? 1;
            final assetObj = widget.state.assets.firstWhere((a) => a.id == assetId, orElse: () => activeItems.first);

            final success = widget.state.checkInAsset(
              assetId: assetId,
              quantityReturned: qty,
              isDamaged: _isDamaged,
              damageNotes: _damageNotesController.text.trim().isNotEmpty ? _damageNotesController.text.trim() : null,
            );

            if (success) {
              setState(() {
                _assetId = null;
                _damageNotesController.clear();
                _isDamaged = false;
              });
              _showFeedback('Successfully checked in ${assetObj.name}!', isSuccess: true);
            }
          },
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
                _isDamaged ? s.btnRouteToRepair : s.btnCompleteCleanReturn,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
