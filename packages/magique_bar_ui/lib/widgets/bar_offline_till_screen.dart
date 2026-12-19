import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/services/bar_offline_journal.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_hardware/services/bar_bill.dart';

/// Native designated till. Staff must enroll while connected.
class BarOfflineTillScreen extends StatefulWidget {
  final bool sw;
  final String? initialUserId;
  const BarOfflineTillScreen({super.key, required this.sw, this.initialUserId});
  @override
  State<BarOfflineTillScreen> createState() => _BarOfflineTillScreenState();
}

class _BarOfflineTillScreenState extends State<BarOfflineTillScreen> {
  final till = BarOfflineTill.instance;
  List<Map<String, dynamic>> contexts = [];
  List<BarJournalEntry> entries = [];
  Map<String, String> profiles = {};
  List<Map<String, dynamic>> products = [];
  Map<String, String> stationNames = {};
  Map<String, String> tables = {};
  final Map<String, int> cart = {};
  String? table;
  bool openTab = false;
  final Map<String, bool> tableOpenTab = {};
  String? unit, station, user, product, order;
  int quantity = 1;
  bool busy = false;
  String? error;
  Timer? retry;
  String t(String sw, String en) => widget.sw ? sw : en;

  @override
  void initState() {
    super.initState();
    load();
    retry = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && !busy && entries.any((e) => !e.acknowledged)) {
        sync();
      }
    });
  }

  @override
  void dispose() { retry?.cancel(); super.dispose(); }

  Future<void> load() async {
    if (kIsWeb) return;
    setState(() { busy = true; });
    try {
      final c = await till.contexts();
      final e = await till.entries();
      if (station == null && widget.initialUserId != null) {
        for (final context in c) {
          final people = await till.staff(context['unit'] as String, context['station'] as String);
          if (people.contains(widget.initialUserId)) {
            unit = context['unit']; station = context['station']; user = widget.initialUserId;
            break;
          }
        }
      }
      if (c.isNotEmpty && !c.any((x) => x['unit'] == unit && x['station'] == station)) {
        unit = c.first['unit']; station = c.first['station'];
      }
      final p = unit == null ? <String,String>{} : await till.profiles(unit!, station!);
      final catalog = unit == null ? <String,dynamic>{} : await till.catalog(unit!, station!);
      final list = ((catalog['products'] as List?) ?? []).whereType<Map>()
          .map((m) => Map<String,dynamic>.from(m)) .toList();
      final tableList = <String, String>{};
      tableOpenTab.clear();
      for (final zone in ((catalog['zones'] as List?) ?? []).whereType<Map>()) {
        for (final row in ((zone['tables'] as List?) ?? []).whereType<Map>()) {
          tableList[row['id'].toString()] = '${zone['name']} · ${row['label']}';
          tableOpenTab[row['id'].toString()] = zone['paymentMode'] == 'OpenTab';
        }
      }
      if (!mounted) return;
      setState(() {
        contexts = c; entries = e; profiles = p; products = list;
        stationNames = {for (final s in ((catalog['stations'] as List?) ?? []).whereType<Map>())
          s['id'].toString(): s['name'].toString()};
        tables = tableList;
        if (!tables.containsKey(table)) table = null;
        if (!p.containsKey(user)) user = p.keys.firstOrNull;
        if (!list.any((x) => x['id'] == product)) product = list.firstOrNull?['id'] as String?;
      });
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<String?> pin() async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: Text(t('Weka PIN yako', 'Enter your personal PIN')),
      content: TextField(controller: ctrl, autofocus: true, obscureText: true,
        keyboardType: TextInputType.number, maxLength: 4),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Ghairi', 'Cancel'))),
        FilledButton(onPressed: () { if (ctrl.text.length == 4) Navigator.pop(ctx, ctrl.text); },
            child: Text(t('Thibitisha', 'Confirm'))),
      ],
    ));
    ctrl.dispose();
    return result;
  }

  Future<void> printLocalOrder(BarJournalEntry saved, Map<String, dynamic> payload, String mode) async {
        try {
          final grouped = <String, List<BarOrderLineModel>>{};
          for (final item in (payload['items'] as List).whereType<Map>()) {
            final p = products.firstWhere((p) => p['id'] == item['barProductId']);
            final destination = p['defaultStationId']?.toString();
            if (destination == null) throw StateError('Missing station');
            (grouped[destination] ??= []).add(BarOrderLineModel(id: '', stationName: '', saleMode: 'WholeUnit',
              itemName: p['name'].toString(), quantity: item['quantity'] as int,
              unitPriceTzs: (p['priceTzs'] as num).toDouble(),
              lineTotalTzs: (p['priceTzs'] as num).toDouble() * (item['quantity'] as int)));
          }
          for (final group in grouped.entries) {
          final printer = await BarBill.stationPrinter(group.key);
          if (printer == null) throw StateError('Printer unavailable');
          await BarBill.printStationTicket(BarStationTicketModel(id: saved.id,
            ticketNumber: saved.id.substring(0, 8), orderId: saved.id,
            orderNumber: saved.id.substring(0, 8), tableOrTabLabel: payload['label']?.toString() ?? '',
            waiterName: profiles[user] ?? '', stationId: group.key, stationName: stationNames[group.key] ?? group.key,
            paymentMode: mode, paymentStatus: mode == 'PayFirst' ? 'Paid' : 'Unpaid', status: 'Queued', items: group.value), printer);
          }
        } catch (_) {
          if (mounted) error = t('Oda imehifadhiwa. Hakiki printer kabla ya kuchapisha tena.',
            'Order saved. Check the printer before reprinting.');
        }
  }

  Future<void> record(String op, Map<String,dynamic> payload) async {
    if (busy || unit == null || station == null || user == null) return;
    final code = await pin();
    if (code == null || !mounted) return;
    setState(() { busy = true; error = null; });
    try {
      final saved = await till.record(unit!, station!, user!, code, op, payload);
      if (op == 'TabOrder') await printLocalOrder(saved, payload, 'OpenTab');
      if (op == 'CashConfirm') {
        final batch = entries.where((e) => e.id == payload['batchRef']).firstOrNull;
        final refs = (batch?.payload['lineRefs'] as List?) ?? [];
        final orderRefs = entries.where((e) => e.operation == 'CashCollect' && refs.contains(e.id))
            .map((e) => e.payload['orderRef']).toSet();
        for (final localOrder in entries.where((e) => e.operation == 'CashOrder' && orderRefs.contains(e.id))) {
          await printLocalOrder(localOrder, localOrder.payload, 'PayFirst');
        }
      }
      order = null;
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    if (mounted) await load();
  }

  Future<void> sync() async {
    setState(() { busy = true; error = null; });
    try { await till.sync(); } catch (e) { if (mounted) setState(() => error = e.toString()); }
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final local = entries.where((e) => e.payload['unit'] == unit && e.payload['station'] == station).toList();
    final orders = local.where((e) => e.operation == 'CashOrder' || e.operation == 'TabOrder').toList();
    final collections = local.where((e) => e.operation == 'CashCollect').toList();
    final batches = local.where((e) => e.operation == 'CashSubmit').toList();
    final submitted = <String>{
      for (final b in batches) ...((b.payload['lineRefs'] as List?) ?? []).cast<String>(),
    };
    final ownCollections = collections.where((e) => e.payload['localUser'] == user && !submitted.contains(e.id)).toList();
    final confirmed = local.where((e) => e.operation == 'CashConfirm').map((e) => e.payload['batchRef']).toSet();
    final fundedOrders = <dynamic>{
      for (final b in batches.where((b) => confirmed.contains(b.id)))
        for (final c in collections.where((c) => ((b.payload['lineRefs'] as List?) ?? []).contains(c.id)))
          c.payload['orderRef'],
    };
    final issued = local.where((e) => e.operation == 'TicketIssue').map((e) => e.payload['orderRef']).toSet();
    final roles = profiles[user] ?? '';
    final collector = roles.contains('WaiterFloorStaff') || roles.contains('FrontBarBartender');
    final availableProducts = products.where((p) => p['defaultStationId'] != null &&
      (roles.contains('WaiterFloorStaff') || p['defaultStationId'] == station)).toList();
    final bartender = roles.contains('FrontBarBartender') || roles.contains('KitchenChef');
    final cashier = roles.contains('BarCashier');
    return Scaffold(
      appBar: AppBar(title: Text(t('Kaunta ya nje ya mtandao', 'Offline till')),
        actions: [
          IconButton(onPressed: kIsWeb ? null : () async {
            final id = await till.deviceId();
            await Clipboard.setData(ClipboardData(text: id));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(t('Namba ya kifaa imenakiliwa', 'Device ID copied'))));
            }
          }, icon: const Icon(Icons.fingerprint), tooltip: t('Namba ya kifaa', 'Device ID')),
          IconButton(onPressed: busy ? null : sync, icon: const Icon(Icons.sync), tooltip: t('Tuma', 'Sync')),
        ]),
      body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (busy) const LinearProgressIndicator(),
          if (entries.any((e) => !e.acknowledged))
            Text(t('Oda zimehifadhiwa na zitatumwa mtandao ukirudi.',
              'Orders are saved and will sync when the connection returns.')),
          if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (contexts.isEmpty && !busy) Text(t('Sajili kaunta na wafanyakazi ukiwa mtandaoni kwanza.',
              'Enroll this till and its staff while online first.')),
          if (contexts.isNotEmpty) ...[
            DropdownButtonFormField<String>(
              value: station, decoration: InputDecoration(labelText: t('Kaunta', 'Counter')),
              items: [for (final c in contexts) DropdownMenuItem(value: c['station'] as String,
                child: Text(c['station'].toString()))],
              onChanged: busy ? null : (v) async {
                final c = contexts.firstWhere((x) => x['station'] == v);
                unit = c['unit']; station = v; user = null; product = null; order = null;
                cart.clear(); table = null; await load();
              }),
            DropdownButtonFormField<String>(
              value: user, decoration: InputDecoration(labelText: t('Mfanyakazi', 'Staff member')),
              items: [for (final p in profiles.entries) DropdownMenuItem(value: p.key, child: Text(p.value))],
              onChanged: busy ? null : (v) => setState(() { user = v; order = null; product = null; cart.clear(); })),
            if (collector) ...[
              const SizedBox(height: 16),
              Text(t('Oda mpya', 'New cash order'), style: Theme.of(context).textTheme.titleLarge),
              DropdownButtonFormField<String>(value: table, isExpanded: true,
                decoration: InputDecoration(labelText: t('Meza', 'Table')),
                items: [DropdownMenuItem(value: '', child: Text(t('Bila meza', 'No table'))),
                  for (final entry in tables.entries) DropdownMenuItem(value: entry.key, child: Text(entry.value))],
                onChanged: (v) => setState(() {
                  table = v == '' ? null : v;
                  openTab = table != null && tableOpenTab[table] == true;
                })),
              CheckboxListTile(contentPadding: EdgeInsets.zero,
                title: Text(t('Bili ya kulipa baadaye', 'Open tab · pay later')),
                value: openTab, onChanged: table != null && tableOpenTab[table] != true
                  ? null : (v) => setState(() => openTab = v ?? false)),
              DropdownButtonFormField<String>(value: availableProducts.any((p) => p['id'] == product) ? product : null, isExpanded: true,
                items: [for (final p in availableProducts) DropdownMenuItem(value: p['id'] as String,
                  child: Text('${p['name']} · ${p['priceTzs']} TZS', overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() => product = v)),
              Row(children: [
                IconButton(onPressed: quantity > 1 ? () => setState(() => quantity--) : null, icon: const Icon(Icons.remove)),
                Text('$quantity'),
                IconButton(onPressed: quantity < 99 ? () => setState(() => quantity++) : null, icon: const Icon(Icons.add)),
              ]),
              OutlinedButton(onPressed: !availableProducts.any((p) => p['id'] == product) ? null : () => setState(() {
                cart[product!] = (cart[product!] ?? 0) + quantity; quantity = 1;
              }), child: Text(t('Ongeza kwenye oda', 'Add to order'))),
              for (final line in cart.entries)
                ListTile(title: Text('${products.firstWhere((p) => p['id'] == line.key, orElse: () => {})['name'] ?? line.key} × ${line.value}'),
                  trailing: IconButton(icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => setState(() => cart.remove(line.key)))),
              FilledButton(onPressed: busy || cart.isEmpty ? null : () async {
                final items = [for (final line in cart.entries)
                  {'barProductId': line.key, 'saleMode': 'WholeUnit', 'quantity': line.value}];
                final total = cart.entries.fold<num>(0, (sum, line) => sum +
                  (products.firstWhere((p) => p['id'] == line.key)['priceTzs'] as num) * line.value);
                final before = entries.length;
                await record(openTab && (table == null || tableOpenTab[table] == true) ? 'TabOrder' : 'CashOrder', {'items': items, 'venueTableId': table,
                  'label': tables[table], 'localTotal': total});
                if (mounted && entries.length > before) setState(cart.clear);
              }, child: Text(t('Hifadhi oda', 'Save order'))),
              DropdownButtonFormField<String>(value: order, isExpanded: true,
                decoration: InputDecoration(labelText: t('Chagua bili', 'Select bill')),
                items: [for (final o in orders.where((o) => !collections.any((c) => c.payload['orderRef'] == o.id)))
                  DropdownMenuItem(value: o.id, child: Text(o.id.substring(0, 8)))],
                onChanged: (v) => setState(() => order = v)),
              TextButton(onPressed: busy || order == null ? null : () async {
                final ctrl = TextEditingController();
                final value = await showDialog<double>(context: context, builder: (ctx) => AlertDialog(
                  title: Text(t('Pesa ulizopokea', 'Cash collected')),
                  content: TextField(controller: ctrl, keyboardType: TextInputType.number),
                  actions: [FilledButton(onPressed: () {
                    final amount = double.tryParse(ctrl.text);
                    final total = orders.firstWhere((o) => o.id == order).payload['localTotal'] as num;
                    if (amount != null && amount.isFinite && amount == total) Navigator.pop(ctx, amount);
                  }, child: Text(t('Endelea', 'Continue')))],
                ));
                ctrl.dispose();
                if (value != null && mounted) await record('CashCollect', {'orderRef': order, 'amount': value});
              }, child: Text(t('Pokea pesa', 'Collect cash'))),
              FilledButton(onPressed: busy || ownCollections.isEmpty ? null : () => record('CashSubmit', {
                'lineRefs': [for (final e in ownCollections) e.id],
              }), child: Text(t('Kabidhi pesa zilizohifadhiwa', 'Submit saved collections'))),
            ],
            if (cashier)
              for (final batch in batches.where((b) => !confirmed.contains(b.id)))
                ListTile(title: Text('${t('Kabidhi', 'Handover')} ${batch.id.substring(0, 8)}'),
                  trailing: FilledButton(onPressed: busy ? null : () async {
                    final ctrl = TextEditingController();
                    final count = await showDialog<double>(context: context, builder: (ctx) => AlertDialog(
                      title: Text(t('Hesabu pesa halisi', 'Count physical cash')),
                      content: TextField(controller: ctrl, keyboardType: TextInputType.number),
                      actions: [FilledButton(onPressed: () {
                        final n = double.tryParse(ctrl.text);
                        final total = collections.where((c) => ((batch.payload['lineRefs'] as List?) ?? []).contains(c.id))
                            .fold<num>(0, (sum, c) => sum + (c.payload['amount'] as num));
                        if (n != null && n.isFinite && n == total) Navigator.pop(ctx, n);
                      }, child: Text(t('Endelea', 'Continue')))],
                    ));
                    ctrl.dispose();
                    if (count != null && mounted) await record('CashConfirm', {'batchRef': batch.id, 'amount': count});
                  }, child: Text(t('Thibitisha', 'Confirm')))),
            if (bartender)
              for (final o in orders.where((o) => fundedOrders.contains(o.id) && !issued.contains(o.id)))
                ListTile(title: Text(o.id.substring(0, 8)), trailing: FilledButton(
                  onPressed: busy ? null : () => record('TicketIssue', {'orderRef': o.id}),
                  child: Text(t('Toa vinywaji', 'Issue drinks')))),
            const Divider(),
            Text(t('Historia ya kaunta', 'Till journal')),
            for (final e in local.reversed)
              ListTile(title: Text('${e.operation} · ${e.id.substring(0, 8)}'),
                subtitle: Text(e.acknowledged ? t('Imetumwa', 'Synced') : t('Inasubiri', 'Pending'))),
          ],
        ]))));
  }
}
