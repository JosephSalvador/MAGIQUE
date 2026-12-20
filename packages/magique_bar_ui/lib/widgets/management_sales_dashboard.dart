import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/shared/widgets/magique_skeleton.dart';
import 'sales_chart.dart';

class ManagementSalesDashboard extends StatefulWidget {
  final String? venue;
  final bool isSwahili;
  const ManagementSalesDashboard({super.key, required this.venue, required this.isSwahili});
  @override
  State<ManagementSalesDashboard> createState() => _ManagementSalesDashboardState();
}

class _ManagementSalesDashboardState extends State<ManagementSalesDashboard> {
  int _days = 1;
  DateTime? _selectedDay;
  int _request = 0;
  bool _loading = false;
  String? _error;
  Map<String, dynamic> _data = {};
  String t(String sw, String en) => widget.isSwahili ? sw : en;
  @override
  void initState() { super.initState(); _load(); }
  @override
  void didUpdateWidget(covariant ManagementSalesDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.venue != widget.venue) _load();
  }
  Future<void> _load() async {
    final request = ++_request;
    final venue = widget.venue;
    if (venue == null || venue.isEmpty) {
      if (mounted) setState(() { _data = {}; _error = t('Chagua eneo kwanza.', 'Select a venue first.'); _loading = false; });
      return;
    }
    setState(() { _loading = true; _error = null; _data = {}; });
    final now = _selectedDay ?? DateTime.now();
    final start = DateTime(now.year, now.month, now.day - _days + 1);
    final end = DateTime(now.year, now.month, now.day + 1);
    final result = await ApiService.salesAnalytics(venue, start, end);
    if (!mounted || request != _request) return;
    setState(() { _loading = false; _data = result; _error = result['error']?.toString(); });
  }
  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(context: context, initialDate: _selectedDay ?? now,
      firstDate: DateTime(2000), lastDate: now);
    if (!mounted || date == null) return;
    _days = 1; _selectedDay = date; await _load();
  }
  double _number(dynamic value) => value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
  String _money(dynamic value) => 'TZS ${_number(value).toStringAsFixed(0)}';
  Widget _metric(String label, String value, IconData icon, Color color) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color), const SizedBox(height: 10),
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ])));

  Future<void> _report() async {
    await _load();
    if (!mounted || _error != null) return;
    final lines = <String>[
      t('Ripoti ya biashara', 'Business report'), '${widget.venue} · ${_days == 1 ? t('Leo', 'Today') : '$_days days'}',
      '${t('Mauzo', 'Sales')}: ${_money(_data['totalSales'])}',
      '${t('Oda zilizolipwa', 'Paid orders')}: ${_data['orderCount']}',
      '${t('Bili wazi sasa', 'Currently open bills')}: ${_data['openBillCount']}',
      t('Wahudumu', 'Servers'),
      for (final r in _list('staff')) '${r['name'] ?? '-'} · ${_money(r['sales'])} · ${r['orders']}',
      t('Bidhaa', 'Products'),
      for (final r in _list('products')) '${r['name']} · ${r['quantity']} · ${_money(r['sales'])}',
      t('Malipo', 'Payments'),
      for (final r in _list('payments')) '${r['name']} · ${_money(r['amount'])}',
    ];
    showDialog<void>(context: context, builder: (c) => AlertDialog(
      title: Text(t('Ripoti ya biashara', 'Business report')),
      content: SingleChildScrollView(child: SelectableText(lines.join('\n'))),
      actions: [TextButton(onPressed: () async {
        await Clipboard.setData(ClipboardData(text: lines.join('\n')));
        if (c.mounted) Navigator.of(c).pop();
      }, child: Text(t('Nakili', 'Copy'))), TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(t('Funga', 'Close')))]));
  }
  List<dynamic> _list(String key) => _data[key] as List? ?? const [];

  Widget _ranking(String title, List<dynamic> rows, {required bool staff}) {
    final shown = rows.take(10).toList();
    final color = staff ? const Color(0xFFD6A438) : const Color(0xFF299B91);
    final names = shown.map((r) => (r['name']?.toString().trim().isNotEmpty == true)
      ? r['name'].toString() : t('Haijapangwa', 'Unassigned')).toList();
    final values = shown.map<double>((r) => _number(staff ? r['sales'] : r['quantity'])).toList();
    return Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (shown.isEmpty) Text(t('Hakuna mauzo.', 'No sales.'))
        else SalesChart(labels: names, values: values, trend: false, color: color,
          details: List.generate(shown.length, (i) => staff
            ? '${names[i]} | ${_money(values[i])} | ${shown[i]['orders']} ${t('oda', 'orders')}'
            : '${names[i]} | ${values[i].toInt()} | ${_money(shown[i]['sales'])}')),
      ]));
  }

  Widget _trend() {
    final rows = _list(_days == 1 ? 'hourly' : 'daily');
    final labels = rows.map((r) => _days == 1
      ? "${r['hour'].toString().padLeft(2, '0')}:00"
      : r['day'].toString().split('T').first.substring(5)).toList();
    final values = rows.map<double>((r) => _number(r['sales'])).toList();
    return Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('Mwelekeo wa mauzo (UTC)', 'Sales trend (UTC)'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (rows.isEmpty) Text(t('Hakuna mauzo.', 'No sales.'))
        else SalesChart(labels: labels, values: values, trend: true, color: const Color(0xFFD6A438),
          details: List.generate(rows.length, (i) => '${labels[i]} | ${_money(values[i])}')),
      ]));
  }
  @override
  Widget build(BuildContext context) => SingleChildScrollView(child: Padding(
    padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(t('Mauzo ya Wakuu', 'Management Sales'), style: Theme.of(context).textTheme.headlineSmall),
        IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh)),
      ]),
      Wrap(spacing: 8, children: [for (final d in [1, 7, 30]) ChoiceChip(
        label: Text(d == 1 ? t('Leo', 'Today') : d == 7 ? t('Siku 7', '7 days') : t('Siku 30', '30 days')),
        selected: _days == d && _selectedDay == null, onSelected: (_) { _days = d; _selectedDay = null; _load(); },
      ), TextButton(onPressed: () { _days = 1; _selectedDay = DateTime.now().subtract(const Duration(days: 1)); _load(); },
        child: Text(t('Jana', 'Yesterday'))),
      TextButton(onPressed: _pickDate, child: Text(t('Chagua tarehe', 'Choose date')))]),
      if (_loading)
        const Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            children: [
              MagiqueChartSkeleton(height: 180, bars: 8),
              SizedBox(height: 12),
              MagiqueChartSkeleton(height: 110, bars: 5),
              SizedBox(height: 12),
              MagiqueChartSkeleton(height: 110, bars: 5),
            ],
          ),
        )
      else if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!))
      else ...[
        LayoutBuilder(builder: (context, box) {
          final width = (box.maxWidth - 12) / (box.maxWidth >= 850 ? 4 : 2);
          final count = _number(_data['orderCount']);
          final cards = [
            _metric(t('Mauzo', 'Sales'), _money(_data['totalSales']), Icons.payments_outlined, const Color(0xff299b91)),
            _metric(t('Oda zilizolipwa', 'Paid orders'), '${_data['orderCount'] ?? 0}', Icons.receipt_long, const Color(0xffd6a438)),
            _metric(t('Wastani wa bili', 'Average bill'), _money(count == 0 ? 0 : _number(_data['totalSales']) / count), Icons.trending_up, const Color(0xff299b91)),
            _metric(t('Bili wazi sasa', 'Open bills now'), '${_data['openBillCount'] ?? 0}', Icons.pending_actions, const Color(0xffd6a438)),
          ];
          return Wrap(spacing: 4, runSpacing: 4, children: [for (final card in cards) SizedBox(width: width, child: card)]);
        }),
        Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(
          onPressed: _report, icon: const Icon(Icons.description_outlined), label: Text(t('Angalia ripoti', 'View report')))),
        _trend(),
        _ranking(t('Njia za malipo', 'Payment methods'), _list('payments').map((r) => {
          'name': r['name'], 'sales': r['amount'], 'orders': ''
        }).toList(), staff: true),
        LayoutBuilder(builder: (context, constraints) {
          final staff = _ranking(t('Wahudumu wanaoongoza', 'Top servers'), _list('staff'), staff: true);
          final products = _ranking(t('Bidhaa zinazouzwa zaidi', 'Best selling items'), _list('products'), staff: false);
          return constraints.maxWidth < 700 ? Column(children: [staff, products]) :
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: staff), Expanded(child: products)]);
        }),
      ],
    ])));
}
