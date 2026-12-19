import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_bar_ui/widgets/bar_setup_station_table_dialog.dart';
import 'package:magique_bar_ui/widgets/bar_visual_floor_map.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/magique_ui.dart';
import 'kitchen_portions_dialog.dart';

/// Dedicated Venue Configuration Screen (`Ukumbi & Kaunta`):
/// Clean 2-Way Table Switcher (`Meza & Vyumba` | `Kaunta & Jiko`) with full
/// Add Tables, Minimize/Reduce Tables, and Manage Individual Tables controls
/// for any existing venue zone.
class BarVenueSetupTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final bool canManageSetup;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const BarVenueSetupTab({
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
    required this.isSwahili,
    this.canManageSetup = false,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<BarVenueSetupTab> createState() => _BarVenueSetupTabState();
}

class _BarVenueSetupTabState extends State<BarVenueSetupTab> {
  int _section = 0; // 0 = Meza & Vyumba (Zones/Tables), 1 = Kaunta & Jiko (Stations)
  bool _mutatingTables = false;

  String? get _buId =>
      widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId;

  String _inferPrefix(VenueZoneModel zone) {
    final sorted = List<VenueTableModel>.from(zone.tables)
      ..sort((a, b) => compareVenueTableLabels(a.label, b.label));
    for (final t in sorted) {
      final part = t.label.split('-').first.trim();
      if (part.isNotEmpty) return part.toUpperCase();
    }
    if (zone.name.toUpperCase().contains('VIP')) return 'VIP';
    final letters = zone.name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (letters.isEmpty) return 'T';
    return letters.substring(0, letters.length >= 3 ? 3 : letters.length).toUpperCase();
  }

  Future<void> _showAddTablesDialog(VenueZoneModel zone) async {
    if (_mutatingTables || zone.isTableFree) return;
    final spec = await showDialog<({int count, String prefix, int capacity})>(
      context: context,
      builder: (_) => _AddTablesDialog(
        zone: zone,
        initialPrefix: _inferPrefix(zone),
        isSwahili: widget.isSwahili,
      ),
    );

    if (spec == null || !mounted) return;
    await _runAddTables(zone, spec.count, prefix: spec.prefix, capacity: spec.capacity);
  }

  Future<bool> _runAddTables(
    VenueZoneModel zone,
    int count, {
    String? prefix,
    int capacity = 4,
  }) async {
    final sw = widget.isSwahili;
    setState(() => _mutatingTables = true);
    final res = await ApiService.addBarTables(
      venueZoneId: zone.id,
      count: count,
      prefix: prefix ?? _inferPrefix(zone),
      capacity: capacity,
    );
    if (!mounted) return false;
    setState(() => _mutatingTables = false);
    if (res['success'] != true) {
      widget.onNotify(
        res['error']?.toString() ?? (sw ? 'Imeshindwa kuongeza meza.' : 'Failed to add tables.'),
        isError: true,
      );
      return false;
    }
    await widget.onRefresh();
    if (!mounted) return true;
    widget.onNotify(
      sw ? 'Meza $count zimeongezwa kwenye ${zone.name}.' : 'Added $count table(s) to ${zone.name}.',
    );
    return true;
  }

  Future<void> _showMinimizeTablesDialog(VenueZoneModel zone) async {
    if (_mutatingTables || zone.isTableFree || zone.tables.isEmpty) return;
    final sw = widget.isSwahili;
    final idleTables = List<VenueTableModel>.from(
      zone.tables.where((t) => !t.hasOpenTab),
    )..sort((a, b) => compareVenueTableLabels(b.label, a.label)); // Highest numbered first

    if (idleTables.isEmpty) {
      widget.onNotify(
        sw
            ? 'Meza zote kwenye ${zone.name} zina bili hai. Funga bili kwanza kabla ya kupunguza.'
            : 'All tables in ${zone.name} have active open tabs. Close their bills before minimizing.',
        isError: true,
      );
      return;
    }

    int removeCount = 1;
    final confirmed = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final previewTargets = idleTables.take(removeCount).map((t) => t.label).toList();
          final remaining = zone.tables.length - removeCount;
          return AlertDialog(
            title: Text(
              sw ? 'Punguza Meza · ${zone.name}' : 'Minimize Tables · ${zone.name}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    sw
                        ? 'Zilizopo: ${zone.tables.length} · Zinaweza kupunguzwa (wazi): ${idleTables.length}'
                        : 'Current: ${zone.tables.length} · Idle & removable: ${idleTables.length}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.outlined(
                        onPressed: removeCount > 1 ? () => setDlg(() => removeCount--) : null,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Column(
                          children: [
                            Text(
                              '-$removeCount',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                            Text(
                              sw ? 'Zitabaki $remaining' : '$remaining will remain',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton.outlined(
                        onPressed: removeCount < idleTables.length
                            ? () => setDlg(() => removeCount++)
                            : null,
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sw ? 'Meza zitakazoondolewa:' : 'Tables to be removed:',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          previewTargets.take(10).join(', ') +
                              (previewTargets.length > 10 ? ' (+${previewTargets.length - 10})' : ''),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF7F1D1D),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(sw ? 'Ghairi' : 'Cancel'),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, removeCount),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.remove_circle_outline_rounded, size: 17),
                label: Text(sw ? 'Punguza Meza $removeCount' : 'Minimize $removeCount Table(s)'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == null || !mounted) return;
    await _runReduceTables(zone, removeCount: confirmed);
  }

  Future<bool> _runReduceTables(
    VenueZoneModel zone, {
    int? removeCount,
    List<String>? tableIds,
  }) async {
    final sw = widget.isSwahili;
    setState(() => _mutatingTables = true);
    final res = await ApiService.reduceBarTables(
      venueZoneId: zone.id,
      removeCount: removeCount,
      tableIds: tableIds,
    );
    if (!mounted) return false;
    setState(() => _mutatingTables = false);
    if (res['success'] != true) {
      widget.onNotify(
        res['error']?.toString() ?? (sw ? 'Imeshindwa kupunguza meza.' : 'Failed to minimize tables.'),
        isError: true,
      );
      return false;
    }
    await widget.onRefresh();
    if (!mounted) return true;
    final removedCount = (res['data'] is Map && res['data']['removedCount'] != null)
        ? res['data']['removedCount']
        : (tableIds?.length ?? removeCount ?? 1);
    widget.onNotify(
      sw
          ? 'Meza $removedCount zimepunguzwa kutoka ${zone.name}.'
          : 'Minimized $removedCount table(s) from ${zone.name}.',
    );
    return true;
  }

  Future<void> _openManageZoneTablesPanel(VenueZoneModel initialZone) async {
    final sw = widget.isSwahili;
    final selectedIds = <String>{};
    bool panelBusy = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 560,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPanel) {
          final zone = widget.snapshot.zones
                  .where((z) => z.id == initialZone.id)
                  .firstOrNull ??
              initialZone;
          final sorted = List<VenueTableModel>.from(zone.tables)
            ..sort((a, b) => compareVenueTableLabels(a.label, b.label));
          final activeTabsCount = sorted.where((t) => t.hasOpenTab).length;
          final idleCount = sorted.length - activeTabsCount;
          selectedIds.removeWhere((id) => !sorted.any((t) => t.id == id && !t.hasOpenTab));

          Future<void> quickAdd(int n) async {
            if (panelBusy) return;
            setPanel(() => panelBusy = true);
            await _runAddTables(zone, n);
            if (ctx.mounted) setPanel(() => panelBusy = false);
          }

          Future<void> quickMinimize(int n) async {
            if (panelBusy) return;
            final toRemove = n > idleCount ? idleCount : n;
            if (toRemove < 1) return;
            setPanel(() => panelBusy = true);
            await _runReduceTables(zone, removeCount: toRemove);
            if (ctx.mounted) setPanel(() => panelBusy = false);
          }

          Future<void> removeSelected() async {
            if (panelBusy || selectedIds.isEmpty) return;
            setPanel(() => panelBusy = true);
            final ids = selectedIds.toList();
            final ok = await _runReduceTables(zone, tableIds: ids);
            if (ok) selectedIds.clear();
            if (ctx.mounted) setPanel(() => panelBusy = false);
          }

          Future<void> editTable(VenueTableModel t) async {
            final updated = await showDialog<({String label, int capacity})>(
              context: ctx,
              builder: (_) => _EditTableDialog(
                table: t,
                isSwahili: sw,
              ),
            );
            if (updated == null) return;
            setPanel(() => panelBusy = true);
            final res = await ApiService.updateBarTable(
              tableId: t.id,
              label: updated.label,
              capacity: updated.capacity,
            );
            if (res['success'] == true) {
              await widget.onRefresh();
              widget.onNotify(sw ? 'Meza imesasishwa.' : 'Table updated.');
            } else {
              widget.onNotify(
                res['error']?.toString() ?? (sw ? 'Imeshindwa kusasisha.' : 'Update failed.'),
                isError: true,
              );
            }
            if (ctx.mounted) setPanel(() => panelBusy = false);
          }

          return Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              automaticallyImplyLeading: false,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sw ? 'Simamia Meza · ${zone.name}' : 'Manage Tables · ${zone.name}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    sw
                        ? 'Jumla ${sorted.length} · Zina Bili $activeTabsCount · Wazi $idleCount'
                        : '${sorted.length} Total · $activeTabsCount Active · $idleCount Idle',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Quick Add & Minimize Bar
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sw ? 'Ongeza au Punguza Haraka' : 'Quick Resize Tables',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: panelBusy ? null : () => quickAdd(1),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('+1'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: panelBusy ? null : () => quickAdd(5),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('+5'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: panelBusy ? null : () async {
                              await _showAddTablesDialog(zone);
                              if (ctx.mounted) setPanel(() {});
                            },
                            icon: const Icon(Icons.tune_rounded, size: 15),
                            label: Text(sw ? 'Ongeza Maalum...' : 'Add Custom...'),
                            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                          ),
                          OutlinedButton.icon(
                            onPressed: (panelBusy || idleCount < 1) ? null : () => quickMinimize(1),
                            icon: const Icon(Icons.remove_rounded, size: 16),
                            label: const Text('-1'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: (panelBusy || idleCount < 1) ? null : () => quickMinimize(5),
                            icon: const Icon(Icons.remove_rounded, size: 16),
                            label: const Text('-5'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          if (selectedIds.isNotEmpty)
                            FilledButton.icon(
                              onPressed: panelBusy ? null : removeSelected,
                              icon: const Icon(Icons.delete_outline_rounded, size: 16),
                              label: Text(
                                sw ? 'Ondoa (${selectedIds.length})' : 'Remove (${selectedIds.length})',
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFDC2626),
                                foregroundColor: Colors.white,
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                if (panelBusy)
                  const LinearProgressIndicator(minHeight: 2),

                // Individual Tables List
                Expanded(
                  child: sorted.isEmpty
                      ? Center(
                          child: Text(
                            sw ? 'Hakuna meza kwenye eneo hili.' : 'No tables in this zone.',
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: sorted.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final t = sorted[idx];
                            final busy = t.hasOpenTab;
                            final checked = selectedIds.contains(t.id);
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: checked ? const Color(0xFFFEF2F2) : Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: checked
                                      ? const Color(0xFFFCA5A5)
                                      : AppColors.borderLight,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Checkbox(
                                    value: checked,
                                    onChanged: (busy || panelBusy)
                                        ? null
                                        : (v) => setPanel(() {
                                              if (v == true) {
                                                selectedIds.add(t.id);
                                              } else {
                                                selectedIds.remove(t.id);
                                              }
                                            }),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t.label,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          sw ? 'Viti ${t.capacity}' : '${t.capacity} seats',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  MagiqueStatusBadge.trafficLight(
                                    status: busy
                                        ? (sw ? 'Ina Bili' : 'Open Tab')
                                        : (sw ? 'Wazi' : 'Idle'),
                                    tone: busy
                                        ? TrafficLightTone.amber
                                        : TrafficLightTone.green,
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton(
                                    tooltip: sw ? 'Hariri' : 'Rename / Seats',
                                    onPressed: panelBusy ? null : () => editTable(t),
                                    icon: const Icon(Icons.edit_outlined, size: 18),
                                  ),
                                  IconButton(
                                    tooltip: busy
                                        ? (sw ? 'Funga bili kwanza' : 'Close open tab first')
                                        : (sw ? 'Ondoa meza' : 'Remove table'),
                                    onPressed: (busy || panelBusy)
                                        ? null
                                        : () async {
                                            setPanel(() => panelBusy = true);
                                            await _runReduceTables(zone, tableIds: [t.id]);
                                            if (ctx.mounted) setPanel(() => panelBusy = false);
                                          },
                                    icon: Icon(
                                      Icons.remove_circle_outline_rounded,
                                      size: 19,
                                      color: busy ? AppColors.textMuted : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final buId = _buId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // SEPARATED TABLE SWITCHER + SINGLE MATCHING CTA BUTTON
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (buId != null && widget.canManageSetup)
              OutlinedButton.icon(
                icon: const Icon(Icons.restaurant_menu),
                label: Text(sw ? 'Stock ya Jikoni' : 'Kitchen Portions'),
                onPressed: () => showDialog<void>(context: context, builder: (_) => KitchenPortionsDialog(
                  venue: buId, products: widget.snapshot.products, isSwahili: sw)),
              ),
            SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 0,
                  icon: const Icon(Icons.table_restaurant_outlined, size: 17),
                  label: Text(sw
                      ? 'Meza & Vyumba (${widget.snapshot.zones.length})'
                      : 'Tables & Rooms (${widget.snapshot.zones.length})'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: const Icon(Icons.storefront_outlined, size: 17),
                  label: Text(sw
                      ? 'Kaunta & Jiko (${widget.snapshot.stations.length})'
                      : 'Counters & Kitchen (${widget.snapshot.stations.length})'),
                ),
              ],
              selected: {_section},
              onSelectionChanged: (sel) => setState(() => _section = sel.first),
            ),
            if (buId != null && widget.canManageSetup)
              ElevatedButton.icon(
                onPressed: () => BarSetupStationTableDialog.show(
                  context: context,
                  businessUnitId: buId,
                  initialTab: _section == 0 ? 1 : 0,
                  lockTab: true,
                  isSwahili: sw,
                  onSuccess: widget.onRefresh,
                  onNotify: widget.onNotify,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  _section == 0
                      ? (sw ? '+ Ongeza Eneo / Meza' : '+ Add Zone & Tables')
                      : (sw ? '+ Ongeza Kaunta / Jiko' : '+ Add Counter / Kitchen'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),

        const SizedBox(height: 14),

        // DEDICATED SINGLE DATA TABLE
        if (_section == 0)
          MagiqueDataTable<VenueZoneModel>(
            items: widget.snapshot.zones,
            itemId: (z) => z.id,
            title: sw ? 'Maeneo, Meza & Vyumba' : 'Dining Areas, Tables & Rooms',
            isSwahili: sw,
            searchHint: sw ? 'Tafuta eneo au meza...' : 'Search zone or table...',
            searchMatcher: (z, q) =>
                z.name.toLowerCase().contains(q) ||
                z.tables.any((t) => t.label.toLowerCase().contains(q)),
            emptyTitle: sw ? 'Hakuna maeneo au meza bado' : 'No dining areas yet',
            emptySubtitle: sw
                ? 'Bonyeza "+ Ongeza Eneo / Meza" juu kulia kuunda meza au vyumba.'
                : 'Click "+ Add Zone & Tables" top right to create tables.',
            columns: [
              MagiqueTableColumn<VenueZoneModel>(
                id: 'zone',
                label: sw ? 'ENEO / UKUMBI' : 'AREA / ZONE',
                sortable: true,
                comparator: (a, b) => a.name.compareTo(b.name),
                cellBuilder: (_, z) => Text(z.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13)),
              ),
              MagiqueTableColumn<VenueZoneModel>(
                id: 'tables_count',
                label: sw ? 'IDADI YA MEZA' : 'TABLES',
                numeric: true,
                cellBuilder: (_, z) => Text(
                  z.isTableFree
                      ? (sw ? 'Kaunta / Walk-In' : 'Walk-In')
                      : '${z.tables.length}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
              MagiqueTableColumn<VenueZoneModel>(
                id: 'labels',
                label: sw ? 'NAMBA ZA MEZA / VYUMBA' : 'TABLE LABELS',
                cellBuilder: (_, z) {
                  if (z.tables.isEmpty) {
                    return const Text('—',
                        style: TextStyle(color: AppColors.textMuted));
                  }
                  final sorted = List<VenueTableModel>.from(z.tables)
                    ..sort((a, b) => compareVenueTableLabels(a.label, b.label));
                  final preview =
                      sorted.take(6).map((t) => t.label).join(', ');
                  final extra = sorted.length > 6
                      ? ' (+${sorted.length - 6})'
                      : '';
                  return Text('$preview$extra',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary));
                },
              ),
              MagiqueTableColumn<VenueZoneModel>(
                id: 'drink_counter',
                label: sw ? 'KAUNTA YA VINYWAJI' : 'DRINK COUNTER',
                cellBuilder: (_, z) {
                  final barStations = widget.snapshot.stations.where((s) {
                    final t = s.stationType.toLowerCase();
                    return !t.contains('kitchen') && !t.contains('chipsi') && !t.contains('shisha');
                  }).toList();
                  final currentId = (z.defaultBarStationId != null &&
                          barStations.any((s) => s.id == z.defaultBarStationId))
                      ? z.defaultBarStationId
                      : null;
                  if (!widget.canManageSetup || barStations.isEmpty) {
                    return Text(
                      z.defaultBarStationName ?? (sw ? 'Kiotomatiki' : 'Auto'),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    );
                  }
                  return DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      isDense: true,
                      value: currentId,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(sw ? 'Kiotomatiki (Bidhaa)' : 'Auto (Product)'),
                        ),
                        for (final st in barStations)
                          DropdownMenuItem<String?>(
                            value: st.id,
                            child: Text(st.name),
                          ),
                      ],
                      onChanged: (nextId) async {
                        final res = await ApiService.setBarZoneDefaultStation(z.id, nextId);
                        if (!mounted) return;
                        if (res['success'] == true) {
                          widget.onNotify(
                            sw ? 'Kaunta ya ${z.name} imehifadhiwa.' : '${z.name} counter updated.',
                          );
                          await widget.onRefresh();
                        } else {
                          widget.onNotify(
                            res['error']?.toString() ?? (sw ? 'Imeshindikana' : 'Update failed'),
                            isError: true,
                          );
                        }
                      },
                    ),
                  );
                },
              ),
              MagiqueTableColumn<VenueZoneModel>(
                id: 'pay_mode',
                label: sw ? 'MTINDO WA MALIPO' : 'BILLING STYLE',
                cellBuilder: (_, z) => MagiqueStatusBadge.trafficLight(
                  status: z.isPayFirst
                      ? (sw ? 'Lipa Kwanza' : 'Pay First')
                      : (sw ? 'Fungua Bili (OpenTab)' : 'Open Tab'),
                  tone: z.isPayFirst
                      ? TrafficLightTone.amber
                      : TrafficLightTone.green,
                ),
              ),
              MagiqueTableColumn<VenueZoneModel>(
                id: 'occupied',
                label: sw ? 'ZINAZOTUMIKA SASA' : 'ACTIVE NOW',
                cellBuilder: (_, z) {
                  final active =
                      z.tables.where((t) => t.hasOpenTab).length;
                  return Text(
                    '$active / ${z.tables.length}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: active > 0
                          ? AppColors.primaryBlue
                          : AppColors.textMuted,
                    ),
                  );
                },
              ),
              if (widget.canManageSetup)
                MagiqueTableColumn<VenueZoneModel>(
                  id: 'manage_tables',
                  label: sw ? 'ONGEZA / PUNGUZA' : 'ADD / MINIMIZE',
                  cellBuilder: (_, z) {
                    if (z.isTableFree) {
                      return Text(
                        sw ? 'Bila Meza' : 'Table-Free',
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      );
                    }
                    return Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _mutatingTables ? null : () => _showAddTablesDialog(z),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            foregroundColor: AppColors.primaryBlue,
                            side: const BorderSide(color: AppColors.primaryBlue),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 14),
                          label: Text(
                            sw ? 'Ongeza' : 'Add',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: (_mutatingTables || z.tables.isEmpty)
                              ? null
                              : () => _showMinimizeTablesDialog(z),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                          ),
                          icon: const Icon(Icons.remove_rounded, size: 14),
                          label: Text(
                            sw ? 'Punguza' : 'Minimize',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          tooltip: sw ? 'Simamia Meza Zote' : 'Manage All Tables',
                          visualDensity: VisualDensity.compact,
                          onPressed: _mutatingTables ? null : () => _openManageZoneTablesPanel(z),
                          icon: const Icon(Icons.tune_rounded, size: 18),
                        ),
                      ],
                    );
                  },
                ),
            ],
          )
        else
          MagiqueDataTable<BarStationModel>(
            items: widget.snapshot.stations,
            itemId: (s) => s.id,
            title: sw ? 'Kaunta za Vinywaji & Jiko' : 'Counters & Kitchen Stations',
            isSwahili: sw,
            searchHint: sw ? 'Tafuta kaunta au jiko...' : 'Search counter...',
            searchMatcher: (s, q) =>
                s.name.toLowerCase().contains(q) ||
                s.stationType.toLowerCase().contains(q),
            emptyTitle: sw ? 'Hakuna kaunta bado' : 'No counters yet',
            emptySubtitle: sw
                ? 'Bonyeza "+ Ongeza Kaunta / Jiko" juu kulia.'
                : 'Click "+ Add Counter / Kitchen" top right.',
            columns: [
              MagiqueTableColumn<BarStationModel>(
                id: 'name',
                label: sw ? 'JINA LA KAUNTA / JIKO' : 'STATION NAME',
                sortable: true,
                comparator: (a, b) => a.name.compareTo(b.name),
                cellBuilder: (_, st) => Text(st.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13)),
              ),
              MagiqueTableColumn<BarStationModel>(
                id: 'type',
                label: sw ? 'AINA' : 'TYPE',
                cellBuilder: (_, st) => Text(st.stationType,
                    style: const TextStyle(fontSize: 12.5)),
              ),
              MagiqueTableColumn<BarStationModel>(
                id: 'products',
                label: sw ? 'BIDHAA' : 'ITEMS',
                numeric: true,
                cellBuilder: (_, st) {
                  final count = widget.snapshot.products
                      .where((p) => p.defaultStationId == st.id)
                      .length;
                  return Text('$count',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13));
                },
              ),
              MagiqueTableColumn<BarStationModel>(
                id: 'stock_track',
                label: sw ? 'UFUATILIAJI WA STOO' : 'STOCK TRACKING',
                cellBuilder: (_, st) => MagiqueStatusBadge.trafficLight(
                  status: st.tracksStock
                      ? (sw ? 'Inafuatilia Stoo' : 'Tracked')
                      : (sw ? 'Huduma / Jiko' : 'Service Only'),
                  tone: st.tracksStock
                      ? TrafficLightTone.green
                      : TrafficLightTone.amber,
                ),
              ),
              MagiqueTableColumn<BarStationModel>(
                id: 'settlement',
                label: sw ? 'HESABU YA FEDHA' : 'SETTLEMENT',
                cellBuilder: (_, st) => Text(
                  st.isIndependentSettlement
                      ? (sw ? 'Inajitegemea' : 'Separate Cash')
                      : (sw ? ' Pamoja (Ukumbi)' : 'Shared House'),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _AddTablesDialog extends StatefulWidget {
  final VenueZoneModel zone;
  final String initialPrefix;
  final bool isSwahili;

  const _AddTablesDialog({
    required this.zone,
    required this.initialPrefix,
    required this.isSwahili,
  });

  @override
  State<_AddTablesDialog> createState() => _AddTablesDialogState();
}

class _AddTablesDialogState extends State<_AddTablesDialog> {
  late final TextEditingController _countCtrl;
  late final TextEditingController _prefixCtrl;
  late final TextEditingController _capCtrl;

  @override
  void initState() {
    super.initState();
    _countCtrl = TextEditingController(text: '2');
    _prefixCtrl = TextEditingController(text: widget.initialPrefix);
    _capCtrl = TextEditingController(text: '4');
  }

  @override
  void dispose() {
    _countCtrl.dispose();
    _prefixCtrl.dispose();
    _capCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final zone = widget.zone;
    return AlertDialog(
      title: Text(
        sw ? 'Ongeza Meza · ${zone.name}' : 'Add Tables · ${zone.name}',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              sw
                  ? 'Kuna meza ${zone.tables.length} sasa. Meza mpya zitaendelea na mpangilio wa namba za eneo hili.'
                  : 'Currently ${zone.tables.length} table(s). New tables will continue numbering cleanly in this zone.',
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _countCtrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ],
              decoration: InputDecoration(
                labelText: sw ? 'Idadi ya meza za kuongeza (1–10000)' : 'How many tables to add (1–10000)',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _prefixCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: sw ? 'Kiambishi (mf. T, VIP)' : 'Label Prefix (e.g. T, VIP)',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _capCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: InputDecoration(
                      labelText: sw ? 'Viti' : 'Seats',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(sw ? 'Ghairi' : 'Cancel'),
        ),
        FilledButton.icon(
          onPressed: () {
            final c = int.tryParse(_countCtrl.text.trim()) ?? 0;
            final cap = int.tryParse(_capCtrl.text.trim()) ?? 4;
            if (c >= 1 && c <= 10000) {
              Navigator.pop(context, (
                count: c,
                prefix: _prefixCtrl.text.trim(),
                capacity: cap > 0 ? cap : 4,
              ));
            }
          },
          icon: const Icon(Icons.add_rounded, size: 17),
          label: Text(sw ? 'Ongeza Meza' : 'Add Tables'),
        ),
      ],
    );
  }
}

class _EditTableDialog extends StatefulWidget {
  final VenueTableModel table;
  final bool isSwahili;

  const _EditTableDialog({
    required this.table,
    required this.isSwahili,
  });

  @override
  State<_EditTableDialog> createState() => _EditTableDialogState();
}

class _EditTableDialogState extends State<_EditTableDialog> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _capCtrl;

  @override
  void initState() {
    super.initState();
    _labelCtrl = TextEditingController(text: widget.table.label);
    _capCtrl = TextEditingController(text: '${widget.table.capacity}');
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _capCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final t = widget.table;
    return AlertDialog(
      title: Text(sw ? 'Hariri ${t.label}' : 'Edit ${t.label}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _labelCtrl,
            decoration: InputDecoration(
              labelText: sw ? 'Jina la Meza' : 'Table Label',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _capCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            decoration: InputDecoration(
              labelText: sw ? 'Idadi ya Viti' : 'Seat Capacity',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(sw ? 'Ghairi' : 'Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final lbl = _labelCtrl.text.trim();
            final cap = int.tryParse(_capCtrl.text.trim()) ?? t.capacity;
            if (lbl.isNotEmpty) {
              Navigator.pop(context, (label: lbl, capacity: cap > 0 ? cap : 4));
            }
          },
          child: Text(sw ? 'Hifadhi' : 'Save'),
        ),
      ],
    );
  }
}
