import 'package:flutter/foundation.dart' show kIsWeb;
import 'sheet_stub.dart' if (dart.library.js_interop) 'sheet_web.dart';
import 'product_sheet.dart';
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';

List<Map<String, dynamic>> parseBottles(String input, bool sw) {
  final rows = <Map<String, dynamic>>[];
  final seen = <String>{};
  final lines = input.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].replaceAll('\r', '');
    if (line.trim().isEmpty) continue;
    final c = line
        .split(line.contains('\t') ? '\t' : ',')
        .map((v) => v.trim())
        .toList();
    if (c.join('|') == columns.join('|') ||
        (c.length == 6 &&
            c.first.toLowerCase() == 'code' &&
            c[1].toLowerCase() == 'name')) {
      continue;
    }
    final bad = FormatException(
        (sw ? 'Hakiki mstari ' : 'Check row ') + (i + 1).toString());
    if (rows.length >= 50) {
      throw FormatException(sw ? 'Mwisho bidhaa 50' : 'Maximum 50 products');
    }
    if (c.length == 6 && int.tryParse(c[3]) != null) {
      if (!seen.add('old:${c.first.toUpperCase()}')) throw bad;
      c.removeAt(0);
      c.insert(2, 'Unit');
      c.insert(3, 'BTL');
      c.add(c.removeAt(4));
    }
    if (c.length < 6 || c.length > 11 || c.take(6).any((v) => v.isEmpty)) {
      throw bad;
    }
    while (c.length < 11) {
      c.add('');
    }
    int number(int index, [int fallback = 0]) {
      if (c[index].isEmpty) return fallback;
      final n = num.tryParse(c[index]);
      if (n == null || !n.isFinite || n < 0 || n > 999999999 || n != n.toInt()) {
        throw bad;
      }
      return n.toInt();
    }

    final type = ['Unit', 'Tot', 'Portion', 'Service']
        .where((v) => v.toLowerCase() == c[2].toLowerCase())
        .firstOrNull;
    final price = number(4),
        ml = number(6),
        pack = number(7, 1),
        tots = number(8),
        totPrice = number(9);
    if (type == null ||
        price == 0 ||
        ml > 100000 ||
        pack < 1 ||
        pack > 10000 ||
        tots > 1000 ||
        (type == 'Tot' && (ml == 0 || tots == 0 || totPrice == 0)) ||
        !['', 'yes', 'no'].contains(c[10].toLowerCase()) ||
        (type != 'Unit' && c[10].toLowerCase() == 'yes')) {
      throw bad;
    }
    if (!seen.add([c[0], c[3], ml].join('|').toUpperCase())) {
      throw FormatException('Duplicate / Imerudiwa • ${c[0]}');
    }
    rows.add({
      'name': c[0],
      'category': c[1],
      'type': type,
      'unit': c[3],
      'priceTzs': price,
      'costPriceTzs': number(5),
      'volumeMl': ml,
      'pack': pack,
      'tots': tots,
      'totPrice': totPrice,
      'returnBottle': c[10].toLowerCase() == 'yes'
    });
  }
  if (rows.isEmpty) {
    throw FormatException(sw ? 'Bandika bidhaa' : 'Paste products');
  }
  return rows;
}

class BulkBottles extends StatefulWidget {
  final String unit;
  final bool sw;
  final List<BarStationModel> stations;
  const BulkBottles(
      {super.key,
      required this.unit,
      required this.sw,
      required this.stations});
  @override
  State<BulkBottles> createState() => _BulkState();
}

class _BulkState extends State<BulkBottles> {
  final input = TextEditingController(), pin = TextEditingController();
  String? station, error;
  bool busy = false;
  List<Map<String, dynamic>>? rows;
  @override
  void dispose() {
    input.dispose();
    pin.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final sw = widget.sw;
    if (station == null) {
      setState(() => error = sw ? 'Chagua kaunta' : 'Select counter');
      return;
    }
    if (rows == null) {
      try {
        final data = parseBottles(input.text, sw);
        setState(() {
          rows = data;
          error = null;
        });
      } on FormatException catch (e) {
        setState(() => error = e.message);
      }
      return;
    }
    if (pin.text.isEmpty) {
      setState(() => error = sw ? 'Weka PIN' : 'Enter PIN');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final result =
        await ApiService.importBottles(widget.unit, station!, rows!, pin.text);
    if (!mounted) return;
    pin.clear();
    setState(() {
      busy = false;
      error = result;
    });
    if (result == null) Navigator.pop(context, rows!.length);
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.sw;
    return PopScope(
        canPop: !busy,
        child: AlertDialog(
            scrollable: true,
            title: Text(sw ? 'Ongeza bidhaa nyingi' : 'Bulk add products'),
            content: SizedBox(
                width: 520,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.stations.isEmpty)
                        Text(sw
                            ? 'Sajili kaunta kwanza'
                            : 'Register a counter first'),
                      DropdownButton<String>(
                          isExpanded: true,
                          value: station,
                          hint: Text(sw ? 'Chagua kaunta' : 'Choose counter'),
                          items: [
                            for (final s in widget.stations)
                              DropdownMenuItem(value: s.id, child: Text(s.name))
                          ],
                          onChanged: rows != null
                              ? null
                              : (v) => setState(() => station = v)),
                      Text(sw
                          ? 'Kodi zinatengenezwa moja kwa moja • Stoo inaanza 0'
                          : 'Automatic codes • Opening stock 0'),
                      if (rows == null) ...[
                        if (kIsWeb) ...[
                          OutlinedButton.icon(
                              onPressed: downloadTemplate,
                              icon: const Icon(Icons.download),
                              label: Text(sw
                                  ? 'Pakua Excel'
                                  : 'Download Excel template')),
                          FilledButton.icon(
                              icon: const Icon(Icons.upload_file),
                              label: Text(sw ? 'Pakia Excel' : 'Upload Excel'),
                              onPressed: () {
                                void fail() {
                                  if (mounted) {
                                    setState(() => error = sw
                                        ? 'Tumia faili la mfano (.xlsx), chini ya MB 2'
                                        : 'Use the .xlsx template under 2 MB');
                                  }
                                }

                                pickSheet((bytes) {
                                  if (!mounted) return;
                                  try {
                                    input.clear(); input.text = readSheet(bytes);
                                    if (station != null) {
                                      submit();
                                    } else {
                                      setState(() => error = sw
                                          ? 'Chagua kaunta kisha hakiki'
                                          : 'Select counter then review');
                                    }
                                  } on FormatException catch (e) {
                                    setState(() => error = e.message);
                                  }
                                }, fail);
                              }),
                        ],
                        Text(sw
                            ? 'Jaza Products pekee, mistari 1–50. Au bandika hapa.'
                            : 'Fill Products only, 1–50 rows. Or paste below.'),
                        const SelectableText(
                            'Name, Category, Type, Unit, Sale TZS, Cost TZS'),
                        TextField(
                            controller: input,
                            minLines: 4,
                            maxLines: 8,
                            decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                hintText:
                                    'Chips,Food,Portion,PLATE,5000,2000')),
                      ] else ...[
                        Text(
                            rows!.length.toString() +
                                (sw ? ' bidhaa' : ' products'),
                            style: Theme.of(context).textTheme.titleMedium),
                        SizedBox(
                            height: 180,
                            child: ListView(children: [
                              for (final r in rows!)
                                ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                        [r['name'], r['unit']].join(' · ')),
                                    subtitle: Text([
                                      r['category'],
                                      r['type'],
                                      '${r['volumeMl']} ml',
                                      (sw ? 'Gharama ' : 'Cost ') +
                                          r['costPriceTzs'].toString()
                                    ].join(' · ')),
                                    trailing: Text('${r['priceTzs']} TZS'))
                            ])),
                        TextField(
                            controller: pin,
                            enabled: !busy,
                            obscureText: true,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'PIN')),
                      ],
                      if (error != null)
                        Text(error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      if (busy) const LinearProgressIndicator(),
                    ])),
            actions: [
              TextButton(
                  onPressed: busy
                      ? null
                      : () {
                          if (rows == null) {
                            Navigator.pop(context);
                          } else {
                            pin.clear();
                            setState(() {
                              rows = null;
                              error = null;
                            });
                          }
                        },
                  child: Text(rows == null
                      ? (sw ? 'Funga' : 'Close')
                      : (sw ? 'Hariri' : 'Edit'))),
              FilledButton(
                  onPressed: busy || widget.stations.isEmpty ? null : submit,
                  child: Text(rows == null
                      ? (sw ? 'Hakiki' : 'Review')
                      : (sw ? 'Hifadhi' : 'Save'))),
            ]));
  }
}
