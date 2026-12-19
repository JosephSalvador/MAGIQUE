import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../stock_issue_download.dart';
import '../stock_issue_workbook.dart';

class DailyStockSheet extends StatelessWidget {
  const DailyStockSheet(
      {super.key,
      required this.unit,
      required this.snapshot,
      required this.sw,
      required this.refresh,
      required this.notify,
      required this.receive,
      required this.closeShift});
  final String unit;
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  final Future<void> Function() refresh;
  final void Function(String, {bool isError}) notify;
  final VoidCallback receive, closeShift;

  static Future<void> openCatalog({
    required BuildContext context,
    required String unit,
    required BarWorkspaceSnapshot snapshot,
    required bool sw,
    required Future<void> Function() refresh,
    required void Function(String, {bool isError}) notify,
  }) async {
    final sheet = DailyStockSheet(
      unit: unit,
      snapshot: snapshot,
      sw: sw,
      refresh: refresh,
      notify: notify,
      receive: () {},
      closeShift: () {},
    );
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SheetDialog(sheet: sheet, mode: _Mode.catalog),
    );
    if (result != null) {
      notify(result);
      await refresh();
    }
  }

  Future<void> _open(BuildContext context, _Mode mode) async {
    final result = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _SheetDialog(sheet: this, mode: mode));
    if (result != null) {
      notify(result);
      await refresh();
    }
  }

  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sw ? 'Hesabu ya kila siku' : 'Daily stock sheet',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(sw
                ? 'Pokea mzigo stoo, peleka kaunta, kisha hesabu mwisho wa zamu.'
                : 'Receive deliveries in the store, issue to a counter, then count at shift close.'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                  onPressed: receive,
                  icon: const Icon(Icons.local_shipping_outlined),
                  label: Text(sw ? 'Pokea mzigo' : 'Receive stock')),
              FilledButton.icon(
                  onPressed: () => _open(context, _Mode.issue),
                  icon: const Icon(Icons.outbox_outlined),
                  label: Text(sw ? 'Peleka kaunta' : 'Issue stock')),
              OutlinedButton.icon(
                  onPressed: closeShift,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(sw ? 'Funga zamu' : 'Close shift')),
              OutlinedButton.icon(
                  onPressed: () => _open(context, _Mode.daily),
                  icon: const Icon(Icons.table_chart_outlined),
                  label: Text(sw ? 'Angalia hesabu' : 'View daily sheet')),
              TextButton.icon(
                  onPressed: () => _open(context, _Mode.catalog),
                  icon: const Icon(Icons.playlist_add),
                  label: Text(
                      sw ? 'Ongeza bidhaa za Excel' : 'Add Excel products')),
            ])
          ])));
}

enum _Mode { daily, issue, catalog }

class _SheetDialog extends StatefulWidget {
  const _SheetDialog({required this.sheet, required this.mode});
  final DailyStockSheet sheet;
  final _Mode mode;
  @override
  State<_SheetDialog> createState() => _SheetState();
}

class _SheetState extends State<_SheetDialog> {
  DailyStockSheet get sheet => widget.sheet;
  bool get catalog => widget.mode == _Mode.catalog;
  bool get daily => widget.mode == _Mode.daily;
  String t(String en, String sw) => sheet.sw ? sw : en;
  late final stations = sheet.snapshot.stations
      .where((s) => s.tracksStock && s.businessUnitId == sheet.unit)
      .toList();
  String? station, category;
  String query = '', error = '';
  bool busy = false, selectedOnly = false;
  final entries = <String, int>{};
  final excluded = <String>{};
  List<Map<String, dynamic>> rows = [];
  SharedPreferences? prefs;
  String get draftKey =>
      'issue.${ApiService.currentUserId}.${sheet.unit}.$station';
  String date = '', venue = '';
  final scroll = ScrollController();
  final search = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (stations.length == 1) station = stations.first.id;
    if (daily || catalog || station != null) load();
  }

  @override
  void dispose() {
    scroll.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = '';
      entries.clear();
      excluded.clear();
      rows = [];
      category = null;
      query = '';
      search.clear();
      selectedOnly = false;
    });
    if (catalog) {
      final res = await ApiService.stockSheet(sheet.unit,
          action: '/catalog', body: {'stationId': sheet.unit});
      if (!mounted) return;
      error = res['error'] ?? '';
      venue = res['venue'] ?? '';
      rows = List<Map<String, dynamic>>.from(res['preview'] ?? []);
      for (final r in rows) {
        r['id'] = r['number'].toString();
        if (!r['matched'] && r['price'] > 0) {
          entries[r['id']] = (r['price'] as num).toInt();
        }
      }
      rows.sort((a, b) => rank(a).compareTo(rank(b)));
    } else {
      final res =
          daily ? await ApiService.stockSheet(sheet.unit) : <String, dynamic>{};
      if (!mounted) return;
      error = res['error'] ?? '';
      if (daily && error.isEmpty) {
        date = res['start'].toString().split('T').first;
      }
      if (error.isNotEmpty) {
        setState(() => busy = false);
        return;
      }
      for (final p in sheet.snapshot.products.where((p) =>
          p.businessUnitId == sheet.unit &&
          !p.isPortion &&
          (daily || p.defaultStationId == station))) {
        final m = res['rows']?[p.id] ?? {};
        final bar = res['balances']?[p.id] ?? p.counterSealedUnits;
        rows.add({
          'name': p.name,
          'category': p.category,
          'code': p.code,
          'id': p.id,
          'unit': p.unitType,
          'available': p.mainStoreUnits,
          'values': [
            p.name,
            m['deliveries'] ?? 0,
            m['issued'] ?? 0,
            p.mainStoreUnits,
            bar - (m['change'] ?? 0),
            m['received'] ?? 0,
            m['sold'] ?? 0,
            m['spoil'] ?? 0,
            m['variance'] ?? 0,
            bar
          ].map((v) => v.toString()).toList()
        });
      }
      if (!daily && ApiService.currentUserId != null) {
        prefs = await SharedPreferences.getInstance();
        if (!mounted) return;
        final saved = jsonDecode(prefs!.getString(draftKey) ?? '{}');
        for (final r in rows) {
          if (saved[r['id']] is int) entries[r['id']] = saved[r['id']];
        }
      }
    }
    if (mounted) setState(() => busy = false);
  }

  int rank(Map r) => r['matched']
      ? 3
      : r['price'] == 0
          ? 0
          : r['sources'].length > 1
              ? 1
              : 2;
  Map<String, int> get selected => Map.fromEntries(
      entries.entries.where((e) => e.value > 0 && !excluded.contains(e.key)));
  void edit(String id, String value) {
    setState(() {
      entries[id] = int.tryParse(value) ?? 0;
      excluded.remove(id);
    });
    if (!catalog) prefs?.setString(draftKey, jsonEncode(entries));
  }

  Future<void> submit() async {
    final data = selected;
    final destination = catalog
        ? t('By counter', 'Kwa kaunta')
        : stations.firstWhere((s) => s.id == station).name;
    final pin = await BarClassic.promptPin(context,
        title: catalog
            ? t('Add products', 'Ongeza bidhaa')
            : t('Issue stock', 'Peleka kaunta'),
        subtitle:
            '$venue · $destination · ${data.length} ${t("products", "bidhaa")}${catalog ? "" : " · ${data.values.fold<int>(0, (a, b) => a + b)} ${t("units", "vipande")}"}',
        isSwahili: sheet.sw);
    if (pin == null || !mounted) return;
    setState(() {
      busy = true;
      error = '';
    });
    final res = await ApiService.stockSheet(sheet.unit,
        action: catalog ? '/catalog' : '/issue',
        body: {
          'stationId': catalog ? sheet.unit : station,
          'pin': pin,
          if (catalog) 'prices': data else 'units': data
        });
    if (!mounted) return;
    if (res['error'] != null) {
      setState(() {
        busy = false;
        error = res['error'];
      });
      return;
    }
    if (!catalog) prefs?.remove(draftKey);
    Navigator.pop(
        context,
        catalog
            ? '${t("Products added", "Bidhaa zimeongezwa")}: ${res["added"]}'
            : t('Sent. The bartender must confirm receipt.',
                'Imetumwa. Mhudumu athibitishe kupokea.'));
  }

  List<String> get headers => sheet.sw
      ? [
          'Bidhaa',
          'Pokea',
          'Toa',
          'Stoo',
          'Fungua',
          'Ingia',
          'Tumia',
          'Hasara',
          'Tofauti',
          'Kaunta'
        ]
      : [
          'Product',
          'Delivery',
          'Issued',
          'Store',
          'Open',
          'In',
          'Used',
          'Loss',
          'Variance',
          'Bar'
        ];
  Future<void> export(List<List<String>> values, bool pdf) async {
    if (!pdf) {
      await Clipboard.setData(ClipboardData(
          text: [headers, ...values]
              .map((r) => r
                  .map((v) =>
                      RegExp(r'^[=+@-]').hasMatch(v) && num.tryParse(v) == null
                          ? "'$v"
                          : v)
                  .join('\t'))
              .join('\n')));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(t('Copied. Paste into Excel.',
                'Imenakiliwa. Bandika kwenye Excel.'))));
      }
      return;
    }
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
        maxPages: 100,
        pageFormat: PdfPageFormat.a4.landscape,
        build: (_) => [
              pw.Text(
                  '$date  10:00 EAT - 10:00 EAT / All counters / Sealed units'),
              pw.TableHelper.fromTextArray(
                  headers: headers,
                  data: values,
                  cellStyle: const pw.TextStyle(fontSize: 9))
            ]));
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }

  void downloadIssueTemplate() {
    if (station == null || rows.isEmpty) return;
    final bytes = stockIssueWorkbook([
      [
        'Code',
        t('Product', 'Bidhaa'),
        t('Unit', 'Kipimo'),
        t('Available in store', 'Salio stoo'),
        t('Quantity to issue', 'Idadi ya kupeleka')
      ],
      for (final row in rows)
        [
          row['code'].toString(),
          row['name'].toString(),
          row['unit'].toString(),
          row['available'].toString(),
          ''
        ],
    ]);
    if (!downloadStockIssueTemplate(bytes) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(t('Download is available in the web portal.',
            'Pakua kupitia Portal ya web.')),
      ));
    }
  }

  Widget line(Map<String, dynamic> r) {
    final String id = r['id'];
    final qty = entries[id] ?? 0;
    final matched = r['matched'] == true;
    final editable = !catalog || r['price'] == 0;
    final invalid = !catalog && qty > r['available'];
    final details = catalog
        ? [
            r['category'],
            r['counter'],
            r['unit'],
            r['service'] ? t('Service', 'Huduma') : t('Stock', 'Stoo'),
            if (matched)
              t('Already listed', 'Ipo tayari')
            else if (editable)
              t('Check price', 'Kagua bei')
            else
              'TZS ${r["price"]}',
            if (r['sources'].length > 1) r['sources'].join(' / ')
          ].join(' · ')
        : '${r["category"]} · ${r["available"]} ${r["unit"]} → ${r["available"] - qty}';
    return Padding(
        key: ValueKey(id),
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          if (catalog && !matched && !editable)
            Checkbox(
                value: !excluded.contains(id),
                onChanged: (v) => setState(() {
                      if (v == true) {
                        excluded.remove(id);
                      } else {
                        excluded.add(id);
                      }
                    })),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(r['name'],
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(details,
                    style: TextStyle(
                        fontSize: 12, color: invalid ? Colors.red : null))
              ])),
          if (!matched && editable)
            SizedBox(
                width: 112,
                child: TextFormField(
                    initialValue: qty == 0 ? '' : qty.toString(),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(9)
                    ],
                    decoration: InputDecoration(
                        isDense: true,
                        border: const OutlineInputBorder(),
                        labelText: catalog ? 'TZS' : t('Issue', 'Toa'),
                        errorText: invalid ? t('Too many', 'Zimezidi') : null),
                    onChanged: (value) => edit(id, value)))
        ]));
  }

  Widget grid(List<String> values, {bool header = false}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      color: header ? Theme.of(context).colorScheme.secondaryContainer : null,
      child: Row(children: [
        for (int i = 0; i < values.length; i++)
          SizedBox(
              width: i == 0 ? 260 : 82,
              child: Text(values[i],
                  textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                  style:
                      TextStyle(fontWeight: header ? FontWeight.bold : null)))
      ]));

  @override
  Widget build(BuildContext context) {
    final chosen = selected;
    final alreadyAdded = rows.where((r) => r['matched'] == true).length;
    final productsToAdd = catalog ? rows.length - alreadyAdded : 0;
    final cats = rows.map((r) => r['category'] as String).toSet().toList()
      ..sort();
    final visible = rows
        .where((r) =>
            (category == null || category == r['category']) &&
            (!selectedOnly || chosen.containsKey(r['id'])) &&
            '${r["name"]} ${r["code"] ?? ""}'.toLowerCase().contains(query))
        .toList();
    final invalid = !catalog &&
        !daily &&
        (chosen.length > 40 ||
            rows.any((r) => (chosen[r['id']] ?? 0) > r['available']));
    final title = daily
        ? t('Daily stock sheet', 'Hesabu ya kila siku')
        : catalog
            ? t('Excel products', 'Bidhaa za Excel')
            : t('Issue stock', 'Peleka kaunta');
    return PopScope(
        canPop: !busy,
        child: Dialog(
            insetPadding: const EdgeInsets.all(12),
            child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: 1100, maxHeight: 780),
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge)),
                            IconButton(
                                onPressed:
                                    busy ? null : () => Navigator.pop(context),
                                icon: const Icon(Icons.close))
                          ]),
                          if (!daily && !catalog)
                            DropdownButton<String>(
                                isExpanded: true,
                                value: station,
                                hint: Text(stations.isEmpty
                                    ? t('Create a stock counter first',
                                        'Ongeza kaunta kwanza')
                                    : t('Choose counter', 'Chagua kaunta')),
                                items: [
                                  for (final s in stations)
                                    DropdownMenuItem(
                                        value: s.id, child: Text(s.name))
                                ],
                                onChanged: busy
                                    ? null
                                    : (v) {
                                        station = v;
                                        load();
                                      }),
                          if (!daily && !catalog && station != null)
                            TextButton.icon(
                              onPressed: busy || rows.isEmpty
                                  ? null
                                  : downloadIssueTemplate,
                              icon: const Icon(Icons.download_outlined),
                              label: Text(t('Download Excel template',
                                  'Pakua template ya Excel')),
                            ),
                          if (busy) const LinearProgressIndicator(),
                          if (error.isNotEmpty)
                            Text(error,
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.error)),
                          if (!busy && rows.isNotEmpty) ...[
                            if (catalog)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t(
                                        '$productsToAdd available | ${chosen.length} selected | $alreadyAdded already listed',
                                        'Bidhaa ${chosen.length} za kuongeza | $alreadyAdded zipo tayari',
                                      ),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(t(
                                      'New products start with 0 stock. Excel opening quantities are ignored; add stock later using Receive stock.',
                                      'Bidhaa mpya zitaanza na stock 0. Idadi ya mwanzo ya Excel haitatumika; ongeza stock baadaye kupitia Pokea mzigo.',
                                    )),
                                  ],
                                ),
                              ),
                            Text(daily
                                ? '$date · 10:00 – 10:00 EAT · ${t("All counters · Sealed units. Used includes bottles opened for pours.", "Kaunta zote · Chupa zilizofungwa. Matumizi yanajumuisha zilizofunguliwa.")}'
                                : catalog
                                    ? '$venue · ${rows.where((r) => r["matched"]).length} ${t("already listed. Check prices and untick unwanted items. New products start at 0 stock; Excel quantities are not imported.", "zipo tayari. Kagua bei na ondoa usizotaka. Bidhaa mpya zitaanza na stock 0; idadi ya Excel haitahamishwa.")}'
                                    : t('Enter units to send. Store stock before → after. Up to 40 lines per dispatch.',
                                        'Andika idadi. Salio kabla → baada. Bidhaa 40 kwa mara moja.')),
                            const SizedBox(height: 10),
                            Row(children: [
                              Expanded(
                                  child: TextField(
                                      controller: search,
                                      decoration: InputDecoration(
                                          prefixIcon: const Icon(Icons.search),
                                          hintText: t('Product or code',
                                              'Bidhaa au kodi'),
                                          isDense: true),
                                      onChanged: (v) => setState(() =>
                                          query = v.trim().toLowerCase()))),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: DropdownButton<String>(
                                      isExpanded: true,
                                      value: category ?? '',
                                      items: [
                                        DropdownMenuItem(
                                            value: '',
                                            child: Text(t('All categories',
                                                'Makundi yote'))),
                                        for (final c in cats)
                                          DropdownMenuItem(
                                              value: c,
                                              child: Text(c,
                                                  overflow:
                                                      TextOverflow.ellipsis))
                                      ],
                                      onChanged: (v) => setState(() =>
                                          category = v == '' ? null : v))),
                            ]),
                            if (!daily)
                              FilterChip(
                                  label: Text(
                                      '${t("Selected", "Zilizochaguliwa")} (${chosen.length})'),
                                  selected: selectedOnly,
                                  onSelected: (v) =>
                                      setState(() => selectedOnly = v)),
                            Expanded(
                                child: visible.isEmpty
                                    ? Center(
                                        child: Text(
                                            t('No matches', 'Hakuna bidhaa')))
                                    : daily
                                        ? SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: SizedBox(
                                                width: 1000,
                                                child: Column(children: [
                                                  grid(headers, header: true),
                                                  Expanded(
                                                      child: ListView.builder(
                                                          controller: scroll,
                                                          itemCount:
                                                              visible.length,
                                                          itemBuilder: (_, i) =>
                                                              grid(visible[i]
                                                                  ['values'])))
                                                ])))
                                        : ListView.separated(
                                            controller: scroll,
                                            itemCount: visible.length,
                                            separatorBuilder: (_, i) =>
                                                const Divider(height: 1),
                                            itemBuilder: (_, i) =>
                                                line(visible[i]))),
                            const Divider(),
                            if (daily)
                              Wrap(children: [
                                for (final pdf in [false, true])
                                  TextButton(
                                      onPressed: () => export(
                                          visible
                                              .map((r) =>
                                                  r['values'] as List<String>)
                                              .toList(),
                                          pdf),
                                      child: Text(pdf
                                          ? 'PDF'
                                          : t('Copy to Excel',
                                              'Nakili kwa Excel')))
                              ])
                            else
                              FilledButton(
                                  onPressed:
                                      invalid || chosen.isEmpty ? null : submit,
                                  child: Text(catalog
                                      ? '${t("Add selected products", "Ongeza bidhaa zilizochaguliwa")} (${chosen.length}) - 0 stock'
                                      : '${t("Send to counter", "Peleka kaunta")} (${chosen.length})')),
                          ] else if (!busy && station != null && error.isEmpty)
                            Text(t(
                                'No stock products yet', 'Hakuna bidhaa bado'))
                        ])))));
  }
}
