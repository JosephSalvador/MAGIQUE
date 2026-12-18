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
    if (rows.isEmpty &&
        c.length == 6 &&
        ['code', 'kodi'].contains(c.first.toLowerCase()) &&
        ['name', 'jina'].contains(c[1].toLowerCase())) {
      continue;
    }
    if (rows.length >= 50) {
      throw FormatException(sw ? 'Mwisho bidhaa 50' : 'Maximum 50 products');
    }
    final bad = FormatException(
        (sw ? 'Hakiki mstari ' : 'Check row ') + (i + 1).toString());
    if (c.length != 6 ||
        c.any((v) => v.isEmpty) ||
        c[0].length > 64 ||
        c[1].length > 120 ||
        c[2].length > 80) {
      throw bad;
    }
    final ml = int.tryParse(c[3]) ?? 0,
        price = int.tryParse(c[4]) ?? 0,
        cost = int.tryParse(c[5]) ?? -1;
    if (ml < 1 ||
        ml > 100000 ||
        price < 1 ||
        price > 999999999 ||
        cost < 0 ||
        cost > 999999999) {
      throw bad;
    }
    if (!seen.add(c[0].toUpperCase())) {
      throw FormatException(
          (sw ? 'Namba imerudiwa ' : 'Duplicate code ') + c[0]);
    }
    rows.add({
      'code': c[0],
      'name': c[1],
      'category': c[2],
      'volumeMl': ml,
      'priceTzs': price,
      'costPriceTzs': cost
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
            title:
                Text(sw ? 'Ongeza vinywaji vya chupa' : 'Add bottled drinks'),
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
                          ? 'Chupa nzima • Stoo inaanza 0 • Bila kurejesha chupa'
                          : 'Whole bottles • Zero opening stock • No bottle returns'),
                      const SizedBox(height: 12),
                      if (rows == null) ...[
                        Text(sw
                            ? 'Bandika kutoka Excel (1–50). Bei kwa TZS bila koma.'
                            : 'Paste 1–50 rows from Excel. TZS without thousands separators.'),
                        SelectableText(sw
                            ? 'Kodi, Jina, Aina, ml, Bei ya kuuza, Gharama'
                            : 'Code, Name, Category, ml, Sale price, Cost'),
                        TextField(
                            controller: input,
                            minLines: 4,
                            maxLines: 8,
                            decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                hintText: 'S01,Serengeti,Beer,500,4000,2500')),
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
                                        [r['code'], r['name']].join(' · ')),
                                    subtitle: Text([
                                      r['category'],
                                      '${r['volumeMl']} ml',
                                      (sw ? 'Gharama ' : 'Cost ') +
                                          r['costPriceTzs'].toString()
                                    ].join(' · ')),
                                    trailing:
                                        Text('${r['priceTzs']} TZS'))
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
