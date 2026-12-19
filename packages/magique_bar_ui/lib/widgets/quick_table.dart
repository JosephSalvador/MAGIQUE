import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';

class QuickTable extends StatefulWidget {
  const QuickTable(
      {super.key,
      required this.zone,
      required this.sw,
      required this.open,
      required this.start,
      required this.page,
      this.showPagination = true});
  final VenueZoneModel zone;
  final bool sw;
  final ValueChanged<VenueTableModel> open;
  final int start;
  final ValueChanged<int> page;
  final bool showPagination;
  static const size = 24;
  @override
  State<QuickTable> createState() => _QuickTableState();
}

class _QuickTableState extends State<QuickTable> {
  final input = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> find() async {
    if (busy) return;
    final n = int.tryParse(input.text) ?? 0;
    final sw = widget.sw;
    if (n < 1) {
      setState(() =>
          error = sw ? 'Andika namba kuanzia 1' : 'Enter a positive number');
      return;
    }
    final zone = widget.zone;
    final matches = zone.tables
        .where((t) => int.tryParse(t.label.split('-').last) == n)
        .toList();
    if (matches.length > 1) {
      final picked = await showModalBottomSheet<VenueTableModel>(
          context: context,
          builder: (ctx) => SafeArea(
                  child: ListView(shrinkWrap: true, children: [
                for (final t in matches)
                  ListTile(
                      title: Text(t.label), onTap: () => Navigator.pop(ctx, t))
              ])));
      if (mounted && picked != null) widget.open(picked);
      return;
    }
    if (matches.isNotEmpty) {
      widget.open(matches.first);
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final result =
        await ApiService.addSingleBarTable(venueZoneId: zone.id, number: n);
    if (!mounted) return;
    setState(() => busy = false);
    if (result['success'] == true && result['data'] is Map<String, dynamic>) {
      widget.open(
          VenueTableModel.fromJson(result['data'] as Map<String, dynamic>));
    } else {
      setState(() => error = sw
          ? 'Imeshindikana. Sasisha meza au angalia zamu na mtandao.'
          : 'Refresh tables or check shift and network.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.zone.tables.length;
    final offset = widget.start;
    final sw = widget.sw;
    return Column(children: [
      Row(children: [
        Expanded(
            child: TextField(
                controller: input,
                enabled: !busy,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.go,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(9)
                ],
                onSubmitted: (_) => find(),
                decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.table_restaurant_rounded),
                    labelText: sw ? 'Namba ya meza' : 'Table number',
                    border: const OutlineInputBorder()))),
        const SizedBox(width: 8),
        FilledButton(
            onPressed: busy ? null : find,
            style: FilledButton.styleFrom(
                minimumSize: const Size(80, 52),
                backgroundColor: const Color(0xff00695c),
                foregroundColor: Colors.white),
            child: busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(sw ? 'Fungua' : 'Open')),
      ]),
      if (error != null)
        Text(error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
      if (widget.showPagination && count > QuickTable.size)
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
              tooltip: sw ? 'Nyuma' : 'Previous',
              onPressed: offset == 0
                  ? null
                  : () => widget.page(offset - QuickTable.size),
              icon: const Icon(Icons.chevron_left)),
          Text(
              '${offset + 1} – ${(offset + QuickTable.size).clamp(0, count)} / $count'),
          IconButton(
              tooltip: sw ? 'Mbele' : 'Next',
              onPressed: offset + QuickTable.size >= count
                  ? null
                  : () => widget.page(offset + QuickTable.size),
              icon: const Icon(Icons.chevron_right)),
        ]),
    ]);
  }
}
