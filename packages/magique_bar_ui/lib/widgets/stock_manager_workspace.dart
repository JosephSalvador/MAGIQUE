import 'stock_count_review.dart';
import 'prepared_food_stock.dart';
import 'product_catalog_workspace.dart';
import 'mypos_stock_sheet_view.dart';
import 'stock_spoilages_and_swap.dart';
import 'dart:math';
import 'stock_emergency_control.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/utils/slip_file_picker.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import '../bar_ui_kit.dart';
import 'reference_pos_style.dart';
import 'measured_stock_control.dart';

class StockManagerWorkspace extends StatefulWidget {
  final Future<void> Function(BarCatalogItem)? editPrice;
  final Future<void> Function()? addProduct;
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  final bool transferPinRequired;
  final bool canApproveStock;
  final Future<void> Function() refresh;
  final void Function(String message, {bool isError}) notify;
  const StockManagerWorkspace(
      {super.key,
      required this.snapshot,
      required this.sw,
      this.transferPinRequired = false,
      this.canApproveStock = false,
      required this.refresh,
      required this.notify, this.editPrice, this.addProduct});
  @override
  State<StockManagerWorkspace> createState() => _StockManagerWorkspaceState();
}

class _StockDraft {
  final qty = TextEditingController(text: '1'), cost = TextEditingController();
  int factor = 1;
  void dispose() {
    qty.dispose();
    cost.dispose();
  }
}

class _StockManagerWorkspaceState extends State<StockManagerWorkspace> {
  int tab = 0;
  String? category, productId, destination;
  String search = '';
  final supplier = TextEditingController();
  final searchCtrl = TextEditingController();
  final receive = <String, _StockDraft>{}, issue = <String, _StockDraft>{};
  final physical = <String, TextEditingController>{};
  PickedSlipFile? attachment;
  bool busy = false;
  String? error;
  String? issueRequest;
  final List<List<String>> issuedHistory = [];
  String t(String a, String b) => widget.sw ? a : b;
  List<BarCatalogItem> get products => widget.snapshot.products;
  BarCatalogItem item(String id) => products.firstWhere((p) => p.id == id);
  String money(num n) => BarBill.money(n);
  String newId() {
    final r = Random.secure();
    return [8, 4, 4, 4, 12]
        .map((n) =>
            List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join())
        .join('-');
  }

  @override
  void dispose() {
    supplier.dispose();
    searchCtrl.dispose();
    for (final d in [...receive.values, ...issue.values]) {
      d.dispose();
    }
    for (final c in physical.values) {
      c.dispose();
    }
    super.dispose();
  }

  double units(_StockDraft d) => (double.tryParse(d.qty.text) ?? 0) * d.factor;
  Widget table<T>(String title, List<T> rows, List<String> headers,
          List<String> Function(T) values,
          {List<MagiqueTableColumn<T>>? columns}) =>
      MagiqueDataTable<T>(
          items: rows,
          itemId: (r) => rows.indexOf(r).toString(),
          title: title,
          isSwahili: widget.sw,
          initialPageSize: 10,
          availablePageSizes: const [10, 25, 50],
          showDensityToggle: false,
          searchMatcher: (r, q) =>
              values(r).join(' ').toLowerCase().contains(q.toLowerCase()),
          columns: columns ??
              [
                for (var i = 0; i < headers.length; i++)
                  MagiqueTableColumn<T>(
                      id: 'c$i',
                      label: headers[i],
                      cellBuilder: (_, r) => Text(values(r)[i]))
              ]);
  Future<T?> _showSearchPicker<T>({
    required String title,
    required String hintText,
    required List<T> items,
    required T? current,
    required String Function(T) labelOf,
    String Function(T)? searchTextOf,
    String? Function(T)? trailingOf,
    bool includeAllOption = false,
    String? allLabel,
  }) async {
    String query = '';
    final ctrl = TextEditingController();
    final result = await showDialog<({bool selected, T? value})>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDlg) {
          final q = query.trim().toLowerCase();
          final matches = q.isEmpty
              ? items
              : items.where((item) {
                  final text = (searchTextOf?.call(item) ?? labelOf(item))
                      .toLowerCase();
                  return text.contains(q);
                }).toList();
          return Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460, maxHeight: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: ReferencePos.navy,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(dialogCtx),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: TextField(
                      controller: ctrl,
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: hintText,
                        prefixIcon: const Icon(Icons.search, size: 18),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () {
                                  ctrl.clear();
                                  setDlg(() => query = '');
                                },
                              ),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onChanged: (v) => setDlg(() => query = v),
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: matches.isEmpty && !includeAllOption
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              t('Hakuna matokeo.', 'No matching items.'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: ReferencePos.muted,
                                fontSize: 13,
                              ),
                            ),
                          )
                        : ListView(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            children: [
                              if (includeAllOption && q.isEmpty)
                                ListTile(
                                  dense: true,
                                  title: Text(
                                    allLabel ?? t('Zote', 'All'),
                                    style: TextStyle(
                                      fontWeight: current == null
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  trailing: current == null
                                      ? const Icon(Icons.check,
                                          size: 18, color: ReferencePos.navy)
                                      : null,
                                  onTap: () => Navigator.pop(
                                      dialogCtx, (selected: true, value: null)),
                                ),
                              for (final item in matches)
                                ListTile(
                                  dense: true,
                                  selected: current == item,
                                  title: Text(
                                    labelOf(item),
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: current == item
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                  trailing: trailingOf != null
                                      ? Text(
                                          trailingOf(item) ?? '',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: ReferencePos.muted,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        )
                                      : (current == item
                                          ? const Icon(Icons.check,
                                              size: 18,
                                              color: ReferencePos.navy)
                                          : null),
                                  onTap: () => Navigator.pop(dialogCtx,
                                      (selected: true, value: item)),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    ctrl.dispose();
    if (result == null || !result.selected) return current;
    return result.value;
  }

  Widget _pickerField({
    required String label,
    required String displayText,
    required bool enabled,
    required VoidCallback onTap,
    bool isEmpty = false,
  }) =>
      InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: InputDecorator(
          isEmpty: isEmpty,
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.arrow_drop_down),
          ),
          child: Text(
            displayText,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              color: isEmpty ? ReferencePos.muted : ReferencePos.navy,
              fontWeight: isEmpty ? FontWeight.w400 : FontWeight.w600,
            ),
          ),
        ),
      );

  Widget controls() => Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: LayoutBuilder(builder: (_, c) {
        final categoryList = products
            .map((p) => p.category)
            .where((name) => name.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();
        final searchField = TextField(
            controller: searchCtrl,
            decoration: InputDecoration(
                hintText: t('Tafuta bidhaa (mf. Safari, Sato, Mbuzi)...',
                    'Search products...'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: search.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () {
                          searchCtrl.clear();
                          setState(() => search = '');
                        })),
            onChanged: (v) => setState(() => search = v.toLowerCase()));
        final categoryPicker = _pickerField(
          label: t('Kategoria', 'Category'),
          displayText: category ?? t('Zote', 'All'),
          enabled: true,
          onTap: () async {
            final picked = await _showSearchPicker<String>(
              title: t('Chagua Kategoria', 'Select Category'),
              hintText: t('Tafuta kategoria...', 'Search category...'),
              items: categoryList,
              current: category,
              labelOf: (name) => name,
              includeAllOption: true,
              allLabel: t('Zote', 'All'),
            );
            if (mounted) setState(() => category = picked);
          },
        );
        return c.maxWidth < 700
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  searchField,
                  const SizedBox(height: 12),
                  categoryPicker,
                ])
            : Row(children: [
                Expanded(flex: 3, child: searchField),
                const SizedBox(width: 14),
                Expanded(flex: 2, child: categoryPicker),
              ]);
      }));
  num saleStock(BarCatalogItem p) => p.isPortion ? (p.availablePortions ?? 0) : p.counterSealedUnits;
  Widget overview() {
    final visible = products
        .where((p) =>
            (category == null || p.category == category) &&
            ('${p.name} ${p.code}').toLowerCase().contains(search))
        .toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ReferencePos.responsiveRow([
        ReferencePos.metric(
            t('Jumla ya Bidhaa', 'Total Products'), '${products.length}',
            icon: Icons.inventory_2_outlined, color: ReferencePos.blue),
        ReferencePos.metric(t('Zinazokaribia Kuisha', 'Running Low'),
            '${products.where((p) => p.needsRestock && saleStock(p) > 0).length}',
            icon: Icons.warning_amber, color: ReferencePos.amber),
        ReferencePos.metric(t('Zilizoisha (0)', 'Out of Stock'),
            '${products.where((p) => saleStock(p) <= 0).length}',
            icon: Icons.block, color: ReferencePos.red),
        ReferencePos.metric(
            t('Thamani ya Stoo (TZS)', 'Stock Value (TZS)'),
            money(products.fold<num>(
                0, (v, p) => v + p.mainStoreUnits * p.costPriceTzs)),
            icon: Icons.payments_outlined,
            color: ReferencePos.green),
      ]),
      const SizedBox(height: 18),
      ReferencePos.card(Column(children: [
        controls(),
        table<BarCatalogItem>(
            '',
            visible,
            [
              t('BIDHAA', 'PRODUCT'),
              t('KATEGORIA', 'CATEGORY'),
              t('KIPIMO', 'UNIT'),
              t('STOO KUU', 'MAIN STORE'),
              t('KAUNTA / JIKONI', 'COUNTER / KITCHEN'),
              t('HALI / UDHIBITI', 'STATUS')
            ],
            (p) => [
                  p.name,
                  p.category,
                  p.unitType,
                  p.mainStoreFormatted,
                  p.counterStockFormatted,
                  saleStock(p) <= 0
                      ? t('Imeisha', 'Sold out')
                      : t('Sawa', 'Available')
                ],
            columns: [
              MagiqueTableColumn<BarCatalogItem>(
                  id: 'name',
                  label: t('BIDHAA', 'PRODUCT'),
                  cellBuilder: (_, p) => Text(p.name,
                      style: const TextStyle(fontWeight: FontWeight.w800))),
              MagiqueTableColumn<BarCatalogItem>(
                  id: 'cat',
                  label: t('KATEGORIA', 'CATEGORY'),
                  cellBuilder: (_, p) =>
                      ReferencePos.badge(p.category, ReferencePos.muted)),
              MagiqueTableColumn<BarCatalogItem>(
                  id: 'unit',
                  label: t('KIPIMO', 'UNIT'),
                  cellBuilder: (_, p) => Text(p.unitType)),
              MagiqueTableColumn<BarCatalogItem>(
                  id: 'main',
                  label: t('STOO KUU', 'MAIN STORE'),
                  cellBuilder: (_, p) => Text(p.mainStoreFormatted,
                      style: const TextStyle(fontWeight: FontWeight.w800))),
              MagiqueTableColumn<BarCatalogItem>(
                  id: 'counter',
                  label: t('KAUNTA / JIKONI', 'COUNTER / KITCHEN'),
                  cellBuilder: (_, p) => Text(p.counterStockFormatted)),
              MagiqueTableColumn<BarCatalogItem>(
                  id: 'status',
                  label: t('HALI / UDHIBITI', 'STATUS'),
                  cellBuilder: (_, p) => ReferencePos.badge(
                      saleStock(p) <= 0
                          ? t('Imeisha', 'Sold out')
                          : p.needsRestock
                              ? t('Chini', 'Low')
                              : t('Sawa', 'Available'),
                      saleStock(p) <= 0
                          ? ReferencePos.red
                          : p.needsRestock
                              ? ReferencePos.amber
                              : ReferencePos.green)),
            ]),
      ])),
    ]);
  }

  Widget form(bool receiving) {
    final drafts = receiving ? receive : issue;
    final title = receiving
        ? t('Ingiza Mzigo Mpya (Stoo Kuu)', 'Receive New Stock (Main Store)')
        : t('Toa Mzigo Kutoka Stoo Kuu kwenda Kaunta / Jikoni',
            'Transfer Stock to Counter / Kitchen');
    final selected = productId == null
        ? null
        : products.where((p) => p.id == productId).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ReferencePos.card(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ReferencePos.heading(title,
            trailing: ReferencePos.badge(
                receiving ? 'Manunuzi / Receiving' : 'Stock Transfer',
                receiving ? ReferencePos.blue : ReferencePos.amber)),
        Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                      builder: (_, c) =>
                          Wrap(spacing: 14, runSpacing: 14, children: [
                            SizedBox(
                                width: c.maxWidth < 650
                                    ? c.maxWidth
                                    : c.maxWidth * .55,
                                child: _pickerField(
                                  label: t(
                                      'Chagua Bidhaa (Salio la Stoo Kuu)',
                                      'Choose Product (Main Store Balance)'),
                                  displayText: selected == null
                                      ? t('Bonyeza kutafuta bidhaa...',
                                          'Tap to search product...')
                                      : '${selected.name} — ${selected.mainStoreFormatted}',
                                  isEmpty: selected == null,
                                  enabled: !busy,
                                  onTap: () async {
                                    final picked =
                                        await _showSearchPicker<BarCatalogItem>(
                                      title: t('Chagua Bidhaa', 'Select Product'),
                                      hintText: t(
                                          'Tafuta bidhaa (jina au kodi)...',
                                          'Search product (name or code)...'),
                                      items: products,
                                      current: selected,
                                      labelOf: (p) => p.name,
                                      searchTextOf: (p) =>
                                          '${p.name} ${p.code} ${p.category}',
                                      trailingOf: (p) => p.mainStoreFormatted,
                                    );
                                    if (mounted && picked != null) {
                                      setState(() => productId = picked.id);
                                    }
                                  },
                                )),
                            if (receiving)
                              SizedBox(
                                  width: c.maxWidth < 650
                                      ? c.maxWidth
                                      : c.maxWidth * .38,
                                  child: TextField(
                                      controller: supplier,
                                      enabled: !busy,
                                      decoration: InputDecoration(
                                          labelText: t('Msambazaji / Soko',
                                              'Supplier / Market'))))
                            else
                              SizedBox(
                                  width: c.maxWidth < 650
                                      ? c.maxWidth
                                      : c.maxWidth * .38,
                                  child: DropdownButtonFormField<String>(
                                      initialValue: destination,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                          labelText: t('Eneo Linapokwenda',
                                              'Destination')),
                                      items: [
                                        for (final s
                                            in widget.snapshot.stations)
                                          DropdownMenuItem(
                                              value: s.id, child: Text(s.name))
                                      ],
                                      onChanged: busy
                                          ? null
                                          : (v) =>
                                              setState(() => destination = v))),
                          ])),
                  const SizedBox(height: 12),
                  Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                          onPressed: busy || selected == null
                              ? null
                              : () => setState(() {
                                    drafts.putIfAbsent(selected.id, () {
                                      final d = _StockDraft();
                                      if (selected.costPriceTzs > 0) {
                                        d.cost.text =
                                            selected.costPriceTzs.toString();
                                      }
                                      return d;
                                    });
                                  }),
                          icon: const Icon(Icons.add),
                          label: Text(t('Ongeza Bidhaa kwenye Orodha',
                              'Add Product to List')))),
                  if (drafts.isNotEmpty)
                    SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                            headingRowColor:
                                const WidgetStatePropertyAll(Color(0xfff8fafc)),
                            columns: [
                              DataColumn(label: Text(t('BIDHAA', 'PRODUCT'))),
                              DataColumn(label: Text(t('KIPIMO', 'UNIT'))),
                              DataColumn(label: Text(t('IDADI', 'QUANTITY'))),
                              if (receiving)
                                DataColumn(
                                    label: Text(t('BEI YA KIPANDE (HIARI)',
                                        'UNIT COST (OPTIONAL)'))),
                              const DataColumn(label: Text(''))
                            ],
                            rows: [
                              for (final e in drafts.entries)
                                DataRow(cells: [
                                  DataCell(Text(item(e.key).name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700))),
                                  DataCell(DropdownButton<int>(
                                      value: e.value.factor,
                                      items: [
                                        DropdownMenuItem(
                                            value: 1,
                                            child: Text(item(e.key).unitType)),
                                        if (item(e.key).unitsPerCrate > 1)
                                          DropdownMenuItem(
                                              value: item(e.key).unitsPerCrate,
                                              child: Text(item(e.key)
                                                      .isStockMaterial
                                                  ? item(e.key).unitType == 'G'
                                                      ? 'kg'
                                                      : item(e.key).unitType ==
                                                              'ML'
                                                          ? 'L'
                                                          : t('Mzima', 'Whole')
                                                  : t('Kreti / Katoni',
                                                      'Crate / Carton'))),
                                      ],
                                      onChanged: busy
                                          ? null
                                          : (v) => setState(
                                              () => e.value.factor = v!))),
                                  DataCell(SizedBox(
                                      width: 95,
                                      child: TextField(
                                          controller: e.value.qty,
                                          enabled: !busy,
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          onChanged: (_) => setState(() {})))),
                                  if (receiving)
                                    DataCell(SizedBox(
                                        width: 130,
                                        child: TextField(
                                            controller: e.value.cost,
                                            enabled: !busy,
                                            keyboardType: const TextInputType
                                                .numberWithOptions(
                                                decimal: true),
                                            decoration: InputDecoration(
                                              hintText: t('Hiari (0)', 'Optional (0)'),
                                            ),
                                            onChanged: (_) =>
                                                setState(() {})))),
                                  DataCell(IconButton(
                                      onPressed: busy
                                          ? null
                                          : () => setState(
                                              () => drafts.remove(e.key)),
                                      icon: const Icon(Icons.delete_outline,
                                          color: ReferencePos.red))),
                                ])
                            ])),
                  if (receiving)
                    Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                            onPressed: busy
                                ? null
                                : () async {
                                    final file = await pickSupplierSlipFile();
                                    if (file != null && mounted)
                                      setState(() => attachment = file);
                                  },
                            icon: const Icon(Icons.attach_file),
                            label: Text(attachment?.fileName ??
                                t('Ambatisha risiti (hiari)',
                                    'Attach receipt (optional)')))),
                  const SizedBox(height: 18),
                  Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: ReferencePos.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: ReferencePos.border)),
                      child: Wrap(
                          spacing: 24,
                          runSpacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('${t('Bidhaa', 'Products')}: ${drafts.length}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                            if (receiving)
                              Text(
                                  '${t('Jumla ya Gharama', 'Total Cost')}: TZS ${money(drafts.entries.fold<num>(0, (v, e) => v + units(e.value) * (double.tryParse(e.value.cost.text) ?? 0)))}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: ReferencePos.green)),
                            FilledButton.icon(
                                style: FilledButton.styleFrom(
                                    backgroundColor: receiving
                                        ? ReferencePos.green
                                        : ReferencePos.amber),
                                onPressed: busy || drafts.isEmpty
                                    ? null
                                    : () => submit(receiving),
                                icon: Icon(receiving
                                    ? Icons.check
                                    : Icons.print_outlined),
                                label: Text(receiving
                                    ? t('INGIZA STOO KUU', 'RECEIVE MAIN STORE')
                                    : t('TOA MZIGO NA CHAPA VOCHA',
                                        'TRANSFER STOCK AND PRINT'))),
                            OutlinedButton.icon(
                              onPressed: drafts.isEmpty
                                  ? null
                                  : () async {
                                      final dateStr = DateTime.now().toIso8601String().substring(0, 10);
                                      if (receiving) {
                                        await BarBill.printOrSaveGrnA4(
                                          venueName: 'Magical Lounge',
                                          grnNumber: 'DRAFT-$dateStr',
                                          supplierName: supplier.text.trim().isEmpty ? 'General Supplier' : supplier.text.trim(),
                                          invoiceRef: '',
                                          locationName: 'Main Store',
                                          dateStr: dateStr,
                                          preparedBy: 'Storekeeper',
                                          lines: [
                                            for (final e in drafts.entries)
                                              {
                                                'code': item(e.key).code,
                                                'name': item(e.key).name,
                                                'pack': e.value.factor > 1 ? 'x${e.value.factor}' : item(e.key).unitType,
                                                'qty': double.tryParse(e.value.qty.text) ?? 0,
                                                'totalUnits': units(e.value).round(),
                                                'unitCostTzs': double.tryParse(e.value.cost.text) ?? 0,
                                                'lineTotalTzs': units(e.value) * (double.tryParse(e.value.cost.text) ?? 0),
                                              }
                                          ],
                                        );
                                      } else {
                                        final stName = widget.snapshot.stations.where((s) => s.id == destination).firstOrNull?.name ?? 'Counter';
                                        await BarBill.printOrSaveTransferVoucher(
                                          venueName: 'Magical Lounge',
                                          refNumber: 'TRF-$dateStr',
                                          fromLocation: 'Main Store',
                                          toLocation: stName,
                                          dateStr: dateStr,
                                          reportBy: 'Storekeeper',
                                          lines: [
                                            for (final e in drafts.entries)
                                              {
                                                'code': item(e.key).code,
                                                'name': item(e.key).name,
                                                'available': item(e.key).mainStoreUnits,
                                                'ordered': units(e.value).round(),
                                                'issued': units(e.value).round(),
                                                'unitValueTzs': item(e.key).costPriceTzs,
                                                'issuedValueTzs': units(e.value) * item(e.key).costPriceTzs,
                                              }
                                          ],
                                        );
                                      }
                                    },
                              icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                              label: Text(receiving ? t('Chapisha A4 GRN', 'Print A4 GRN') : t('Print Transfer Note', 'Print Transfer Note')),
                            ),
                          ])),
                ])),
      ])),
      const SizedBox(height: 18),
      if (receiving && widget.snapshot.grnReceipts.any((g) => g.status == 'Pending'))
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFCD34D)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.pending_actions_rounded, color: Color(0xFFD97706), size: 19),
                const SizedBox(width: 8),
                Text(
                  t('Mizigo Inayosubiri Idhini ya Meneja (Pending GRNs)', 'Pending GRNs Awaiting Approval'),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF92400E)),
                ),
              ]),
              const SizedBox(height: 8),
              for (final g in widget.snapshot.grnReceipts.where((x) => x.status == 'Pending'))
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ReferencePos.border),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${g.grnNumber} · ${g.productName} (${g.totalUnits})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        Text('${g.supplierName} · TZS ${money(g.totalCostTzs)}', style: const TextStyle(fontSize: 11.5, color: ReferencePos.muted)),
                      ]),
                    ),
                    if (widget.canApproveStock) ...[
                      OutlinedButton(
                        onPressed: busy ? null : () => _reviewGrn(g, false),
                        child: Text(t('Kataa', 'Reject'), style: const TextStyle(color: ReferencePos.red, fontSize: 12)),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: ReferencePos.green),
                        onPressed: busy ? null : () => _reviewGrn(g, true),
                        icon: const Icon(Icons.verified_outlined, size: 15),
                        label: Text(t('Idhinisha (PIN)', 'Approve (PIN)'), style: const TextStyle(fontSize: 12)),
                      ),
                    ] else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(999)),
                        child: Text(t('Inasubiri Idhini', 'Pending Manager Approval'),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF92400E))),
                      ),
                  ]),
                ),
            ]),
          ),
        ),
      ReferencePos.card(receiving
          ? table<BarGrnModel>(
              t('Historia ya Manunuzi', 'Purchase History'),
              widget.snapshot.grnReceipts,
              [
                'REF',
                t('BIDHAA', 'PRODUCT'),
                t('KIASI', 'QUANTITY'),
                t('MSAMBAZAJI', 'SUPPLIER'),
                'TZS'
              ],
              (r) => [
                    r.grnNumber,
                    r.productName,
                    '${r.totalUnits}',
                    r.supplierName,
                    money(r.totalCostTzs)
                  ])
          : table<BarRestockModel>(
              t('Historia ya Mzigo Uliotolewa', 'Stock Transfer History'),
              widget.snapshot.restockTransfers,
              [
                'VOCHA',
                t('BIDHAA', 'PRODUCT'),
                t('KIASI', 'QUANTITY'),
                t('ENEO', 'DESTINATION'),
                t('HALI', 'STATUS')
              ],
              (r) => [
                    r.transferCode,
                    r.productName,
                    '${r.issuedUnits}',
                    r.stationName,
                    r.status
                  ])),
    ]);
  }

  Future<void> _reviewGrn(BarGrnModel g, bool approve) async {
    final pin = await BarClassic.promptPin(
      context,
      title: approve ? t('Idhinisha Mzigo (GRN)', 'Approve GRN') : t('Kataa Mzigo (GRN)', 'Reject GRN'),
      subtitle: '${g.grnNumber} · ${g.productName}',
      isSwahili: widget.sw,
    );
    if (pin == null || !mounted) return;
    setState(() => busy = true);
    final res = await ApiService.reviewBarGrn(grnId: g.id, approve: approve, pin: pin);
    if (!mounted) return;
    setState(() => busy = false);
    if (res['success'] == true) {
      widget.notify(approve ? t('GRN imeidhinishwa.', 'GRN approved.') : t('GRN imekataliwa.', 'GRN rejected.'));
      await widget.refresh();
    } else {
      widget.notify((res['error'] ?? 'Review failed').toString(), isError: true);
    }
  }

  Future<void> submit(bool receiving) async {
    final drafts = receiving ? receive : issue;
    if (drafts.isEmpty ||
        (!receiving && destination == null) ||
        drafts.values.any((d) {
          final rawCost = d.cost.text.trim();
          final parsedCost =
              rawCost.isEmpty ? 0.0 : (double.tryParse(rawCost) ?? -1);
          return units(d) <= 0 ||
              units(d) != units(d).round() ||
              (receiving && parsedCost < 0);
        })) {
      setState(() => error = t('Kagua eneo, vipimo na idadi.',
          'Check destination, units and quantities.'));
      return;
    }
    String? transferPin;
    if (receiving || widget.transferPinRequired) {
      setState(() { busy = true; error = null; });
      transferPin = await BarClassic.promptPin(
        context,
        title: receiving
            ? t('Thibitisha kupokea mzigo', 'Confirm stock receipt')
            : t('Thibitisha kutoa mzigo', 'Confirm stock issue'),
        isSwahili: widget.sw,
      );
      if (!mounted) return;
      if (transferPin == null) {
        setState(() => busy = false);
        return;
      }
    }
    setState(() {
      busy = true;
      error = null;
    });
    final copy = [
      for (final e in drafts.entries)
        [item(e.key).name, '${units(e.value).round()} ${item(e.key).unitType}']
    ];
    Map<String, dynamic> result;
    if (receiving) {
      final ids = drafts.keys.toList();
      result = await ApiService.submitBarGrnBatch([
        for (final id in ids)
          {
            'barProductId': id,
            'supplierName': supplier.text.trim().isEmpty
                ? 'General Supplier'
                : supplier.text.trim(),
            'cratesReceived': 0,
            'looseUnitsReceived': units(drafts[id]!).round(),
            'unitCostTzs': double.tryParse(drafts[id]!.cost.text.trim()) ?? 0,
            'pin': transferPin,
            if (id == ids.first && attachment != null)
              'invoiceAttachmentName': attachment!.fileName,
            if (id == ids.first && attachment != null)
              'invoiceAttachmentDataUrl': attachment!.dataUrl,
          }
      ]);
    } else {
      issueRequest ??= newId();
      result = await ApiService.issueBarStockBatch({
        'requestId': issueRequest,
        'stationId': destination,
        if (transferPin != null) 'pin': transferPin,
        'lines': [
          for (final e in drafts.entries)
            {'productId': e.key, 'units': units(e.value).round()}
        ]
      });
      if (result['success'] != true &&
          (transferPin == null || transferPin.isEmpty) &&
          (result['error']?.toString().toLowerCase().contains('pin') ?? false) &&
          mounted) {
        setState(() => busy = false);
        final promptedPin = await BarClassic.promptPin(
          context,
          title: t('Thibitisha kutoa mzigo', 'Confirm stock issue'),
          isSwahili: widget.sw,
        );
        if (promptedPin == null || !mounted) return;
        transferPin = promptedPin;
        setState(() {
          busy = true;
          error = null;
        });
        result = await ApiService.issueBarStockBatch({
          'requestId': issueRequest,
          'stationId': destination,
          'pin': transferPin,
          'lines': [
            for (final e in drafts.entries)
              {'productId': e.key, 'units': units(e.value).round()}
          ]
        });
      }
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (result['success'] != true) {
      setState(() => error = result['error']?.toString() ?? 'Failed');
      return;
    }
    final stationName = widget.snapshot.stations
            .where((s) => s.id == destination)
            .firstOrNull
            ?.name ??
        '';
    setState(() {
      drafts.clear();
      issueRequest = null;
    });
    await widget.refresh();
    widget.notify(t('Imehifadhiwa', 'Saved'));
    if (!receiving) {
      try {
        await BarBill.report(
            'Vocha ya Stoo - $stationName', ['Bidhaa', 'Kiasi'], copy, 'print');
      } catch (e) {
        if (mounted)
          widget.notify(
              t('Mzigo umetolewa. Printer imeshindwa.',
                  'Stock issued. Printing failed.'),
              isError: true);
      }
    }
  }

  Widget count() {
    final station = destination ?? widget.snapshot.stations.firstOrNull?.id;
    final rows = products
        .where((p) => (p.defaultStationId == station || p.stationSealedUnits.containsKey(station)) && !p.isStockMaterial)
        .toList();
    int expected(BarCatalogItem p)=>p.isPortion?(p.availablePortions??0):(p.stationSealedUnits[station]??(p.defaultStationId==station?p.counterSealedUnits:0));
    num delta(BarCatalogItem p) =>
        (num.tryParse(physical[p.id]?.text ?? '') ?? expected(p)) -
        expected(p);
    final loss =
        rows.fold<num>(0, (n, p) => n + max(0, -delta(p)) * p.costPriceTzs);
    return ReferencePos.card(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ReferencePos.heading(t('Hesabu ya Jioni — Uhakiki na Upotevu',
          'Stock Count — Reconciliation and Variance')),
      Padding(
          padding: const EdgeInsets.all(18),
          child: DropdownButtonFormField<String>(
              initialValue: station,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: t('Kaunta / Jikoni', 'Counter / Kitchen')),
              items: [
                for (final s in widget.snapshot.stations)
                  DropdownMenuItem(value: s.id, child: Text(s.name))
              ],
              onChanged: busy
                  ? null
                  : (v) => setState(() {
                        destination = v;
                        physical.clear();
                      }))),
      table<BarCatalogItem>(
          '',
          rows,
          ['BIDHAA', 'KIPIMO', 'MFUMO', 'PHYSICAL', 'TOFAUTI', 'HASARA'],
          (p) => [
                p.name,
                p.unitType,
                '${expected(p)}',
                physical[p.id]?.text ?? '',
                '${delta(p)}',
                money(max(0, -delta(p)) * p.costPriceTzs)
              ],
          columns: [
            MagiqueTableColumn<BarCatalogItem>(
                id: 'name',
                label: t('BIDHAA', 'PRODUCT'),
                cellBuilder: (_, p) => Text(p.name)),
            MagiqueTableColumn<BarCatalogItem>(
                id: 'unit',
                label: t('KIPIMO', 'UNIT'),
                cellBuilder: (_, p) => Text(p.unitType)),
            MagiqueTableColumn<BarCatalogItem>(
                id: 'expected',
                label: t('SALIO LA MFUMO', 'EXPECTED'),
                cellBuilder: (_, p) => Text('${expected(p)}')),
            MagiqueTableColumn<BarCatalogItem>(
                id: 'physical',
                label: t('SALIO HALISI', 'PHYSICAL'),
                cellBuilder: (_, p) => SizedBox(
                    width: 110,
                    child: TextField(
                        controller: physical.putIfAbsent(
                            p.id, () => TextEditingController()),
                        enabled: !busy,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: '—'),
                        onChanged: (_) => setState(() {})))),
            MagiqueTableColumn<BarCatalogItem>(
                id: 'delta',
                label: t('TOFAUTI', 'VARIANCE'),
                cellBuilder: (_, p) => Text(
                    physical[p.id]?.text.isNotEmpty == true
                        ? '${delta(p)}'
                        : '—',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: delta(p) == 0
                            ? ReferencePos.green
                            : ReferencePos.red))),
            MagiqueTableColumn<BarCatalogItem>(
                id: 'loss',
                label: t('HASARA (TZS)', 'LOSS (TZS)'),
                cellBuilder: (_, p) => Text(
                    money(max(0, -delta(p)) * p.costPriceTzs),
                    style: const TextStyle(color: ReferencePos.red))),
          ]),
      Padding(
          padding: const EdgeInsets.all(18),
          child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                    '${t('Jumla ya Hasara / Upotevu', 'Total Loss')}: TZS ${money(loss)}',
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: ReferencePos.red)),
                FilledButton(
                    onPressed: busy || station == null
                        ? null
                        : () => saveCount(station, rows),
                    child: Text(t('Hifadhi Hesabu', 'Save Count'))),
                for (final format in ['print', 'pdf', 'xlsx'])
                  OutlinedButton.icon(
                      icon: Icon(format == 'print'
                          ? Icons.print_outlined
                          : Icons.download),
                      label: Text(format == 'print'
                          ? 'Print 80mm'
                          : format == 'pdf'
                              ? 'PDF'
                              : 'Excel'),
                      onPressed: () => BarBill.report(
                          t('Hesabu ya Stoo', 'Stock Count'),
                          ['Bidhaa', 'Mfumo', 'Physical', 'Tofauti', 'Hasara'],
                          [
                            for (final p in rows)
                              if (physical[p.id]?.text.isNotEmpty == true)
                                [
                                  p.name,
                                  '${expected(p)}',
                                  physical[p.id]!.text,
                                  '${delta(p)}',
                                  money(max(0, -delta(p)) * p.costPriceTzs)
                                ]
                          ],
                          format)),
              ])),
    ]));
  }

  Future<void> saveCount(String station, List<BarCatalogItem> rows) async {
    final chosen =
        rows.where((p) => physical[p.id]?.text.isNotEmpty == true).toList();
    if (chosen.isEmpty ||
        chosen.any((p) => (int.tryParse(physical[p.id]!.text) ?? -1) < 0)) {
      setState(() =>
          error = t('Ingiza physical sahihi.', 'Enter valid physical counts.'));
      return;
    }
    final pin = await BarClassic.promptPin(context,
        title: t('Thibitisha Hesabu', 'Confirm Count'),
        subtitle: 'PIN',
        isSwahili: widget.sw);
    if (pin == null || !mounted) return;
    setState(() => busy = true);
    final result = await ApiService.completeBarShiftHandover(
        barStationId: station,
        pin: pin,
        lines: [
          for (final p in chosen)
            {
              'barProductId': p.id,
              'countedSealedUnits': int.parse(physical[p.id]!.text),
              'countedEmptyBottles': 0,
              'measureMethod': 'None'
            }
        ]);
    if (!mounted) return;
    setState(() {
      busy = false;
      error = result['success'] == true ? null : result['error']?.toString();
    });
    if (result['success'] == true) {
      widget.notify(t('Hesabu imehifadhiwa', 'Count saved'));
      await widget.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
        data: ReferencePos.theme(context),
        child: Container(
            color: ReferencePos.background,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                      padding: const EdgeInsets.all(18),
                      color: ReferencePos.navy,
                      child: Wrap(
                          spacing: 24,
                          runSpacing: 12,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                      color: ReferencePos.green,
                                      borderRadius: BorderRadius.circular(12)),
                                  child: const Icon(Icons.inventory_2_outlined,
                                      color: Colors.white)),
                              const SizedBox(width: 12),
                              Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('STOCK MANAGER POS',
                                        style: TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white)),
                                    const Text(
                                        'Stoo Kuu • Kaunta (Bar) • Jikoni',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Color(0xff94a3b8))),
                                  ])
                            ]),
                            Wrap(spacing: 8, children: [
                    StockEmergencyControl(unit:widget.snapshot.businessUnitId,until:widget.snapshot.stockOverrideUntilUtc,
                      canManage:true,sw:widget.sw,offline:ApiService.usingLocalBarWorkspace,refresh:widget.refresh,compact:true),
                              OutlinedButton.icon(
                                  onPressed: () => BarBill.report(
                                      'Salio la Stoo',
                                      ['Bidhaa', 'Stoo Kuu', 'Kaunta'],
                                      [
                                        for (final p in products)
                                          [
                                            p.name,
                                            p.mainStoreFormatted,
                                            p.counterStockFormatted
                                          ]
                                      ],
                                      'print'),
                                  icon: const Icon(Icons.print_outlined,
                                      color: Colors.white),
                                  label: const Text('Print 80mm',
                                      style: TextStyle(color: Colors.white))),
                              MeasuredStockControl(
                                  snapshot: widget.snapshot,
                                  sw: widget.sw,
                                  refresh: widget.refresh),
                              PreparedFoodStock(snapshot: widget.snapshot, sw: widget.sw, refresh: widget.refresh),
                            ]),
                          ])),
                  Container(
                      color: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      child: ReferencePos.tabs(
                          [
                            t('Stock Sheet', 'Stock Sheet'),
                            t('Ingiza Mzigo', 'Receive Stock (GRN)'),
                            t('Hamisha Stoo (Kaunta / Jikoni)', 'Transfers'),
                            t('Uharibifu (Spoilages)', 'Spoilages'),
                            t('Badilisha Mauzo (Swap)', 'Sales Swap'),
                            t('Bidhaa na Hesabu', 'Catalog & Counts'),
                          ],
                          tab,
                          (v) => setState(() {
                                tab = v;
                                error = null;
                              }))),
                  if (busy) const LinearProgressIndicator(),
                  if (error != null)
                    Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(error!,
                            style: const TextStyle(color: ReferencePos.red))),
                  Padding(
                      padding: const EdgeInsets.all(14),
                      child: tab == 0
                          ? MyPosStockSheetView(
                              snapshot: widget.snapshot,
                              sw: widget.sw,
                              refresh: widget.refresh,
                              notify: widget.notify,
                              onOpenPurchase: () => setState(() {
                                tab = 1;
                                error = null;
                              }),
                              onOpenTransfer: () => setState(() {
                                tab = 2;
                                error = null;
                              }),
                            )
                          : tab == 1
                              ? form(true)
                              : tab == 2
                                  ? form(false)
                                  : tab == 3
                                      ? StockSpoilagesPanel(
                                          snapshot: widget.snapshot,
                                          sw: widget.sw,
                                          canApproveStock: widget.canApproveStock,
                                          refresh: widget.refresh,
                                          notify: widget.notify,
                                        )
                                      : tab == 4
                                          ? StockSalesSwapPanel(
                                              snapshot: widget.snapshot,
                                              sw: widget.sw,
                                              refresh: widget.refresh,
                                              notify: widget.notify,
                                            )
                                          : Column(
                                              crossAxisAlignment: CrossAxisAlignment.stretch,
                                              children: [
                                                ProductCatalogWorkspace(snapshot: widget.snapshot, sw: widget.sw, refresh: widget.refresh),
                                                const SizedBox(height: 16),
                                                StockCountReview(snapshot: widget.snapshot, sw: widget.sw),
                                              ],
                                            )),
                ])));
  }
}
