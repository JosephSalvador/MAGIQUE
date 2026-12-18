import 'package:flutter/material.dart';
import 'quick_table.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';

/// Spatial Dining Area & Bar Floor Map inspired by leVeau:
/// - Clean airy white canvas with generous breathing room
/// - Table cards surrounded by half-circle Seat Arcs that light up by status:
///     * Green stripe + soft grey seats = Wazi
///     * Royal Blue stripe + lit blue seats = Inatumika (Occupied + elapsed min & bill)
///     * Amber stripe + lit amber seats = Imeshikwa (Reserved + time)
///     * Coral Red stripe = Inahitaji Huduma (QR call / bill requested)
/// - Tall vertical `Bar / Kaunta` strip on the right with bar-stool seat arcs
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
  String? _selectedZoneId;
  int _start = 0;
  String _tableFilter = 'all'; // 'all' | 'taken' | 'free' | 'mine'

  bool _isTableTaken(VenueTableModel t) =>
      t.hasOpenTab || t.floorStatus == 'Occupied' || t.isCurrentlyLocked;

  bool _isMyTable(VenueTableModel t) {
    final me = (widget.currentUserName ?? '').trim().toLowerCase();
    if (me.isEmpty) return false;
    if (t.activeTabs.any((tab) => tab.waiterName.trim().toLowerCase() == me)) return true;
    if (t.isCurrentlyLocked && (t.lockedByName ?? '').trim().toLowerCase() == me) return true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final zones = widget.snapshot.zones;
    final activeZone = _selectedZoneId == null
        ? (zones.isNotEmpty ? zones.first : null)
        : (zones.where((z) => z.id == _selectedZoneId).firstOrNull ??
            (zones.isNotEmpty ? zones.first : null));

    final allZoneTables = activeZone?.tables ?? const <VenueTableModel>[];
    final takenCount = allZoneTables.where(_isTableTaken).length;
    final freeCount = allZoneTables.length - takenCount;
    final myCount = allZoneTables.where(_isMyTable).length;

    final visibleTables = allZoneTables.where((t) {
      if (_tableFilter == 'taken') return _isTableTaken(t);
      if (_tableFilter == 'free') return !_isTableTaken(t);
      if (_tableFilter == 'mine') return _isMyTable(t);
      return true;
    }).toList();
    final offset = _start < visibleTables.length ? _start : 0;
    final occupiedCount = takenCount;
    final activeWaiters = widget.snapshot.activeOrders
        .map((o) => o.waiterName.trim())
        .where((w) => w.isNotEmpty)
        .toSet()
        .length;

    // Count active walk-in / bar-counter tabs (orders not tied to a table)
    final barCounterOrders = widget.snapshot.activeOrders
        .where((o) =>
            o.status != 'Voided' &&
            o.paymentStatus != 'Paid' &&
            (o.venueTableId == null || o.venueTableId!.isEmpty))
        .toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: widget.darkMode ? const Color(0xFF0F172A) : const Color(0xFFF6F8FC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: widget.darkMode ? const Color(0xFF1E293B) : const Color(0xFFE6ECF5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. leVeau Airy Top Header
          Wrap(
            spacing: 14,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sw ? 'Maeneo ya Ukumbi' : 'Dining Areas',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: widget.darkMode ? Colors.white60 : const Color(0xFF94A3B8),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        activeZone?.name ?? (sw ? 'Ukumbi Mkuu' : 'Main Hall'),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.4,
                          color: widget.darkMode ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        sw
                            ? 'Wahudumu ${activeWaiters == 0 ? 1 : activeWaiters} — Meza ${visibleTables.length} ($occupiedCount hai)'
                            : '${activeWaiters == 0 ? 1 : activeWaiters} waiters — ${visibleTables.length} tables ($occupiedCount active)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: widget.darkMode ? Colors.white60 : const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final z in zones)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(
                        '${z.name} (${z.tables.where((t) => t.hasOpenTab).length}/${z.tables.length})',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: activeZone?.id == z.id
                              ? Colors.white
                              : (widget.darkMode ? Colors.white : const Color(0xFF1E293B)),
                        ),
                      ),
                      selected: activeZone?.id == z.id,
                      selectedColor: AppColors.primaryBlue,
                      backgroundColor: widget.darkMode ? const Color(0xFF1E293B) : Colors.white,
                      side: BorderSide(
                        color: activeZone?.id == z.id
                            ? AppColors.primaryBlue
                            : const Color(0xFFE2E8F0),
                      ),
                      onSelected: (_) => setState(() { _selectedZoneId = z.id; _start = 0; }),
                    ),
                  if (widget.onNewQuickOrder != null)
                    ElevatedButton.icon(
                      onPressed: widget.onNewQuickOrder,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 2,
                        shadowColor: AppColors.primaryBlue.withValues(alpha: 0.35),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: Text(
                        sw ? 'Oda Mpya' : 'New Order',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Status Legend + Quick Table Filters (All / Taken / Free / Mine)
          if (!widget.bartenderCounterOnly) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(
                  selected: _tableFilter == 'all',
                  onSelected: (_) => setState(() { _tableFilter = 'all'; _start = 0; }),
                  label: Text('${sw ? 'Zote' : 'All'} (${allZoneTables.length})',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
                ChoiceChip(
                  selected: _tableFilter == 'taken',
                  onSelected: (_) => setState(() { _tableFilter = 'taken'; _start = 0; }),
                  selectedColor: AppColors.primaryBlueTint,
                  label: Text('${sw ? 'Zinazotumika' : 'Taken'} ($takenCount)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
                ChoiceChip(
                  selected: _tableFilter == 'free',
                  onSelected: (_) => setState(() { _tableFilter = 'free'; _start = 0; }),
                  selectedColor: const Color(0xFFDCFCE7),
                  label: Text('${sw ? 'Wazi' : 'Free'} ($freeCount)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
                if ((widget.currentUserName ?? '').trim().isNotEmpty)
                  ChoiceChip(
                    selected: _tableFilter == 'mine',
                    onSelected: (_) => setState(() { _tableFilter = 'mine'; _start = 0; }),
                    selectedColor: const Color(0xFFFEF3C7),
                    label: Text('${sw ? 'Meza Zangu' : 'My Tables'} ($myCount)',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          // Status Legend Strip (Crystal clear for any staff)
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _legendDot(const Color(0xFF4ADE80), sw ? 'Wazi (Vacant)' : 'Vacant'),
              _legendDot(const Color(0xFF2563EB), sw ? 'Inatumika' : 'Occupied'),
              _legendDot(const Color(0xFFEAB308), sw ? 'Imeshikwa (Reserved)' : 'Reserved'),
              _legendDot(const Color(0xFFEF4444), sw ? 'Inahitaji Huduma' : 'Needs Service'),
            ],
          ),

          const SizedBox(height: 22),

          if(activeZone!=null && !activeZone.isTableFree)...[
            QuickTable(key:ValueKey(activeZone.id),zone:activeZone,sw:sw,
              open:(t)=>widget.onSelectTable(t,activeZone),start:offset,
              page:(v)=>setState(()=>_start=v)),
            const SizedBox(height:16),
          ],
          // 2. Spatial Canvas: Tables Grid (Left) + Tall Vertical Bar Strip (Right)
          LayoutBuilder(
            builder: (ctx, box) {
              final isWide = box.maxWidth >= 720;

              final tablesArea = visibleTables.isEmpty
                  ? Container(
                      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
                      decoration: BoxDecoration(
                        color: widget.darkMode ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.table_restaurant_outlined, size: 38, color: Color(0xFF94A3B8)),
                          const SizedBox(height: 10),
                          Text(
                            sw
                                ? 'Hakuna meza zilizowekwa kwenye eneo hili bado.'
                                : 'No tables configured in this dining area yet.',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    )
                  : Wrap(
                      spacing: 26,
                      runSpacing: 26,
                      children: visibleTables.skip(offset).take(QuickTable.size).map((t) {
                        final reservedNote = widget.localReservations[t.id];
                        return _LeVeauTableSeatCard(
                          table: t,
                          isSwahili: sw,
                          darkMode: widget.darkMode,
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
                      }).toList(),
                    );

              final barStrip = _LeVeauBarCounterStrip(
                isSwahili: sw,
                darkMode: widget.darkMode,
                occupiedStoolsCount: barCounterOrders.length,
                totalBarTabsAmount: barCounterOrders.fold<double>(
                  0,
                  (acc, o) => acc + o.balanceDueTzs,
                ),
                horizontal: !isWide || widget.bartenderCounterOnly,
                onTap: widget.onSelectBarCounter,
              );

              // Bartender focuses strictly on the Bar Counter (Kaunta) without floor table clutter
              if (widget.bartenderCounterOnly) {
                return barStrip;
              }

              // Waiters see Floor Tables only (Bar Counter belongs to Bartenders)
              if (!widget.showBarCounter) {
                return tablesArea;
              }

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: tablesArea),
                    const SizedBox(width: 28),
                    barStrip,
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  barStrip,
                  const SizedBox(height: 22),
                  tablesArea,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: widget.darkMode ? Colors.white70 : const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}

class _LeVeauTableSeatCard extends StatelessWidget {
  final VenueTableModel table;
  final bool isSwahili;
  final bool darkMode;
  final String? reservationLabel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _LeVeauTableSeatCard({
    required this.table,
    required this.isSwahili,
    required this.darkMode,
    this.reservationLabel,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final needsService = table.waiterCallRequested || table.billRequested;
    final isOccupied = table.hasOpenTab || table.floorStatus == 'Occupied';
    final isReserved = !isOccupied &&
        (table.floorStatus == 'Reserved' ||
            (reservationLabel != null && reservationLabel!.isNotEmpty));

    final Color accentColor;
    final Color activeSeatColor;
    final String statusText;

    if (needsService) {
      accentColor = const Color(0xFFEF4444);
      activeSeatColor = const Color(0xFFEF4444);
      statusText = table.billRequested
          ? (sw ? 'Anaomba Bili' : 'Bill Requested')
          : (sw ? 'Anaita Mhudumu' : 'Waiter Call');
    } else if (isOccupied) {
      accentColor = const Color(0xFF2563EB);
      activeSeatColor = const Color(0xFF3B82F6);
      final mins = table.seatedAtUtc != null
          ? DateTime.now().toUtc().difference(table.seatedAtUtc!.toUtc()).inMinutes.clamp(1, 999)
          : null;
      statusText = mins != null
          ? '${sw ? "Inatumika" : "Occupied"} · ${mins}m'
          : (sw ? 'Inatumika' : 'Occupied');
    } else if (isReserved) {
      accentColor = const Color(0xFFEAB308);
      activeSeatColor = const Color(0xFFFACC15);
      statusText = reservationLabel ?? (sw ? 'Imeshikwa' : 'Reserved');
    } else {
      accentColor = const Color(0xFF4ADE80);
      activeSeatColor = const Color(0xFFDCE6F5);
      statusText = sw ? 'Wazi' : 'Vacant';
    }

    final inactiveSeat = darkMode ? const Color(0xFF334155) : const Color(0xFFDCE6F5);
    final seatColor = (isOccupied || isReserved || needsService) ? activeSeatColor : inactiveSeat;
    final isWideTable = table.capacity >= 4;
    final cardW = isWideTable ? 168.0 : 128.0;
    final cardH = 98.0;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        width: cardW + 24,
        height: cardH + 28,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Top & Bottom Seat Arcs (4-top / 6-top) OR Left & Right Seat Arcs (2-top)
            if (isWideTable) ...[
              Positioned(
                top: 0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _seatArc(seatColor, horizontal: true, topSide: true),
                    const SizedBox(width: 24),
                    _seatArc(seatColor, horizontal: true, topSide: true),
                  ],
                ),
              ),
              Positioned(
                bottom: 0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _seatArc(seatColor, horizontal: true, topSide: false),
                    const SizedBox(width: 24),
                    _seatArc(seatColor, horizontal: true, topSide: false),
                  ],
                ),
              ),
            ] else ...[
              Positioned(
                left: 0,
                child: _seatArc(seatColor, horizontal: false, leftSide: true),
              ),
              Positioned(
                right: 0,
                child: _seatArc(seatColor, horizontal: false, leftSide: false),
              ),
            ],

            // Main Clean White Table Card
            Container(
              width: cardW,
              height: cardH,
              decoration: BoxDecoration(
                color: darkMode ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: darkMode ? 0.25 : 0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 5, color: accentColor),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    table.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.tabularStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: darkMode
                                          ? Colors.white
                                          : (isOccupied
                                              ? const Color(0xFF0F172A)
                                              : const Color(0xFF64748B)),
                                    ),
                                  ),
                                ),
                                if (onLongPress != null && !isOccupied)
                                  InkWell(
                                    onTap: onLongPress,
                                    child: Icon(
                                      isReserved ? Icons.event_busy_rounded : Icons.schedule_rounded,
                                      size: 15,
                                      color: isReserved ? const Color(0xFFEAB308) : const Color(0xFF94A3B8),
                                    ),
                                  ),
                              ],
                            ),
                            const Spacer(),
                            if (isOccupied && table.activeTabTotalTzs > 0)
                              Text(
                                BarClassic.tzs(table.activeTabTotalTzs),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.tabularStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                            Text(
                              !needsService && table.activeTabs.isNotEmpty && table.activeTabs.first.waiterName.isNotEmpty
                                  ? '👤 ${table.activeTabs.first.waiterName}'
                                  : (!needsService && table.isCurrentlyLocked && (table.lockedByName ?? '').isNotEmpty
                                      ? '🔒 ${table.lockedByName}'
                                      : statusText),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isOccupied || needsService ? FontWeight.w700 : FontWeight.w500,
                                color: needsService
                                    ? const Color(0xFFEF4444)
                                    : (darkMode ? Colors.white70 : const Color(0xFF64748B)),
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
          ],
        ),
      ),
    );
  }

  Widget _seatArc(
    Color color, {
    required bool horizontal,
    bool topSide = true,
    bool leftSide = true,
  }) {
    if (horizontal) {
      return Container(
        width: 34,
        height: 11,
        decoration: BoxDecoration(
          color: color,
          borderRadius: topSide
              ? const BorderRadius.vertical(top: Radius.circular(20))
              : const BorderRadius.vertical(bottom: Radius.circular(20)),
        ),
      );
    }
    return Container(
      width: 11,
      height: 34,
      decoration: BoxDecoration(
        color: color,
        borderRadius: leftSide
            ? const BorderRadius.horizontal(left: Radius.circular(20))
            : const BorderRadius.horizontal(right: Radius.circular(20)),
      ),
    );
  }
}

class _LeVeauBarCounterStrip extends StatelessWidget {
  final bool isSwahili;
  final bool darkMode;
  final int occupiedStoolsCount;
  final double totalBarTabsAmount;
  final bool horizontal;
  final VoidCallback onTap;

  const _LeVeauBarCounterStrip({
    required this.isSwahili,
    required this.darkMode,
    required this.occupiedStoolsCount,
    required this.totalBarTabsAmount,
    required this.horizontal,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    const stoolTotal = 5;
    final inactiveColor = darkMode ? const Color(0xFF334155) : const Color(0xFFDCE6F5);

    if (horizontal) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: darkMode ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: const Border(left: BorderSide(color: Color(0xFF4ADE80), width: 5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.local_bar_rounded, color: AppColors.primaryBlue, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  sw ? 'Kaunta ya Baa (Bar Walk-In)' : 'Bar Counter',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: darkMode ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ),
              if (occupiedStoolsCount > 0)
                Text(
                  '$occupiedStoolsCount · ${BarClassic.tzs(totalBarTabsAmount)}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
                ),
            ],
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 112,
        height: 360,
        child: Stack(
          alignment: Alignment.centerRight,
          children: [
            // Bar Stools along the left edge
            Positioned(
              left: 0,
              top: 26,
              bottom: 26,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(stoolTotal, (idx) {
                  final lit = idx < occupiedStoolsCount;
                  return Container(
                    width: 12,
                    height: 34,
                    decoration: BoxDecoration(
                      color: lit ? const Color(0xFF3B82F6) : inactiveColor,
                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(20)),
                    ),
                  );
                }),
              ),
            ),
            // Tall Vertical White Bar Card
            Container(
              width: 98,
              height: 360,
              decoration: BoxDecoration(
                color: darkMode ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: darkMode ? 0.25 : 0.05),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 5,
                      color: occupiedStoolsCount > 0
                          ? const Color(0xFF2563EB)
                          : const Color(0xFF4ADE80),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              sw ? 'Kaunta' : 'Bar',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: darkMode ? Colors.white70 : const Color(0xFF64748B),
                              ),
                            ),
                            if (occupiedStoolsCount > 0) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryBlueTint,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$occupiedStoolsCount ${sw ? "bili" : "tabs"}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
