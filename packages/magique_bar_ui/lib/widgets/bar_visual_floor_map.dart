import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';
import 'pos_vertical_scroll.dart';

/// Compares table labels in natural numeric order (e.g. T-1, T-2, ..., T-10).
int compareVenueTableLabels(String a, String b) {
  final pa = _splitLabel(a);
  final pb = _splitLabel(b);
  final prefixCmp = pa.$1.compareTo(pb.$1);
  if (prefixCmp != 0) return prefixCmp;
  final numCmp = pa.$2.compareTo(pb.$2);
  if (numCmp != 0) return numCmp;
  return a.toUpperCase().compareTo(b.toUpperCase());
}

(String, int) _splitLabel(String raw) {
  final s = raw.trim().toUpperCase();
  int i = s.length - 1;
  while (i >= 0 && s.codeUnitAt(i) >= 48 && s.codeUnitAt(i) <= 57) {
    i--;
  }
  if (i < s.length - 1) {
    final parsed = int.tryParse(s.substring(i + 1));
    if (parsed != null) {
      return (s.substring(0, i + 1), parsed);
    }
  }
  return (s, 0x7fffffff);
}

/// High-efficiency Responsive Venue Tables Grid & Bar Counter Workspace:
/// - Uniform adaptive grid (zero ragged Wrap margins) with 1-tap Standard / Compact density toggle
/// - Natural numeric table ordering (T-01..T-09..T-10)
/// - Instant live table search / jump-by-number + status filters (All / Taken / Free / Mine)
/// - Crisp color-coded status stripes (Vacant, Occupied, Reserved, Needs Service)
/// - Dedicated Bar Counter rail (vertical on wide screens, slim banner on mobile)
class BarVisualFloorMap extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool darkMode;
  final Map<String, String> localReservations; // tableId -> "19:30 · Juma"
  final void Function(VenueTableModel table, VenueZoneModel zone) onSelectTable;
  final VoidCallback onSelectBarCounter;
  final VoidCallback? onNewQuickOrder;
  final void Function(VenueTableModel table)? onToggleReserve;
  final String? currentUserName;
  final bool showBarCounter;
  final bool bartenderCounterOnly;

  const BarVisualFloorMap({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    this.darkMode = false,
    this.localReservations = const {},
    required this.onSelectTable,
    required this.onSelectBarCounter,
    this.onNewQuickOrder,
    this.onToggleReserve,
    this.currentUserName,
    this.showBarCounter = true,
    this.bartenderCounterOnly = false,
  });

  @override
  State<BarVisualFloorMap> createState() => _BarVisualFloorMapState();
}

class _BarVisualFloorMapState extends State<BarVisualFloorMap> {
  static const int _pageSize = 60;
  int _page = 0;
  String? _selectedZoneId;
  String _tableFilter = 'all'; // 'all' | 'taken' | 'free' | 'mine'
  bool _compactMode = false;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _isTableTaken(VenueTableModel t) =>
      t.hasOpenTab || t.floorStatus == 'Occupied' || t.isCurrentlyLocked;

  bool _isMyTable(VenueTableModel t) {
    final me = (widget.currentUserName ?? '').trim().toLowerCase();
    if (me.isEmpty) return false;
    if (t.activeTabs.any((tab) => tab.waiterName.trim().toLowerCase() == me)) return true;
    if (t.isCurrentlyLocked && (t.lockedByName ?? '').trim().toLowerCase() == me) return true;
    return false;
  }

  bool _matchesQuery(VenueTableModel t, String q) {
    if (q.isEmpty) return true;
    final lower = q.toLowerCase();
    if (t.label.toLowerCase().contains(lower)) return true;
    final numOnly = int.tryParse(lower);
    if (numOnly != null) {
      final parsed = _splitLabel(t.label).$2;
      if (parsed == numOnly) return true;
    }
    if (t.activeTabs.any((tab) =>
        tab.waiterName.toLowerCase().contains(lower) ||
        tab.tabLabel.toLowerCase().contains(lower))) {
      return true;
    }
    if ((t.lockedByName ?? '').toLowerCase().contains(lower)) return true;
    return false;
  }

  void _jumpToTable(VenueZoneModel zone, List<VenueTableModel> allSorted) {
    final raw = _searchCtrl.text.trim();
    if (raw.isEmpty) return;
    final numOnly = int.tryParse(raw);
    VenueTableModel? exact;
    if (numOnly != null) {
      exact = allSorted.where((t) => _splitLabel(t.label).$2 == numOnly).firstOrNull;
    }
    exact ??= allSorted.where((t) => t.label.toLowerCase() == raw.toLowerCase()).firstOrNull;
    exact ??= allSorted.where((t) => _matchesQuery(t, raw)).firstOrNull;
    if (exact != null) {
      widget.onSelectTable(exact, zone);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final isDark = widget.darkMode;
    final zones = widget.snapshot.zones;
    final activeZone = _selectedZoneId == null
        ? (zones.isNotEmpty ? zones.first : null)
        : (zones.where((z) => z.id == _selectedZoneId).firstOrNull ??
            (zones.isNotEmpty ? zones.first : null));

    final allZoneTables = List<VenueTableModel>.from(
      activeZone?.tables ?? const <VenueTableModel>[],
    )..sort((a, b) => compareVenueTableLabels(a.label, b.label));

    final takenCount = allZoneTables.where(_isTableTaken).length;
    final freeCount = allZoneTables.length - takenCount;
    final myCount = allZoneTables.where(_isMyTable).length;

    final visibleTables = allZoneTables.where((t) {
      if (_tableFilter == 'taken' && !_isTableTaken(t)) return false;
      if (_tableFilter == 'free' && _isTableTaken(t)) return false;
      if (_tableFilter == 'mine' && !_isMyTable(t)) return false;
      return _matchesQuery(t, _searchQuery);
    }).toList();

    final pageCount = (visibleTables.length + _pageSize - 1) ~/ _pageSize;
    final page = pageCount == 0 ? 0 : _page.clamp(0, pageCount - 1);
    final pagedTables = visibleTables.skip(page * _pageSize).take(_pageSize).toList();

    final activeWaiters = widget.snapshot.activeOrders
        .map((o) => o.waiterName.trim())
        .where((w) => w.isNotEmpty)
        .toSet()
        .length;

    final barCounterOrders = widget.snapshot.activeOrders
        .where((o) =>
            o.status != 'Voided' &&
            o.paymentStatus != 'Paid' &&
            (o.venueTableId == null || o.venueTableId!.isEmpty))
        .toList();

    final surfaceBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F8FC);
    final borderCol = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final inkCol = isDark ? Colors.white : const Color(0xFF0F172A);
    final mutedCol = isDark ? Colors.white60 : const Color(0xFF64748B);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: PosVerticalScroll(key: ValueKey(page), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top Header: Zone Title + Live Occupancy + Zone Tabs + Quick Order CTA
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        activeZone?.name ?? (sw ? 'Ukumbi Mkuu' : 'Main Hall'),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                          color: inkCol,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: takenCount > 0
                              ? AppColors.primaryBlue.withValues(alpha: isDark ? 0.25 : 0.12)
                              : (isDark ? const Color(0xFF1E293B) : Colors.white),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: takenCount > 0
                                ? AppColors.primaryBlue.withValues(alpha: 0.4)
                                : borderCol,
                          ),
                        ),
                        child: Text(
                          sw
                              ? '$takenCount/${allZoneTables.length} zinatumika'
                              : '$takenCount/${allZoneTables.length} active',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: takenCount > 0 ? AppColors.primaryBlue : mutedCol,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sw
                        ? 'Wahudumu ${activeWaiters == 0 ? 1 : activeWaiters} · Wazi $freeCount · Gusa meza kufungua oda'
                        : '${activeWaiters == 0 ? 1 : activeWaiters} active waiter(s) · $freeCount vacant · Tap any table to open',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: mutedCol),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (zones.length > 1)
                    for (final z in zones)
                      ChoiceChip(
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          '${z.name} (${z.tables.where(_isTableTaken).length}/${z.tables.length})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: activeZone?.id == z.id ? Colors.white : inkCol,
                          ),
                        ),
                        selected: activeZone?.id == z.id,
                        selectedColor: AppColors.primaryBlue,
                        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        side: BorderSide(
                          color: activeZone?.id == z.id ? AppColors.primaryBlue : borderCol,
                        ),
                        onSelected: (_) => setState(() {
                          _selectedZoneId = z.id;
                          _page = 0;
                        }),
                      ),
                  if (widget.onNewQuickOrder != null)
                    ElevatedButton.icon(
                      onPressed: widget.onNewQuickOrder,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                      label: Text(
                        sw ? 'Oda Mpya' : 'New Order',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                    ),
                ],
              ),
            ],
          ),

          // 2. Unified Control Bar: Search/Jump + Status Filter Chips + Density Toggle
          if (!widget.bartenderCounterOnly && activeZone != null && !activeZone.isTableFree) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (ctx, c) {
                final wideBar = c.maxWidth >= 680;
                final searchBox = SizedBox(
                  width: wideBar ? 250 : double.infinity,
                  height: 40,
                  child: TextField(
                    controller: _searchCtrl,
                    textInputAction: TextInputAction.go,
                    onChanged: (v) => setState(() {
                      _searchQuery = v.trim();
                      _page = 0;
                    }),
                    onSubmitted: (_) => _jumpToTable(activeZone, allZoneTables),
                    style: TextStyle(fontSize: 13, color: inkCol, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      hintText: sw ? 'Tafuta meza au mhudumu...' : 'Jump to table # or waiter...',
                      hintStyle: TextStyle(fontSize: 12.5, color: mutedCol),
                      prefixIcon: Icon(Icons.search_rounded, size: 18, color: mutedCol),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              padding: EdgeInsets.zero,
                              icon: Icon(Icons.close_rounded, size: 16, color: mutedCol),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _page = 0;
                                });
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: borderCol),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: borderCol),
                      ),
                    ),
                  ),
                );

                final filtersAndToggle = Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _filterPill(
                      id: 'all',
                      label: '${sw ? 'Zote' : 'All'} (${allZoneTables.length})',
                      isDark: isDark,
                      borderCol: borderCol,
                      inkCol: inkCol,
                    ),
                    _filterPill(
                      id: 'taken',
                      label: '${sw ? 'Zinatumika' : 'Active'} ($takenCount)',
                      activeBg: const Color(0xFF2563EB),
                      isDark: isDark,
                      borderCol: borderCol,
                      inkCol: inkCol,
                    ),
                    _filterPill(
                      id: 'free',
                      label: '${sw ? 'Wazi' : 'Free'} ($freeCount)',
                      activeBg: const Color(0xFF16A34A),
                      isDark: isDark,
                      borderCol: borderCol,
                      inkCol: inkCol,
                    ),
                    if ((widget.currentUserName ?? '').trim().isNotEmpty)
                      _filterPill(
                        id: 'mine',
                        label: '${sw ? 'Zangu' : 'Mine'} ($myCount)',
                        activeBg: const Color(0xFFD97706),
                        isDark: isDark,
                        borderCol: borderCol,
                        inkCol: inkCol,
                      ),
                    const SizedBox(width: 4),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 8)),
                      ),
                      segments: [
                        ButtonSegment(
                          value: false,
                          icon: const Icon(Icons.grid_view_rounded, size: 15),
                          label: Text(sw ? 'Kadi' : 'Cards', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: const Icon(Icons.apps_rounded, size: 15),
                          label: Text(sw ? 'Fupi' : 'Compact', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                      ],
                      selected: {_compactMode},
                      onSelectionChanged: (sel) => setState(() {
                        _compactMode = sel.first;
                      }),
                    ),
                  ],
                );

                if (wideBar) {
                  return Row(
                    children: [
                      searchBox,
                      const SizedBox(width: 12),
                      Expanded(child: Align(alignment: Alignment.centerRight, child: filtersAndToggle)),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchBox,
                    const SizedBox(height: 8),
                    filtersAndToggle,
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            // Slim Legend Strip
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                _legendDot(const Color(0xFF22C55E), sw ? 'Wazi' : 'Vacant'),
                _legendDot(const Color(0xFF2563EB), sw ? 'Inatumika' : 'Occupied'),
                _legendDot(const Color(0xFFEAB308), sw ? 'Imeshikwa' : 'Reserved'),
                _legendDot(const Color(0xFFEF4444), sw ? 'Huduma / Bili' : 'Needs Service'),
              ],
            ),
          ],

          const SizedBox(height: 14),

          // 3. Main Venue Tables Uniform Responsive Grid + Optional Bar Counter Rail
          LayoutBuilder(
            builder: (ctx, box) {
              final isWide = box.maxWidth >= 760;
              final showSideRail = isWide && widget.showBarCounter && !widget.bartenderCounterOnly;
              final gridWidth = showSideRail ? (box.maxWidth - 132) : box.maxWidth;

              final int cols;
              final double cardHeight;
              final double gap;
              if (_compactMode) {
                cols = gridWidth >= 980
                    ? 8
                    : (gridWidth >= 740 ? 6 : (gridWidth >= 500 ? 5 : (gridWidth >= 340 ? 4 : 3)));
                cardHeight = 74;
                gap = 8;
              } else {
                cols = gridWidth >= 1040
                    ? 6
                    : (gridWidth >= 820 ? 5 : (gridWidth >= 580 ? 4 : (gridWidth >= 360 ? 3 : 2)));
                cardHeight = 100;
                gap = 10;
              }

              final tablesArea = visibleTables.isEmpty
                  ? Container(
                      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderCol),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.table_restaurant_outlined, size: 36, color: mutedCol),
                          const SizedBox(height: 8),
                          Text(
                            _searchQuery.isNotEmpty
                                ? (sw ? 'Hakuna meza inayolingana na "$_searchQuery".' : 'No table matches "$_searchQuery".')
                                : widget.snapshot.terminalPendingTableCount > 0
                                    ? (sw ? 'Meza ${widget.snapshot.terminalPendingTableCount} zinahamishiwa POS hii. POS za awali zikisawazisha zitaonekana moja kwa moja.'
                                        : '${widget.snapshot.terminalPendingTableCount} tables are being handed over. They appear automatically when the previous POS synchronizes.')
                                    : (sw ? 'Hakuna meza zinazopatikana kwenye kichujio hiki.' : 'No tables in this filter yet.'),
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedCol),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: 440, child: GridView.builder(
                          primary: false,
                          cacheExtent: 220,
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            crossAxisSpacing: gap,
                            mainAxisSpacing: gap,
                            mainAxisExtent: cardHeight,
                          ),
                          itemCount: pagedTables.length,
                          itemBuilder: (ctx, idx) {
                            final t = pagedTables[idx];
                            final reservedNote = widget.localReservations[t.id];
                            return _VenueTableCard(
                              table: t,
                              isSwahili: sw,
                              darkMode: isDark,
                              compact: _compactMode,
                              reservationLabel: reservedNote,
                              onTap: () {
                                if (activeZone != null) {
                                  widget.onSelectTable(t, activeZone);
                                }
                              },
                              onLongPress: widget.onToggleReserve != null
                                  ? () => widget.onToggleReserve!(t)
                                  : null,
                            );
                          },
                        )),
                        if (pageCount > 1) ...[
                          const SizedBox(height: 16),
                          Text('${page + 1} / $pageCount', textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                              onPressed: page == 0 ? null : () => setState(() => _page = page - 1),
                              icon: const Icon(Icons.chevron_left), label: Text(sw ? 'Rudi' : 'Prev'))),
                            const SizedBox(width: 12),
                            Expanded(child: FilledButton.icon(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                              onPressed: page >= pageCount - 1 ? null : () => setState(() => _page = page + 1),
                              icon: const Icon(Icons.chevron_right), label: Text(sw ? 'Endelea' : 'Next'))),
                          ]),
                        ],
                      ],
                    );

              final barStrip = _BarCounterRail(
                isSwahili: sw,
                darkMode: isDark,
                occupiedCount: barCounterOrders.length,
                totalBarTabsAmount: barCounterOrders.fold<double>(
                  0,
                  (acc, o) => acc + o.balanceDueTzs,
                ),
                horizontal: !isWide || widget.bartenderCounterOnly,
                onTap: widget.onSelectBarCounter,
              );

              if (widget.bartenderCounterOnly) {
                return barStrip;
              }
              if (!widget.showBarCounter) {
                return tablesArea;
              }
              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: tablesArea),
                    const SizedBox(width: 16),
                    barStrip,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  barStrip,
                  const SizedBox(height: 14),
                  tablesArea,
                ],
              );
            },
          ),
        ],
      )),
    );
  }

  Widget _filterPill({
    required String id,
    required String label,
    Color? activeBg,
    required bool isDark,
    required Color borderCol,
    required Color inkCol,
  }) {
    final selected = _tableFilter == id;
    final bg = selected
        ? (activeBg ?? AppColors.primaryBlue)
        : (isDark ? const Color(0xFF1E293B) : Colors.white);
    return ChoiceChip(
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      selected: selected,
      selectedColor: bg,
      backgroundColor: bg,
      side: BorderSide(color: selected ? bg : borderCol),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : inkCol,
        ),
      ),
      onSelected: (_) => setState(() {
        _tableFilter = id;
        _page = 0;
      }),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: widget.darkMode ? Colors.white70 : const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}

class _VenueTableCard extends StatelessWidget {
  final VenueTableModel table;
  final bool isSwahili;
  final bool darkMode;
  final bool compact;
  final String? reservationLabel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _VenueTableCard({
    required this.table,
    required this.isSwahili,
    required this.darkMode,
    required this.compact,
    this.reservationLabel,
    required this.onTap,
    this.onLongPress,
  });

  String _elapsedShort(DateTime? since) {
    if (since == null) return '';
    final mins = DateTime.now().toUtc().difference(since.toUtc()).inMinutes;
    if (mins < 1) return '1m';
    if (mins < 60) return '${mins}m';
    final hrs = mins ~/ 60;
    return '${hrs}h${mins % 60}m';
  }

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final needsService = table.waiterCallRequested || table.billRequested;
    final isOccupied = table.hasOpenTab || table.floorStatus == 'Occupied';
    final isLocked = !isOccupied && table.isCurrentlyLocked;
    final isReserved = !isOccupied &&
        !isLocked &&
        (table.floorStatus == 'Reserved' ||
            (reservationLabel != null && reservationLabel!.isNotEmpty));

    final Color accentColor;
    final Color tintBg;
    final String statusText;

    if (needsService) {
      accentColor = const Color(0xFFEF4444);
      tintBg = darkMode ? const Color(0xFF3F1519) : const Color(0xFFFEF2F2);
      statusText = table.billRequested
          ? (sw ? 'Anaomba Bili' : 'Bill Req')
          : (sw ? 'Anaita' : 'Waiter Call');
    } else if (isOccupied) {
      accentColor = const Color(0xFF2563EB);
      tintBg = darkMode ? const Color(0xFF172554) : const Color(0xFFEFF6FF);
      statusText = sw ? 'Inatumika' : 'Occupied';
    } else if (isLocked) {
      accentColor = const Color(0xFFD97706);
      tintBg = darkMode ? const Color(0xFF332611) : const Color(0xFFFFFBEB);
      statusText = table.lockedByName ?? (sw ? 'Imeshikwa' : 'In use');
    } else if (isReserved) {
      accentColor = const Color(0xFFEAB308);
      tintBg = darkMode ? const Color(0xFF332A10) : const Color(0xFFFEFCE8);
      statusText = reservationLabel ?? (sw ? 'Imeshikwa' : 'Reserved');
    } else {
      accentColor = const Color(0xFF22C55E);
      tintBg = darkMode ? const Color(0xFF1E293B) : Colors.white;
      statusText = sw ? 'Wazi' : 'Vacant';
    }

    final borderCol = (isOccupied || needsService || isReserved || isLocked)
        ? accentColor.withValues(alpha: darkMode ? 0.55 : 0.45)
        : (darkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0));
    final inkCol = darkMode ? Colors.white : const Color(0xFF0F172A);
    final mutedCol = darkMode ? Colors.white70 : const Color(0xFF64748B);
    final elapsed = _elapsedShort(table.lastOrderAtUtc ?? table.seatedAtUtc);
    final waiterName = table.activeTabs.isNotEmpty ? table.activeTabs.first.waiterName : '';

    return Material(
      color: tintBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol, width: needsService ? 1.8 : 1.1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4.5, color: accentColor),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      compact ? 8 : 10,
                      compact ? 6 : 8,
                      compact ? 6 : 9,
                      compact ? 6 : 8,
                    ),
                    child: compact
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      table.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.tabularStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w900,
                                        color: inkCol,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(color: accentColor, shape: BoxShape.circle),
                                  ),
                                ],
                              ),
                              if (isOccupied && table.activeTabTotalTzs > 0)
                                Text(
                                  BarClassic.tzs(table.activeTabTotalTzs),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.tabularStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: accentColor,
                                  ),
                                )
                              else
                                Text(
                                  statusText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: needsService ? accentColor : mutedCol,
                                  ),
                                ),
                              if (waiterName.isNotEmpty)
                                Text(
                                  waiterName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 10, color: mutedCol, fontWeight: FontWeight.w600),
                                )
                              else
                                Text(
                                  '${table.capacity} ${sw ? "viti" : "seats"}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 10, color: mutedCol),
                                ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Top Row: Table label + Capacity or Reserve button
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      table.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.tabularStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: inkCol,
                                      ),
                                    ),
                                  ),
                                  if (table.activeTabs.length > 1)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      margin: const EdgeInsets.only(right: 4),
                                      decoration: BoxDecoration(
                                        color: accentColor,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '${table.activeTabs.length}',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: darkMode
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.chair_alt_rounded, size: 11, color: mutedCol),
                                        const SizedBox(width: 2),
                                        Text(
                                          '${table.capacity}',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: mutedCol,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (onLongPress != null && !isOccupied) ...[
                                    const SizedBox(width: 3),
                                    InkWell(
                                      onTap: onLongPress,
                                      child: Icon(
                                        isReserved ? Icons.event_busy_rounded : Icons.schedule_rounded,
                                        size: 14,
                                        color: isReserved ? const Color(0xFFEAB308) : mutedCol,
                                      ),
                                    ),
                                  ],
                                ],
                              ),

                              // Middle: Active Bill Total or Service Ping
                              if (needsService)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: accentColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    table.billRequested
                                        ? (sw ? '🧾 BILI' : '🧾 BILL')
                                        : (sw ? '🔔 ANAITA' : '🔔 CALL'),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                              else if (isOccupied && table.activeTabTotalTzs > 0)
                                Text(
                                  BarClassic.tzs(table.activeTabTotalTzs),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.tabularStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: darkMode ? const Color(0xFF93C5FD) : AppColors.primaryBlue,
                                  ),
                                )
                              else
                                Text(
                                  statusText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: isReserved || isLocked
                                        ? accentColor
                                        : (darkMode ? const Color(0xFF86EFAC) : const Color(0xFF15803D)),
                                  ),
                                ),

                              // Bottom Row: Waiter / Lock + Elapsed time
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      waiterName.isNotEmpty
                                          ? '👤 $waiterName'
                                          : (isLocked
                                              ? '🔒 ${table.lockedByName ?? ''}'
                                              : (isOccupied ? statusText : (sw ? 'Tayari' : 'Ready'))),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: mutedCol,
                                      ),
                                    ),
                                  ),
                                  if (isOccupied && elapsed.isNotEmpty)
                                    Text(
                                      elapsed,
                                      style: AppTypography.tabularStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: mutedCol,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarCounterRail extends StatelessWidget {
  final bool isSwahili;
  final bool darkMode;
  final int occupiedCount;
  final double totalBarTabsAmount;
  final bool horizontal;
  final VoidCallback onTap;

  const _BarCounterRail({
    required this.isSwahili,
    required this.darkMode,
    required this.occupiedCount,
    required this.totalBarTabsAmount,
    required this.horizontal,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final accent = occupiedCount > 0 ? const Color(0xFF2563EB) : const Color(0xFF22C55E);
    final bg = darkMode ? const Color(0xFF1E293B) : Colors.white;
    final border = darkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final ink = darkMode ? Colors.white : const Color(0xFF0F172A);

    if (horizontal) {
      return Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(Icons.local_bar_rounded, color: accent, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sw ? 'Kaunta ya Baa (Walk-In)' : 'Bar Counter (Walk-In)',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: ink),
                      ),
                      Text(
                        occupiedCount > 0
                            ? '$occupiedCount ${sw ? "bili hai" : "open tab(s)"} · ${BarClassic.tzs(totalBarTabsAmount)}'
                            : (sw ? 'Fungua oda ya moja kwa moja' : 'Direct walk-in service'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: occupiedCount > 0 ? AppColors.primaryBlue : (darkMode ? Colors.white60 : const Color(0xFF64748B)),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 116,
          height: 280,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4.5, color: accent),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.local_bar_rounded, color: accent, size: 22),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          sw ? 'Kaunta' : 'Bar Counter',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: ink),
                        ),
                        const SizedBox(height: 8),
                        if (occupiedCount > 0) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$occupiedCount ${sw ? "bili" : "tabs"}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ),
                          if (totalBarTabsAmount > 0) ...[
                            const SizedBox(height: 6),
                            Text(
                              BarClassic.tzs(totalBarTabsAmount),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ],
                        ] else
                          Text(
                            'Walk-In',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: darkMode ? Colors.white60 : const Color(0xFF64748B),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
