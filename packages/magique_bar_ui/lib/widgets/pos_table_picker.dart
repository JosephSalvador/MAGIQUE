import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'bar_visual_floor_map.dart';
import 'quick_table.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';

/// Live Visual Floor Map & Walk-In / Multi-Tab Table Selector.
class PosTablePicker {
  static Future<void> show(
    BuildContext context, {
    required List<VenueZoneModel> zones,
    required String? selectedTableId,
    String? selectedActiveOrderId,
    required bool isSwahili,
    bool canManageTables = false,
    Future<void> Function()? onRefresh,
    void Function(String message, {bool isError})? onNotify,
    required void Function(String? tableId, String label, String paymentMode) onSelected,
    void Function(String? tableId, String label, String paymentMode, ActiveTabSummaryModel? activeTab)? onTabSelected,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BarClassic.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (ctx, scrollCtrl) => _LiveFloorMapSheet(
          zones: zones,
          selectedTableId: selectedTableId,
          selectedActiveOrderId: selectedActiveOrderId,
          isSwahili: isSwahili,
          canManageTables: canManageTables,
          scrollController: scrollCtrl,
          onRefresh: onRefresh,
          onNotify: onNotify,
          onPicked: (tableId, label, mode, tab) {
            onSelected(tableId, label, mode);
            onTabSelected?.call(tableId, label, mode, tab);
            Navigator.pop(ctx);
          },
        ),
      ),
    );
  }
}

class _LiveFloorMapSheet extends StatefulWidget {
  final List<VenueZoneModel> zones;
  final String? selectedTableId;
  final String? selectedActiveOrderId;
  final bool isSwahili;
  final bool canManageTables;
  final ScrollController scrollController;
  final Future<void> Function()? onRefresh;
  final void Function(String message, {bool isError})? onNotify;
  final void Function(String? tableId, String label, String paymentMode, ActiveTabSummaryModel? tab) onPicked;

  const _LiveFloorMapSheet({
    required this.zones,
    required this.selectedTableId,
    required this.selectedActiveOrderId,
    required this.isSwahili,
    required this.canManageTables,
    required this.scrollController,
    required this.onRefresh,
    required this.onNotify,
    required this.onPicked,
  });

  @override
  State<_LiveFloorMapSheet> createState() => _LiveFloorMapSheetState();
}

class _LiveFloorMapSheetState extends State<_LiveFloorMapSheet> {
  final Map<String, int> _limits = {};
  final _walkInTagCtrl = TextEditingController();
  bool _busy = false;
  String _statusFilter = 'all'; // 'all' | 'free' | 'active'

  @override
  void dispose() {
    _walkInTagCtrl.dispose();
    super.dispose();
  }

  String _elapsedLabel(DateTime? since) {
    if (since == null) return '';
    final mins = DateTime.now().toUtc().difference(since.toUtc()).inMinutes;
    if (mins < 1) return 'now';
    if (mins < 60) return '${mins}m';
    final hrs = mins ~/ 60;
    return '${hrs}h ${mins % 60}m';
  }

  Future<void> _markClean(VenueTableModel table) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ApiService.clearBarTableStatus(tableId: table.id, action: 'MarkClean');
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      await widget.onRefresh?.call();
      widget.onNotify?.call(
        widget.isSwahili ? '${table.label} iko safi' : '${table.label} clean',
      );
      if (mounted) Navigator.pop(context);
    } else {
      widget.onNotify?.call(
        res['error']?.toString() ?? (widget.isSwahili ? 'Imeshindwa' : 'Update failed'),
        isError: true,
      );
    }
  }

  Future<void> _acknowledgeCalls(VenueTableModel table) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ApiService.clearBarTableStatus(tableId: table.id, action: 'AcknowledgeCalls');
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      await widget.onRefresh?.call();
      widget.onNotify?.call(
        widget.isSwahili ? '${table.label} imepokelewa' : '${table.label} received',
      );
    }
  }

  Future<void> _addOneTable(VenueZoneModel zone) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ApiService.addSingleBarTable(venueZoneId: zone.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      await widget.onRefresh?.call();
      widget.onNotify?.call(widget.isSwahili ? 'Meza imeongezwa' : 'Table added');
      if (mounted) Navigator.pop(context);
    } else {
      widget.onNotify?.call(
        res['error']?.toString() ?? (widget.isSwahili ? 'Imeshindwa kuongeza' : 'Add failed'),
        isError: true,
      );
    }
  }

  Future<void> _renameTable(VenueTableModel table) async {
    final sw = widget.isSwahili;
    final s = BarClassic.strings(sw);
    final ctrl = TextEditingController(text: table.label);
    final nextLabel = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BarClassic.surface,
        title: Text(sw ? 'Badili Jina' : 'Rename Table', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: sw ? 'Jina' : 'Name',
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          SizedBox(height: 48, child: TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancelLabel))),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
              child: Text(s.saveLabel),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (nextLabel == null || nextLabel.isEmpty || nextLabel == table.label) return;
    final res = await ApiService.updateBarTable(tableId: table.id, label: nextLabel);
    if (!mounted) return;
    if (res['success'] == true) {
      await widget.onRefresh?.call();
      widget.onNotify?.call(sw ? 'Imebadilishwa' : 'Renamed');
      if (mounted) Navigator.pop(context);
    } else {
      widget.onNotify?.call(
        res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Rename failed'),
        isError: true,
      );
    }
  }

  Future<void> _moveTabFlow(VenueTableModel fromTable, ActiveTabSummaryModel tab) async {
    final sw = widget.isSwahili;
    final s = BarClassic.strings(sw);
    final allTables = widget.zones
        .where((z) => !z.isTableFree)
        .expand((z) => z.tables.map((t) => (zone: z, table: t)))
        .where((e) => e.table.id != fromTable.id)
        .toList();

    final target = await showDialog<({String? tableId, String label})>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BarClassic.surface,
        title: Text(
          sw ? 'Hamisha (${tab.tabLabel})' : 'Move (${tab.tabLabel})',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 360,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.directions_walk_rounded, size: 16),
                label: Text(sw ? 'Kaunta' : 'Walk-In'),
                onPressed: () => Navigator.pop(ctx, (tableId: null, label: tab.tabLabel)),
              ),
              for (final item in allTables)
                ActionChip(
                  avatar: const Icon(Icons.table_restaurant_rounded, size: 16),
                  label: Text(item.table.label),
                  onPressed: () => Navigator.pop(ctx, (tableId: item.table.id, label: '${item.table.label} · ${tab.tabLabel}')),
                ),
            ],
          ),
        ),
        actions: [
          SizedBox(height: 48, child: TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancelLabel))),
        ],
      ),
    );

    if (target == null) return;
    setState(() => _busy = true);
    final res = await ApiService.moveBarOrderTable(
      orderId: tab.orderId,
      targetVenueTableId: target.tableId,
      targetTabLabel: target.label,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      await widget.onRefresh?.call();
      widget.onNotify?.call(sw ? 'Imehamishwa' : 'Tab moved');
      if (mounted) Navigator.pop(context);
    } else {
      widget.onNotify?.call(
        res['error']?.toString() ?? (sw ? 'Imeshindwa kuhamisha' : 'Move failed'),
        isError: true,
      );
    }
  }

  Future<void> _onTableTapped(VenueZoneModel zone, VenueTableModel table) async {
    if (_busy) return;
    final sw = widget.isSwahili;

    // Atomic server-side table claim so two waiters cannot grab the same table simultaneously
    if ((ApiService.hasActiveSession || ApiService.usingLocalBarWorkspace)) {
      setState(() => _busy = true);
      final claim = await ApiService.claimBarTable(table.id);
      if (!mounted) return;
      setState(() => _busy = false);
      if (claim['success'] != true) {
        widget.onNotify?.call(
          claim['error']?.toString() ??
              (sw
                  ? 'Meza ${table.label} inahudumiwa na mhudumu mwingine.'
                  : 'Table ${table.label} is currently held by another waiter.'),
          isError: true,
        );
        await widget.onRefresh?.call();
        return;
      }
    }

    if (table.activeTabs.isEmpty) {
      widget.onPicked(table.id, table.label, zone.paymentMode, null);
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BarClassic.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${table.label} · ${zone.name}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            for (final tab in table.activeTabs)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TrafficLightTone.amber.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: TrafficLightTone.amber.foreground.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          Navigator.pop(ctx);
                          widget.onPicked(table.id, tab.tabLabel, zone.paymentMode, tab);
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${tab.tabLabel} · ${shortOrder(tab.orderNumber)}',
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: BarClassic.ink),
                            ),
                            Text(
                              '${BarClassic.tzs(tab.balanceDueTzs)} · ${_elapsedLabel(tab.updatedAt ?? tab.createdAt)}',
                              style: TextStyle(fontSize: 12, color: TrafficLightTone.amber.foreground, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: sw ? 'Hamisha' : 'Move',
                      onPressed: () {
                        Navigator.pop(ctx);
                        _moveTabFlow(table, tab);
                      },
                      icon: const Icon(Icons.drive_file_move_outline, size: 22, color: BarClassic.ink),
                    ),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          widget.onPicked(table.id, tab.tabLabel, zone.paymentMode, tab);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: Text(sw ? 'Ongeza' : 'Add'),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  final tabLabel = '${table.label} #${table.activeTabs.length + 1}';
                  widget.onPicked(table.id, tabLabel, zone.paymentMode, null);
                },
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                label: Text(sw ? '+ Bili Mpya' : '+ New Tab'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final trackedZones = widget.zones.where((z) => !z.isTableFree).toList();
    final alertTables = widget.zones
        .expand((z) => z.tables)
        .where((t) => t.waiterCallRequested || t.billRequested)
        .toList();

    return ScrollConfiguration(
      behavior: const MaterialScrollBehavior().copyWith(dragDevices: const {
        PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus, PointerDeviceKind.invertedStylus,
      }),
      child: Scrollbar(
      controller: widget.scrollController,
      thumbVisibility: true,
      child: ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        Center(
          child: Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(color: BarClassic.border, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.map_rounded, size: 22, color: AppColors.primaryBlue),
                const SizedBox(width: 8),
                Text(
                  sw ? 'Chagua Meza' : 'Floor Map',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: BarClassic.ink),
                ),
              ],
            ),
            Text(
              '🟢 ${sw ? 'Wazi' : 'Free'}  🟠 ${sw ? 'Inatumika' : 'Active'}  🟠 ${sw ? 'Safisha' : 'Clean'}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: BarClassic.muted),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 1. WALK-IN / COUNTER
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: widget.selectedTableId == null ? AppColors.primaryBlueTint : BarClassic.subtleSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: widget.selectedTableId == null ? AppColors.primaryBlue : BarClassic.border,
              width: widget.selectedTableId == null ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.directions_walk_rounded, size: 18, color: AppColors.primaryBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      sw ? 'Kaunta / Walk-In' : 'Walk-In Counter',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: BarClassic.ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _walkInTagCtrl,
                      decoration: InputDecoration(
                        hintText: sw ? 'Jina (hiari)' : 'Guest tag (optional)',
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final tag = _walkInTagCtrl.text.trim();
                        widget.onPicked(
                          null,
                          tag.isEmpty ? (sw ? 'Kaunta' : 'Walk-In') : tag,
                          'OpenTab',
                          null,
                        );
                      },
                      icon: const Icon(Icons.flash_on_rounded, size: 17),
                      label: Text(sw ? 'Tumia Kaunta' : 'Use Walk-In'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // 2. SERVICE PINGS (Amber alert chips)
        if (alertTables.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: alertTables.map((t) {
              final msg = t.billRequested
                  ? (sw ? '${t.label}: Bili' : '${t.label}: Bill')
                  : (sw ? '${t.label}: Anaita' : '${t.label}: Call');
              return ActionChip(
                backgroundColor: TrafficLightTone.amber.background,
                side: BorderSide(color: TrafficLightTone.amber.foreground),
                avatar: Icon(
                  t.billRequested ? Icons.receipt_long_rounded : Icons.notifications_active_rounded,
                  size: 16,
                  color: TrafficLightTone.amber.foreground,
                ),
                label: Text(
                  msg,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: TrafficLightTone.amber.foreground),
                ),
                onPressed: () => _acknowledgeCalls(t),
              );
            }).toList(),
          ),
        ],

        // 2.5 STATUS FILTER STRIP
        if (trackedZones.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final f in [
                ('all', sw ? 'Zote' : 'All'),
                ('free', sw ? 'Wazi' : 'Free'),
                ('active', sw ? 'Zinatumika' : 'Active'),
              ])
                ChoiceChip(
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  selected: _statusFilter == f.$1,
                  selectedColor: AppColors.primaryBlue,
                  label: Text(
                    f.$2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _statusFilter == f.$1 ? Colors.white : BarClassic.ink,
                    ),
                  ),
                  onSelected: (_) => setState(() {
                    _statusFilter = f.$1;
                  }),
                ),
            ],
          ),
        ],

        // 3. TABLE-TRACKED ZONES
        if (trackedZones.isEmpty) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: BarClassic.subtleSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: BarClassic.border),
            ),
            child: Text(
              sw ? 'Hakuna meza bado' : 'No tables yet',
              style: const TextStyle(fontSize: 13, color: BarClassic.muted, fontWeight: FontWeight.w600),
            ),
          ),
        ] else
          for (final zone in trackedZones) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        zone.name,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: BarClassic.ink),
                      ),
                      const SizedBox(width: 8),
                      MagiqueStatusBadge.trafficLight(
                        status: zone.isPayFirst
                            ? (sw ? 'Lipa Kwanza' : 'Pay First')
                            : (sw ? 'Bili ya Meza' : 'Open Tab'),
                        tone: zone.isPayFirst ? TrafficLightTone.amber : TrafficLightTone.green,
                      ),
                    ],
                  ),
                ),
                if (widget.canManageTables)
                  TextButton.icon(
                    onPressed: _busy ? null : () => _addOneTable(zone),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(sw ? '+ Meza' : '+ Table', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            QuickTable(
              key: ValueKey(zone.id),
              zone: zone,
              sw: sw,
              start: 0,
              showPagination: false,
              page: (_) {},
              open: (t) => _onTableTapped(zone, t),
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (ctx) {
                final sorted = List<VenueTableModel>.from(zone.tables)
                  ..sort((a, b) => compareVenueTableLabels(a.label, b.label));
                final filtered = sorted.where((t) {
                  final active = t.activeTabs.isNotEmpty ||
                      t.floorStatus == 'Occupied' ||
                      t.isCurrentlyLocked ||
                      t.waiterCallRequested ||
                      t.billRequested;
                  if (_statusFilter == 'free') return !active && t.floorStatus != 'NeedsClearing';
                  if (_statusFilter == 'active') return active;
                  return true;
                }).toList();
                final pageItems = filtered.take(_limits[zone.id] ?? 120).toList();
                if (pageItems.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      sw ? 'Hakuna meza kwenye kichujio hiki.' : 'No tables in this filter.',
                      style: const TextStyle(fontSize: 12, color: BarClassic.muted),
                    ),
                  );
                }
                return LayoutBuilder(
                  builder: (ctx, box) {
                    final cols = box.maxWidth >= 720
                        ? 5
                        : (box.maxWidth >= 520 ? 4 : (box.maxWidth >= 340 ? 3 : 2));
                    return Column(children: [GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        mainAxisExtent: 108,
                      ),
                      itemCount: pageItems.length,
                      itemBuilder: (ctx, i) {
                        final t = pageItems[i];
                        final isSelected = widget.selectedTableId == t.id;
                        final hasAlert = t.waiterCallRequested || t.billRequested;
                        final needsClean = t.floorStatus == 'NeedsClearing' && t.activeTabs.isEmpty;
                        final locked = t.isCurrentlyLocked && t.activeTabs.isEmpty;
                        final occupied = t.activeTabs.isNotEmpty || t.floorStatus == 'Occupied' || locked;

                        final TrafficLightTone tone = (needsClean || hasAlert || occupied)
                            ? TrafficLightTone.amber
                            : TrafficLightTone.green;

                        return InkWell(
                          onTap: () => _onTableTapped(zone, t),
                          onLongPress: widget.canManageTables ? () => _renameTable(t) : null,
                          borderRadius: BorderRadius.circular(11),
                          child: Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: tone.background,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: isSelected ? BarClassic.ink : tone.foreground,
                                width: isSelected ? 2.2 : 1.2,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        t.label,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: BarClassic.ink),
                                      ),
                                    ),
                                    if (widget.canManageTables)
                                      InkWell(
                                        onTap: () => _renameTable(t),
                                        child: const Icon(Icons.edit_outlined, size: 14, color: BarClassic.muted),
                                      ),
                                  ],
                                ),
                                if (hasAlert)
                                  Text(
                                    t.billRequested ? (sw ? '🧾 BILI' : '🧾 BILL') : (sw ? '🔔 ANAITA' : '🔔 CALL'),
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: tone.foreground),
                                  )
                                else if (locked)
                                  Text(
                                    '🔒 ${t.lockedByName ?? (sw ? 'Inahudumiwa' : 'In use')}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: tone.foreground),
                                  )
                                else if (needsClean)
                                  InkWell(
                                    onTap: () => _markClean(t),
                                    child: Container(
                                      constraints: const BoxConstraints(minHeight: 34),
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: TrafficLightTone.amber.foreground,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        sw ? 'Safisha' : 'Mark Clean',
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white),
                                      ),
                                    ),
                                  )
                                else if (occupied)
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if ((t.activeTabs.firstOrNull?.waiterName ?? '').isNotEmpty)
                                        Text(
                                          t.activeTabs.firstOrNull!.waiterName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: tone.foreground),
                                        ),
                                      Text(
                                        BarClassic.tzs(t.activeTabTotalTzs),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: tone.foreground),
                                      ),
                                      Text(
                                        '${t.activeTabs.length} · ${_elapsedLabel(t.lastOrderAtUtc ?? t.seatedAtUtc)}',
                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: BarClassic.muted),
                                      ),
                                    ],
                                  )
                                else
                                  Text(
                                    sw ? '✓ Wazi · ${t.capacity}' : 'Free · ${t.capacity}',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: tone.foreground),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    if (pageItems.length < filtered.length)
                      TextButton(onPressed: () => setState(() => _limits[zone.id] = pageItems.length + 120),
                        child: Text(sw ? 'Onyesha zaidi' : 'Show more')),
                    ]);
                  },
                );
              },
            ),
          ],
      ],
    )));
  }
}
