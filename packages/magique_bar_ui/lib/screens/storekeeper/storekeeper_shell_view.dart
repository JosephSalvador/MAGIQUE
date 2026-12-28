import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'pos_reports_center_screen.dart';
import 'store_receive_grn_screen.dart';
import 'store_stock_sheet_screen.dart';
import 'store_transfer_screen.dart';

/// Storekeeper Navigation Shell matching MyPOS reference screenshot 24.png.
/// Includes Outlet Stock-Entry Session/Lock toggle so POS punching pauses safely during stock entry.
class StorekeeperShellView extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String actorName;
  final bool isSwahili;
  final Future<void> Function() onRefresh;

  const StorekeeperShellView({
    super.key,
    required this.snapshot,
    required this.actorName,
    required this.isSwahili,
    required this.onRefresh,
  });

  @override
  State<StorekeeperShellView> createState() => _StorekeeperShellViewState();
}

class _StorekeeperShellViewState extends State<StorekeeperShellView> {
  int _tab = 0; // 0 GRN, 1 Transfer, 2 Stock Sheet, 3 Reports
  StockEntryLockModel? _activeLock;
  bool _lockBusy = false;

  @override
  void initState() {
    super.initState();
    _checkLock();
  }

  Future<void> _checkLock() async {
    final unit = widget.snapshot.businessUnitId ?? '';
    if (unit.isEmpty) return;
    final res = await BarV2Api.getStockEntryLock(unit);
    if (!mounted) return;
    setState(() {
      _activeLock = res['isLocked'] == true && res['session'] is Map<String, dynamic>
          ? StockEntryLockModel.fromJson(res['session'] as Map<String, dynamic>)
          : null;
    });
  }

  Future<void> _toggleLock() async {
    final unit = widget.snapshot.businessUnitId ?? '';
    if (unit.isEmpty) return;
    setState(() => _lockBusy = true);
    if (_activeLock == null) {
      await BarV2Api.startStockEntryLock(unit, locationName: 'Outlet', sessionType: 'StockEntry');
    } else {
      await BarV2Api.finishStockEntryLock(_activeLock!.id);
    }
    await _checkLock();
    if (mounted) setState(() => _lockBusy = false);
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    return Column(
      children: [
        Container(
          color: const Color(0xFF1D4F7A),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(children: [
            _navBtn(0, sw ? 'Receive Items (GRN)' : 'Receive Items (GRN)', Icons.inventory_2),
            _navBtn(1, sw ? 'Transfer Items' : 'Transfer Items', Icons.local_shipping),
            _navBtn(2, sw ? 'Stock Sheet' : 'Stock Sheet', Icons.table_chart),
            _navBtn(3, sw ? 'Reports' : 'Reports', Icons.bar_chart),
            const Spacer(),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _activeLock != null ? const Color(0xFFEF4444) : const Color(0xFFFACC15),
                foregroundColor: _activeLock != null ? Colors.white : Colors.black,
              ),
              onPressed: _lockBusy ? null : _toggleLock,
              icon: Icon(_activeLock != null ? Icons.lock_open : Icons.lock_outline, size: 16),
              label: Text(
                _activeLock != null
                    ? (sw ? 'Maliza Stock Entry (Unlock POS)' : 'Finish Stock Entry')
                    : (sw ? 'Anza Stock Entry (Lock POS)' : 'Start Stock Entry'),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
              ),
            ),
          ]),
        ),
        Expanded(
          child: IndexedStack(
            index: _tab,
            children: [
              StoreReceiveGrnScreen(
                snapshot: widget.snapshot,
                isSwahili: sw,
                actorName: widget.actorName,
                onRefresh: widget.onRefresh,
              ),
              StoreTransferScreen(
                snapshot: widget.snapshot,
                isSwahili: sw,
                actorName: widget.actorName,
                onRefresh: widget.onRefresh,
              ),
              StoreStockSheetScreen(
                snapshot: widget.snapshot,
                isSwahili: sw,
                onJumpPurchase: () => setState(() => _tab = 0),
                onJumpTransfer: () => setState(() => _tab = 1),
              ),
              PosReportsCenterScreen(
                businessUnitId: widget.snapshot.businessUnitId ?? '',
                stations: widget.snapshot.stations,
                isSwahili: sw,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _navBtn(int idx, String label, IconData icon) => Padding(
        padding: const EdgeInsets.only(right: 4),
        child: TextButton.icon(
          style: TextButton.styleFrom(
            backgroundColor: _tab == idx ? Colors.white : Colors.transparent,
            foregroundColor: _tab == idx ? const Color(0xFF0F2038) : Colors.white,
          ),
          onPressed: () => setState(() => _tab = idx),
          icon: Icon(icon, size: 17),
          label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
        ),
      );
}
