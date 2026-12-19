import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/magique_ui.dart';
import '../guest/guest_qr_hub_screen.dart';
import '../utils/bar_qr_pdf_printer.dart';

/// Dedicated Venue Configuration Screen (`Ukumbi, Kaunta & QR Moja`):
/// 1. Top Card: ONE Universal Venue QR Code (works across all tables, rooms & bar counter).
/// 2. Clean 2-Way Table Switcher (`Meza & Vyumba` | `Kaunta & Jiko`) â€” ONLY ONE `MagiqueDataTable`
///    shown at a time with its own matching Right-Panel CTA button. Zero inline forms!
class BarVenueSetupTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const BarVenueSetupTab({
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
    required this.isSwahili,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<BarVenueSetupTab> createState() => _BarVenueSetupTabState();
}

class _BarVenueSetupTabState extends State<BarVenueSetupTab> {
  int _section = 0; // 0 = Meza & Vyumba (Zones/Tables), 1 = Kaunta & Jiko (Stations)
  Map<String, dynamic>? _guestCfg;
  bool _togglingQr = false;
  bool _addingTables = false;

  String? get _buId =>
      widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId;

  @override
  void initState() {
    super.initState();
    _loadGuestConfig();
  }

  Future<void> _loadGuestConfig() async {
    final buId = _buId;
    if (buId == null || buId.isEmpty) return;
    final json = await ApiService.fetchBarGuestConfig(buId);
    if (mounted && json != null) {
      setState(() => _guestCfg = json);
    }
  }

  Future<void> _toggleUniversalQrOrdering(bool enabled) async {
    final buId = _buId;
    if (buId == null || _togglingQr) return;
    setState(() => _togglingQr = true);
    final cfg = _guestCfg;
    final res = await ApiService.upsertBarGuestConfig(
      businessUnitId: buId,
      venueDisplayName: (cfg?['venueDisplayName'] ?? 'Magique Lounge').toString(),
      wifiSsid: (cfg?['wifiSsid'] ?? '').toString(),
      wifiPassword: (cfg?['wifiPassword'] ?? '').toString(),
      lipaNambaCode: (cfg?['lipaNambaCode'] ?? '').toString(),
      lipaNambaName: (cfg?['lipaNambaName'] ?? '').toString(),
      googleReviewUrl: (cfg?['googleReviewUrl'] ?? '').toString(),
      loyaltyTargetStamps: (cfg?['loyaltyTargetStamps'] as num?)?.toInt() ?? 9,
      loyaltyRewardTitle: (cfg?['loyaltyRewardTitle'] ?? 'Free Drink').toString(),
      allowGuestOrdering: enabled,
    );
    for (final z in widget.snapshot.zones) {
      await ApiService.updateBarZoneGuestOrdering(
        zoneId: z.id,
        allowGuestSelfOrder: enabled,
      );
    }
    await _loadGuestConfig();
    await widget.onRefresh();
    if (mounted) setState(() => _togglingQr = false);
    if (res['success'] == true) {
      widget.onNotify(widget.isSwahili
          ? (enabled
              ? 'Oda za QR zimewashwa kwa ukumbi mzima!'
              : 'QR sasa inaonyesha menyu pekee.')
          : (enabled
              ? 'Universal QR ordering enabled!'
              : 'Universal QR set to menu-only.'));
    }
  }

  Future<void> _addTablesToZone(VenueZoneModel zone) async {
    if (_addingTables || zone.isTableFree) return;
    final sw = widget.isSwahili;
    final countController = TextEditingController(text: '1');
    final count = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(sw ? 'Ongeza meza kwenye ${zone.name}' : 'Add tables to ${zone.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(sw
                ? '${zone.tables.length} zilizopo zitaendelea kubaki. Meza mpya zitaongezwa kwenye eneo hili.'
                : '${zone.tables.length} existing tables will stay as they are. New tables will be added to this zone.'),
            const SizedBox(height: 14),
            TextField(
              controller: countController,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
              decoration: InputDecoration(
                labelText: sw ? 'Meza ngapi za kuongeza?' : 'How many tables to add?',
                helperText: sw ? 'Weka 1 hadi 40' : 'Enter 1 to 10000',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(sw ? 'Ghairi' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(countController.text.trim());
              if (value != null && value >= 1 && value <= 10000) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: Text(sw ? 'Ongeza meza' : 'Add tables'),
          ),
        ],
      ),
    );
    countController.dispose();
    if (count == null || !mounted) return;

    final existingPrefix = zone.tables
        .map((table) => table.label.split('-').first.trim())
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');
    final fallbackPrefix = zone.name.toUpperCase().contains('VIP')
        ? 'VIP'
        : (zone.name.length >= 3 ? zone.name.substring(0, 3).toUpperCase() : 'TBL');
    setState(() => _addingTables = true);
    final result = await ApiService.addBarTables(
      venueZoneId: zone.id,
      count: count,
      prefix: existingPrefix.isEmpty ? fallbackPrefix : existingPrefix,
    );
    if (!mounted) return;
    setState(() => _addingTables = false);
    if (result['success'] != true) {
      widget.onNotify(
        (result['error'] ?? (sw ? 'Meza hazikuongezwa.' : 'Tables were not added.')).toString(),
        isError: true,
      );
      return;
    }
    await widget.onRefresh();
    if (!mounted) return;
    widget.onNotify(sw
        ? 'Meza $count zimeongezwa kwenye ${zone.name}.'
        : 'Added $count tables to ${zone.name}.');
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final buId = _buId;
    final cfg = _guestCfg;
    final qrOrderingOn = (cfg?['allowGuestOrdering'] == true) ||
        widget.snapshot.zones.any((z) => z.allowGuestSelfOrder);
    final qrToken = (cfg?['venueQrToken'] ?? '').toString();
    final qrUrl = qrToken.isEmpty
        ? ''
        : '${Uri.base.origin}/#/guest/$qrToken';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. ONE UNIVERSAL VENUE QR CARD
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Wrap(
            spacing: 16,
            runSpacing: 14,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlueTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.qr_code_2_rounded,
                        size: 28, color: AppColors.primaryBlue),
                  ),
                  const SizedBox(width: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sw
                              ? 'QR Code MOJA ya Menyu & Oda (${cfg?['venueDisplayName'] ?? "Ukumbi Mzima"})'
                              : 'ONE Universal Venue QR (${cfg?['venueDisplayName'] ?? "All Areas"})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          sw
                              ? 'Chapisha QR hii moja popote. Mteja akiscan anaona menyu na kuagiza moja kwa moja (kuchagua meza au chumba ni hiari yake).'
                              : 'Print this single QR anywhere. Guests scan once to view the menu and order directly (table/room selection is optional).',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        sw ? 'Ruhusu Oda za QR' : 'Allow QR Orders',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                      Switch.adaptive(
                        value: qrOrderingOn,
                        onChanged:
                            _togglingQr ? null : _toggleUniversalQrOrdering,
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: () => BarQrPdfPrinter.printTableQrPack(
                      snapshot: widget.snapshot,
                      isSwahili: sw,
                      universalOnly: true,
                      universalQrToken: qrToken,
                      venueTitle: cfg?['venueDisplayName']?.toString(),
                    ),
                    icon: const Icon(Icons.print_outlined, size: 16),
                    label: Text(sw ? 'Chapisha QR Moja' : 'Print Universal QR'),
                  ),
                  if (qrUrl.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: qrUrl));
                        widget.onNotify(sw
                            ? 'Link ya QR Moja imenakiliwa!'
                            : 'Universal QR link copied!');
                      },
                      icon: const Icon(Icons.link_rounded, size: 16),
                      label: Text(sw ? 'Nakili Link' : 'Copy Link'),
                    ),
                  if (qrToken.isNotEmpty)
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                GuestQrHubScreen(qrToken: qrToken),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.phone_iphone_rounded, size: 16),
                      label: Text(sw ? 'Angalia Menyu' : 'Preview Menu'),
                    ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 2. SEPARATED TABLE SWITCHER + SINGLE MATCHING CTA BUTTON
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
            if (buId != null)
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
                  final preview = z.tables.isEmpty
                      ? '—'
                      : z.tables.take(6).map((t) => t.label).join(', ');
                  final extra = z.tables.length > 6
                      ? ' (+${z.tables.length - 6})'
                      : '';
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$preview$extra',
                          style: TextStyle(
                              fontSize: 12,
                              color: z.tables.isEmpty
                                  ? AppColors.textMuted
                                  : AppColors.textSecondary)),
                      if (!z.isTableFree)
                        TextButton.icon(
                          onPressed: _addingTables
                              ? null
                              : () => _addTablesToZone(z),
                          icon: const Icon(Icons.add, size: 16),
                          label: Text(sw ? 'Ongeza meza' : 'Add tables'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 2),
                          ),
                        ),
                    ],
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
