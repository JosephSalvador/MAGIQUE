import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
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
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - _days + 1);
    final end = DateTime(now.year, now.month, now.day + 1);
    final result = await ApiService.salesAnalytics(venue, start, end);
    if (!mounted || request != _request) return;
    setState(() { _loading = false; _data = result; _error = result['error']?.toString(); });
  }
  double _number(dynamic value) => value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
  String _money(dynamic value) => 'TZS ${_number(value).toStringAsFixed(0)}';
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
      Wrap(spacing: 8, children: [1, 7, 30].map((d) => ChoiceChip(
        label: Text(d == 1 ? t('Leo', 'Today') : d == 7 ? t('Siku 7', '7 days') : t('Siku 30', '30 days')),
        selected: _days == d, onSelected: (_) { if (_days != d) { _days = d; _load(); } },
      )).toList()),
      if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
      else if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!))
      else ...[
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_money(_data['totalSales']), style: Theme.of(context).textTheme.headlineMedium),
            Text('${_data['orderCount']} ${t('oda zilizolipwa', 'paid orders')}'),
          ])),
        _trend(),
        LayoutBuilder(builder: (context, constraints) {
          final staff = _ranking(t('Wahudumu wanaoongoza', 'Top servers'), _list('staff'), staff: true);
          final products = _ranking(t('Bidhaa zinazouzwa zaidi', 'Best selling items'), _list('products'), staff: false);
          return constraints.maxWidth < 700 ? Column(children: [staff, products]) :
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: staff), Expanded(child: products)]);
        }),
      ],
    ])));
}
