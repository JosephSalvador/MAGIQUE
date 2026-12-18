import 'package:flutter/material.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/magique_ui.dart';

/// Dedicated Venue Configuration Screen (`Ukumbi, Kaunta & QR Moja`):
/// 1. Top Card: ONE Universal Venue QR Code (works across all tables, rooms & bar counter).
/// 2. Clean 2-Way Table Switcher (`Meza & Vyumba` | `Kaunta & Jiko`) — ONLY ONE `MagiqueDataTable`
///    shown at a time with its own matching Right-Panel CTA button. Zero inline forms!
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

  String? get _buId =>
      widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId;

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final buId = _buId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // SEPARATED TABLE SWITCHER + SINGLE MATCHING CTA BUTTON (QR features hidden for now)
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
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

        // 3. DEDICATED SINGLE DATA TABLE (NEVER TWO FORMS SIDE-BY-SIDE)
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
                  final preview =
                      z.tables.take(6).map((t) => t.label).join(', ');
                  final extra = z.tables.length > 6
                      ? ' (+${z.tables.length - 6})'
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
