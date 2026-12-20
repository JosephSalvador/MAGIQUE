import 'package:flutter/material.dart';

import 'package:magique_core/core/models/bar_models.dart';

import 'package:magique_core/core/services/api_service.dart';

class MeasuredStockControl extends StatelessWidget {
  final BarWorkspaceSnapshot snapshot;

  final bool sw;

  final bool serviceOnly;

  final Future<void> Function() refresh;

  const MeasuredStockControl(
      {super.key,
      required this.snapshot,
      required this.sw,
      required this.refresh,
      this.serviceOnly = false});

  String t(String a, String b) => sw ? a : b;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        icon: const Icon(Icons.scale_outlined),
        label: Text(t('Stoo ya vipimo', 'Measured stock')),
        onPressed: snapshot.businessUnitId == null
            ? null
            : () async {
                final saved = await showDialog<bool>(
                    context: context,
                    builder: (_) => _MeasuredStockDialog(
                        snapshot: snapshot, sw: sw, serviceOnly: serviceOnly));

                if (saved == true) await refresh();
              },
      );
}

class _MeasuredStockDialog extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;

  final bool sw, serviceOnly;

  const _MeasuredStockDialog(
      {required this.snapshot, required this.sw, required this.serviceOnly});

  @override
  State<_MeasuredStockDialog> createState() => _MeasuredStockDialogState();
}

class _MeasuredStockDialogState extends State<_MeasuredStockDialog> {
  String action = 'receive', measure = 'KG';

  String? source, menu, error;

  bool busy = false;

  final name = TextEditingController(),
      qty = TextEditingController(),
      cost = TextEditingController(),
      pin = TextEditingController();

  String t(String a, String b) => widget.sw ? a : b;

  @override
  void initState() {
    super.initState();
    if (widget.serviceOnly) action = 'service';
  }

  @override
  void dispose() {
    name.dispose();
    qty.dispose();
    cost.dispose();
    pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final materials =
        widget.snapshot.products.where((p) => p.isStockMaterial).toList();

    final menus = widget.snapshot.products
        .where((p) => p.isPortion && !p.isStockMaterial)
        .toList();

    final selected = materials.where((p) => p.id == source).firstOrNull;

    final actions = <String, String>{
      'receive': t('Pokea stoo kuu', 'Receive to main store'),
      'issue': t('Toa kwenda jikoni', 'Issue to kitchen'),
      'link': t('Unganisha sahani', 'Link menu item'),
      'create': t('Ongeza malighafi', 'Add material'),
      'service': t('Ipo / Imeisha', 'Available / Sold out')
    };

    if (widget.serviceOnly) actions.removeWhere((k, _) => k != 'service');

    return AlertDialog(
      title: Text(t('Stoo ya vipimo', 'Measured stock')),
      content: SizedBox(
          width: 430,
          child: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                DropdownButtonFormField<String>(
                    value: action,
                    decoration:
                        InputDecoration(labelText: t('Hatua', 'Action')),
                    items: [
                      for (final e in actions.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value))
                    ],
                    onChanged: busy
                        ? null
                        : (v) => setState(() {
                              action = v!;
                              menu = null;
                              error = null;
                            })),
                const SizedBox(height: 10),
                if (action == 'create') ...[
                  TextField(
                      controller: name,
                      decoration: InputDecoration(
                          labelText: t('Jina la malighafi', 'Material name'))),
                  DropdownButtonFormField<String>(
                      value: measure,
                      items: [
                        for (final m in ['KG', 'L', 'PCS', 'QUARTER'])
                          DropdownMenuItem(value: m, child: Text(m))
                      ],
                      onChanged: (v) => setState(() => measure = v!)),
                ] else if (action == 'service') ...[
                  DropdownButtonFormField<String>(
                      value: menu,
                      isExpanded: true,
                      decoration: InputDecoration(
                          labelText: t('Chagua huduma', 'Select service')),
                      items: [
                        for (final p in menus.where((p) =>
                            !widget.serviceOnly || p.unitType == 'SERVICE'))
                          DropdownMenuItem(value: p.id, child: Text(p.name))
                      ],
                      onChanged: (v) => setState(() => menu = v)),
                  DropdownButtonFormField<String>(
                      value: measure == 'IPO' ? 'IPO' : 'IMEISHA',
                      items: [
                        DropdownMenuItem(
                            value: 'IPO', child: Text(t('Ipo', 'Available'))),
                        DropdownMenuItem(
                            value: 'IMEISHA',
                            child: Text(t('Imeisha', 'Sold out')))
                      ],
                      onChanged: (v) => setState(() => measure = v!)),
                ] else ...[
                  DropdownButtonFormField<String>(
                      value: selected?.id,
                      isExpanded: true,
                      decoration: InputDecoration(
                          labelText: t('Malighafi', 'Material')),
                      items: [
                        for (final p in materials)
                          DropdownMenuItem(value: p.id, child: Text(p.name))
                      ],
                      onChanged: (v) => setState(() => source = v)),
                  if (action == 'link')
                    DropdownButtonFormField<String>(
                        value: menu,
                        isExpanded: true,
                        decoration: InputDecoration(
                            labelText: t('Sahani / bidhaa', 'Menu item')),
                        items: [
                          for (final p in menus)
                            DropdownMenuItem(value: p.id, child: Text(p.name))
                        ],
                        onChanged: (v) => setState(() => menu = v)),
                  TextField(
                      controller: qty,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                          labelText: action == 'link'
                              ? t('Kiasi kwa sahani moja',
                                  'Amount per menu item')
                              : t('Kiasi', 'Quantity'),
                          suffixText: selected == null
                              ? ''
                              : selected.unitType == 'G'
                                  ? 'kg'
                                  : selected.unitType == 'ML'
                                      ? 'L'
                                      : selected.unitType == 'QTR'
                                          ? 'whole (0.25 = ¼)'
                                          : 'pcs')),
                  if (action == 'receive')
                    TextField(
                        controller: cost,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                            labelText: t('Gharama yote TZS',
                                'Total purchase cost TZS'))),
                ],
                if (action == 'create' ||
                    action == 'link' ||
                    (action == 'service' && !widget.serviceOnly))
                  TextField(
                      controller: pin,
                      obscureText: true,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'PIN')),
                if (error != null)
                  Text(error!, style: const TextStyle(color: Colors.red)),
              ]))),
      actions: [
        TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(t('Ghairi', 'Cancel'))),
        FilledButton(
            onPressed: busy ? null : () => save(selected),
            child: Text(busy ? 'â€¦' : t('Hifadhi', 'Save')))
      ],
    );
  }

  Future<void> save(BarCatalogItem? selected) async {
    final amount = double.tryParse(qty.text.trim()) ?? 0;

    final totalCost = double.tryParse(cost.text.trim()) ?? 0;

    final factor = selected?.unitsPerCrate ?? 1;

    if (action == 'service') {
      if (menu == null) {
        setState(() => error = t('Chagua huduma', 'Select service'));
        return;
      }
    } else if ((action == 'create' && name.text.trim().isEmpty) ||
        (action != 'create' &&
            (selected == null ||
                amount <= 0 ||
                (amount * factor - (amount * factor).round()).abs() >
                    0.00001)) ||
        (action == 'receive' && totalCost <= 0) ||
        (action == 'link' && menu == null)) {
      setState(() => error =
          t('Hakiki taarifa na kipimo.', 'Check the inputs and units.'));
      return;
    }

    setState(() {
      busy = true;
      error = null;
    });

    final res =
        await ApiService.measuredStock(widget.snapshot.businessUnitId!, {
      'action': action,
      'sourceId': source,
      'menuId': menu,
      'name': name.text.trim(),
      'measure': measure,
      'quantity': action == 'service' ? (measure == 'IPO' ? 1 : 0) : amount,
      'cost': totalCost,
      'unitsPerSale': (amount * factor).round(),
      'pin': pin.text,
    });

    if (!mounted) return;

    if (res['success'] == true) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        busy = false;
        error = res['error'].toString();
      });
    }
  }
}
