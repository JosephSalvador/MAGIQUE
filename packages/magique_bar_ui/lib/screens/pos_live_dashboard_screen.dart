import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import '../bar_ui_kit.dart';

/// Live Dashboard matching MyPOS reference screenshots 12-15.png.
/// Tabs: LIVE, PENDING BILLS, CLOSED BILLS, ORDERS.
class PosLiveDashboardScreen extends StatefulWidget {
  final String businessUnitId;
  final bool isSwahili;
  const PosLiveDashboardScreen({super.key, required this.businessUnitId, required this.isSwahili});

  static Future<void> show(BuildContext context, {required String businessUnitId, required bool isSwahili}) =>
      showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          insetPadding: const EdgeInsets.all(14),
          child: SizedBox(
            width: 1220,
            height: 700,
            child: PosLiveDashboardScreen(businessUnitId: businessUnitId, isSwahili: isSwahili),
          ),
        ),
      );

  @override
  State<PosLiveDashboardScreen> createState() => _PosLiveDashboardScreenState();
}

class _PosLiveDashboardScreenState extends State<PosLiveDashboardScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  final _searchCtrl = TextEditingController();
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await BarV2Api.getLiveDashboard(widget.businessUnitId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['error'] == null) _data = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final q = _searchCtrl.text.trim().toLowerCase();
    return Column(
      children: [
        Container(
          color: const Color(0xFFD1D5DB),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(children: [
            TabBar(
              controller: _tabs,
              isScrollable: true,
              labelColor: Colors.black,
              labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
              tabs: const [
                Tab(text: 'LIVE'),
                Tab(text: 'PENDING BILLS'),
                Tab(text: 'CLOSED BILLS'),
                Tab(text: 'ORDERS'),
              ],
            ),
            const Spacer(),
            SizedBox(
              width: 220,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  filled: true,
                  fillColor: Color(0xFFFEF08A),
                  hintText: 'Look for...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ]),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : d == null
                  ? const Center(child: Text('No data loaded.'))
                  : TabBarView(
                      controller: _tabs,
                      children: [
                        _buildLive(d),
                        _buildPending(d, q),
                        _buildClosed(d, q),
                        _buildOrders(d, q),
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _buildLive(Map<String, dynamic> d) {
    final byAtt = (d['salesByAttendant'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
    final fast = (d['fastMovingItems'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
    final cancels = (d['cancellations'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
    final pendingTotal = (d['pendingTotalTzs'] as num?)?.toDouble() ?? 0;
    final cancelledTotal = (d['cancelledTotalTzs'] as num?)?.toDouble() ?? 0;

    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Pending Summary
        SizedBox(
          width: 240,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                const Text('PENDING SUMMARY', style: TextStyle(fontWeight: FontWeight.w900)),
                const Divider(),
                Text('Pending - ${BarClassic.tzs(pendingTotal)}/=',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF1E3A8A))),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView(children: [
                    for (final a in byAtt)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${a['attendant']} (${BarClassic.tzs((a['pendingAmountTzs'] as num?)?.toDouble() ?? 0)})',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                          LinearProgressIndicator(
                            value: pendingTotal > 0 ? ((a['pendingAmountTzs'] as num?)?.toDouble() ?? 0) / pendingTotal : 0,
                            minHeight: 7,
                          ),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        // Sales by Attendant
        Expanded(
          flex: 2,
          child: Card(
            child: Column(children: [
              Container(width: double.infinity, color: const Color(0xFFD1D5DB), padding: const EdgeInsets.all(6), child: const Text('SALES BY ATTENDANT', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900))),
              Expanded(
                child: ListView.builder(
                  itemCount: byAtt.length,
                  itemBuilder: (_, i) {
                    final a = byAtt[i];
                    return ListTile(
                      dense: true,
                      leading: Text('${i + 1}'),
                      title: Text(a['attendant']?.toString() ?? ''),
                      trailing: Text(BarClassic.tzs((a['pendingAmountTzs'] as num?)?.toDouble() ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                    );
                  },
                ),
              ),
            ]),
          ),
        ),
        // Fast Moving + Cancellations
        Expanded(
          flex: 2,
          child: Column(children: [
            Expanded(
              flex: 2,
              child: Card(
                color: const Color(0xFFFEF9C3),
                child: Column(children: [
                  Container(width: double.infinity, color: const Color(0xFFD1D5DB), padding: const EdgeInsets.all(6), child: const Text('FAST MOVING ITEMS', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900))),
                  Expanded(
                    child: ListView.builder(
                      itemCount: fast.length,
                      itemBuilder: (_, i) {
                        final f = fast[i];
                        return ListTile(
                          dense: true,
                          leading: Text('${i + 1}'),
                          title: Text(f['product']?.toString() ?? ''),
                          trailing: Text('${f['qty']}', style: const TextStyle(fontWeight: FontWeight.w900)),
                        );
                      },
                    ),
                  ),
                ]),
              ),
            ),
            Expanded(
              child: Card(
                color: const Color(0xFFFEE2E2),
                child: Column(children: [
                  Container(width: double.infinity, color: const Color(0xFFD1D5DB), padding: const EdgeInsets.all(6), child: const Text('CANCELLATIONS', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900))),
                  Expanded(
                    child: ListView.builder(
                      itemCount: cancels.length,
                      itemBuilder: (_, i) {
                        final c = cancels[i];
                        return ListTile(dense: true, title: Text(c['user']?.toString() ?? ''), trailing: Text(BarClassic.tzs((c['amountTzs'] as num?)?.toDouble() ?? 0)));
                      },
                    ),
                  ),
                  Padding(padding: const EdgeInsets.all(6), child: Text('Cancelled: ${BarClassic.tzs(cancelledTotal)}/=', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8)))),
                ]),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _buildPending(Map<String, dynamic> d, String q) {
    final rows = (d['pendingBills'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((r) => q.isEmpty || r.toString().toLowerCase().contains(q))
        .toList();
    return SingleChildScrollView(
      child: DataTable(
        headingRowHeight: 34,
        dataRowMinHeight: 30,
        columns: const [
          DataColumn(label: Text('Table / Order')),
          DataColumn(label: Text('Attendant')),
          DataColumn(label: Text('Qty'), numeric: true),
          DataColumn(label: Text('Amount'), numeric: true),
          DataColumn(label: Text('Elapsed')),
          DataColumn(label: Text('Status')),
        ],
        rows: [
          for (final r in rows)
            DataRow(cells: [
              DataCell(Text('${r['tableLabel'] ?? r['orderNumber']}', style: const TextStyle(fontWeight: FontWeight.w700))),
              DataCell(Text('${r['attendant'] ?? ''}')),
              DataCell(Text('${r['qty'] ?? 0}')),
              DataCell(Text(BarClassic.tzs((r['amountTzs'] as num?)?.toDouble() ?? 0))),
              DataCell(Text('${r['elapsedMinutes'] ?? 0} min')),
              DataCell(Text('${r['status'] ?? 'Active'}')),
            ]),
        ],
      ),
    );
  }

  Widget _buildClosed(Map<String, dynamic> d, String q) {
    final rows = (d['closedBills'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((r) => q.isEmpty || r.toString().toLowerCase().contains(q))
        .toList();
    return Container(
      color: const Color(0xFFFEF9C3),
      child: SingleChildScrollView(
        child: DataTable(
          headingRowHeight: 34,
          dataRowMinHeight: 30,
          columns: const [
            DataColumn(label: Text('Table / Order')),
            DataColumn(label: Text('Attendant')),
            DataColumn(label: Text('Qty'), numeric: true),
            DataColumn(label: Text('Amount'), numeric: true),
            DataColumn(label: Text('Time Closed')),
            DataColumn(label: Text('Type')),
          ],
          rows: [
            for (final r in rows)
              DataRow(cells: [
                DataCell(Text('${r['tableLabel'] ?? r['orderNumber']}')),
                DataCell(Text('${r['attendant'] ?? ''}')),
                DataCell(Text('${r['qty'] ?? 0}')),
                DataCell(Text(BarClassic.tzs((r['amountTzs'] as num?)?.toDouble() ?? 0))),
                DataCell(Text('${r['closedAt'] ?? ''}')),
                DataCell(Text('${r['paymentType'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800))),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _buildOrders(Map<String, dynamic> d, String q) {
    final rows = (d['orders'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((r) => q.isEmpty || r.toString().toLowerCase().contains(q))
        .toList();
    return SingleChildScrollView(
      child: DataTable(
        headingRowHeight: 34,
        dataRowMinHeight: 34,
        columns: const [
          DataColumn(label: Text('Order #')),
          DataColumn(label: Text('Table')),
          DataColumn(label: Text('Attendant')),
          DataColumn(label: Text('Status')),
          DataColumn(label: Text('Payment')),
          DataColumn(label: Text('Total'), numeric: true),
          DataColumn(label: Text('Print Status')),
        ],
        rows: [
          for (final r in rows)
            DataRow(cells: [
              DataCell(Text('${r['orderNumber']}', style: const TextStyle(fontWeight: FontWeight.w700))),
              DataCell(Text('${r['tableLabel'] ?? ''}')),
              DataCell(Text('${r['attendant'] ?? ''}')),
              DataCell(Text('${r['status'] ?? ''}')),
              DataCell(Text('${r['paymentStatus'] ?? ''}')),
              DataCell(Text(BarClassic.tzs((r['totalTzs'] as num?)?.toDouble() ?? 0))),
              DataCell(Text(((r['ticketStatuses'] as List?) ?? const [])
                  .map((t) => '${t['printStatus'] ?? 'Pending'}')
                  .join(', '))),
            ]),
        ],
      ),
    );
  }
}
