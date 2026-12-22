import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'reference_pos_style.dart';

class ProductCatalogWorkspace extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  final Future<void> Function() refresh;
  const ProductCatalogWorkspace(
      {super.key,
      required this.snapshot,
      required this.sw,
      required this.refresh});
  @override
  State<ProductCatalogWorkspace> createState() =>
      _ProductCatalogWorkspaceState();
}

class _ProductCatalogWorkspaceState extends State<ProductCatalogWorkspace> {
  List<Map<String, dynamic>> products = [];
  List<String> categories = [];
  String? category, station, error;
  String search = '';
  bool loading = true, groups = false, includeHidden = false;
  String t(String a, String b) => widget.sw ? a : b;
  @override
  void initState() {
    super.initState();
    load();
  }

  List<Map<String, dynamic>> _fallbackProducts() => [
        for (final p in widget.snapshot.products)
          {
            'id': p.id,
            'code': p.code,
            'name': p.name,
            'category': p.category,
            'unitType': p.unitType,
            'priceTzs': p.priceTzs,
            'costPriceTzs': p.costPriceTzs,
            'defaultStationId': p.defaultStationId,
            'unitsPerCrate': p.unitsPerCrate,
            'trackingMode': p.trackingMode,
            'isActive': true,
          }
      ];

  Future<void> load() async {
    final unit = widget.snapshot.businessUnitId;
    if (unit == null) {
      if (!mounted) return;
      final fb = _fallbackProducts();
      setState(() {
        loading = false;
        products = fb;
        categories = fb.map((e) => (e['category'] ?? '').toString()).where((c) => c.isNotEmpty).toSet().toList()..sort();
      });
      return;
    }
    final result = await ApiService.barCatalog(unit);
    if (!mounted) return;
    final loadedProducts = result['products'] is List
        ? (result['products'] as List).cast<Map<String, dynamic>>()
        : <Map<String, dynamic>>[];
    final useFallback = loadedProducts.isEmpty && widget.snapshot.products.isNotEmpty;
    final finalProducts = useFallback ? _fallbackProducts() : loadedProducts;
    final finalCategories = result['categories'] is List && !useFallback
        ? (result['categories'] as List).cast<String>()
        : (finalProducts.map((e) => (e['category'] ?? '').toString()).where((c) => c.isNotEmpty).toSet().toList()..sort());
    setState(() {
      loading = false;
      error = result['error']?.toString();
      products = finalProducts;
      categories = finalCategories;
    });
  }

  Future<String?> saveCategory([String? previous]) async {
    final name = TextEditingController(text: previous);
    bool saving = false;
    String? problem;
    final saved = await showDialog<String>(
        context: context,
        builder: (c) => StatefulBuilder(
            builder: (c, update) => AlertDialog(
                    title: Text(previous == null
                        ? t('Kundi Jipya', 'New Category')
                        : t('Badili Kundi', 'Edit Category')),
                    content: SizedBox(
                        width: 360,
                        child: TextField(
                            controller: name,
                            enabled: !saving,
                            decoration: InputDecoration(
                                labelText: t('Jina la Kundi', 'Category Name'),
                                errorText: problem))),
                    actions: [
                      TextButton(
                          onPressed: saving ? null : () => Navigator.pop(c),
                          child: Text(t('Ghairi', 'Cancel'))),
                      FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (name.text.trim().isEmpty) return;
                                  update(() => saving = true);
                                  final result = await ApiService.barCatalog(
                                      widget.snapshot.businessUnitId!,
                                      action: '/category',
                                      body: {
                                        'name': name.text.trim(),
                                        'previousName': previous
                                      });
                                  if (!c.mounted) return;
                                  if (result['success'] == true) {
                                    Navigator.pop(c, name.text.trim());
                                  } else {
                                    update(() {
                                      saving = false;
                                      problem = result['error']?.toString();
                                    });
                                  }
                                },
                          child: Text(t('HIFADHI KUNDI', 'SAVE CATEGORY')))
                    ])));
    name.dispose();
    if (saved != null) {
      await load();
      await widget.refresh();
    }
    return saved;
  }

  Future<void> edit([Map<String, dynamic>? product]) async {
    final name = TextEditingController(text: product?['name']?.toString());
    final price =
        TextEditingController(text: product?['priceTzs']?.toString() ?? '');
    final cost = TextEditingController(
        text: product?['costPriceTzs']?.toString() ?? '0');
    final pack = TextEditingController(
        text: product?['unitsPerCrate']?.toString() ?? '1');
    final use = TextEditingController();
    String? group = product?['category'],
        destination = product?['defaultStationId'],
        source;
    String unit = product?['unitType'] ?? 'BTL',
        mode = product?['trackingMode'] ?? 'CrateAndUnit';
    bool active = product?['isActive'] != false, saving = false;
    String? problem;
    await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (c) => StatefulBuilder(
            builder: (c, update) => PopScope(
                canPop: !saving,
                child: AlertDialog(
                    title: Text(product == null
                        ? t('Sajili Bidhaa Mpya', 'New Product')
                        : t('Badili Bidhaa', 'Edit Product')),
                    content: SizedBox(
                        width: 520,
                        child: SingleChildScrollView(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              TextField(
                                  controller: name,
                                  enabled: !saving,
                                  decoration: InputDecoration(
                                      labelText:
                                          t('Jina la Bidhaa', 'Product Name'))),
                              const SizedBox(height: 12),
                              Row(children: [
                                Expanded(
                                    child: DropdownButtonFormField<String>(
                                        initialValue: group,
                                        isExpanded: true,
                                        decoration: InputDecoration(
                                            labelText: t('Kundi', 'Category')),
                                        items: [
                                          for (final g in categories)
                                            DropdownMenuItem(
                                                value: g, child: Text(g))
                                        ],
                                        onChanged: saving
                                            ? null
                                            : (v) => update(() => group = v))),
                                TextButton.icon(
                                    onPressed: saving
                                        ? null
                                        : () async {
                                            final added = await saveCategory();
                                            if (added != null && c.mounted)
                                              update(() => group = added);
                                          },
                                    icon: const Icon(Icons.add),
                                    label: Text(t('Kundi', 'Category')))
                              ]),
                              const SizedBox(height: 12),
                              TextField(
                                  controller: price,
                                  enabled: !saving,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  decoration: InputDecoration(
                                      labelText: t('Bei ya Kuuza (TZS)',
                                          'Selling Price (TZS)'))),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                  initialValue: unit,
                                  decoration: InputDecoration(
                                      labelText:
                                          t('Kipimo cha Kuuza', 'Sale Unit')),
                                  items: [
                                    for (final u in {
                                      unit,
                                      'BTL',
                                      'PCS',
                                      'PLATE',
                                      'PORTION',
                                      'HALF',
                                      'QUARTER',
                                      'KG',
                                      'L',
                                      'SERVICE'
                                    })
                                      DropdownMenuItem(
                                          value: u,
                                          child: Text({
                                                'BTL': 'Chupa',
                                                'PCS': 'Kipande',
                                                'PLATE': 'Sahani',
                                                'PORTION': 'Portion',
                                                'HALF': 'Nusu',
                                                'QUARTER': 'Robo',
                                                'KG': 'Kilo',
                                                'L': 'Lita',
                                                'SERVICE': 'Huduma'
                                              }[u] ??
                                              u))
                                  ],
                                  onChanged: saving
                                      ? null
                                      : (v) => update(() {
                                            unit = v!;
                                            if ([
                                              'PLATE',
                                              'PORTION',
                                              'HALF',
                                              'QUARTER',
                                              'SERVICE'
                                            ].contains(unit))
                                              mode = 'PortionOrService';
                                          })),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                  initialValue: destination,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                      labelText: t('Kituo cha Maandalizi',
                                          'Preparation Station')),
                                  items: [
                                    for (final s in widget.snapshot.stations)
                                      DropdownMenuItem(
                                          value: s.id, child: Text(s.name))
                                  ],
                                  onChanged: saving
                                      ? null
                                      : (v) => update(() => destination = v)),
                              const SizedBox(height: 8),
                              Text(
                                  t('Kundi na kituo ni vitu tofauti.',
                                      'Category and preparation station are separate.'),
                                  style: const TextStyle(
                                      fontSize: 11, color: ReferencePos.muted)),
                              ExpansionTile(
                                  title: Text(
                                      t('Taarifa za Stoo', 'Stock Details')),
                                  children: [
                                    DropdownButtonFormField<String>(
                                        initialValue: mode,
                                        decoration: InputDecoration(
                                            labelText: t('Namna ya Kuhesabu',
                                                'Stock Tracking')),
                                        items: const [
                                          DropdownMenuItem(
                                              value: 'CrateAndUnit',
                                              child: Text('Chupa / Vipande')),
                                          DropdownMenuItem(
                                              value: 'BottleAndTot',
                                              child: Text('Chupa na Tot')),
                                          DropdownMenuItem(
                                              value: 'PortionOrService',
                                              child: Text(
                                                  'Sahani / Portion / Huduma'))
                                        ],
                                        onChanged: saving
                                            ? null
                                            : (v) => update(() => mode = v!)),
                                    const SizedBox(height: 12),
                                    TextField(
                                        controller: cost,
                                        keyboardType: TextInputType.number,
                                        decoration: InputDecoration(
                                            labelText: t(
                                                'Bei ya Kununua Kipande (TZS)',
                                                'Unit Purchase Cost (TZS)'))),
                                    const SizedBox(height: 12),
                                    TextField(
                                        controller: pack,
                                        keyboardType: TextInputType.number,
                                        decoration: InputDecoration(
                                            labelText: t(
                                                'Vipande kwa Kreti / Katoni',
                                                'Units per Pack'))),
                                    if (mode == 'PortionOrService') ...[
                                      const SizedBox(height: 12),
                                      DropdownButtonFormField<String>(
                                          initialValue: source,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                              labelText: t(
                                                  'Bidhaa ya Stoo (Hiari)',
                                                  'Stock Material (Optional)')),
                                          items: [
                                            for (final p in widget
                                                .snapshot.products
                                                .where(
                                                    (p) => p.isStockMaterial))
                                              DropdownMenuItem(
                                                  value: p.id,
                                                  child: Text(p.name))
                                          ],
                                          onChanged: saving
                                              ? null
                                              : (v) =>
                                                  update(() => source = v)),
                                      const SizedBox(height: 12),
                                      TextField(
                                          controller: use,
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          decoration: InputDecoration(
                                              labelText: t(
                                                  'Kiasi Kinachokatwa kwa Mauzo Moja',
                                                  'Quantity Consumed per Sale'),
                                              hintText: '0.5')),
                                    ],
                                    SwitchListTile(
                                        title: Text(t('Ionekane kwenye POS',
                                            'Visible on POS')),
                                        value: active,
                                        onChanged: saving
                                            ? null
                                            : (v) => update(() => active = v)),
                                  ]),
                              if (product == null)
                                Text(
                                    t('Kodi itatengenezwa na mfumo. Stoo huingizwa kupitia Pokea Mzigo.',
                                        'The system creates the code. Receive stock separately.'),
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: ReferencePos.muted)),
                              if (problem != null)
                                Text(problem!,
                                    style: const TextStyle(
                                        color: ReferencePos.red)),
                              if (saving) const LinearProgressIndicator(),
                            ]))),
                    actions: [
                      TextButton(
                          onPressed: saving ? null : () => Navigator.pop(c),
                          child: Text(t('Ghairi', 'Cancel'))),
                      FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  final sell = double.tryParse(price.text),
                                      buy = double.tryParse(cost.text),
                                      units = int.tryParse(pack.text);
                                  if (name.text.trim().isEmpty ||
                                      group == null ||
                                      destination == null ||
                                      sell == null ||
                                      !sell.isFinite ||
                                      sell < 0 ||
                                      buy == null ||
                                      !buy.isFinite ||
                                      buy < 0 ||
                                      units == null ||
                                      units < 1) {
                                    update(() => problem = t(
                                        'Kagua jina, kundi, bei na kituo.',
                                        'Check name, category, price and station.'));
                                    return;
                                  }
                                  update(() {
                                    saving = true;
                                    problem = null;
                                  });
                                  final result = await ApiService.barCatalog(
                                      widget.snapshot.businessUnitId!,
                                      action: '/product',
                                      body: {
                                        'id': product?['id'],
                                        'name': name.text.trim(),
                                        'category': group,
                                        'unitType': unit,
                                        'priceTzs': sell,
                                        'costPriceTzs': buy,
                                        'stationId': destination,
                                        'unitsPerCrate': units,
                                        'trackingMode': mode,
                                        'sourceId': source,
                                        'unitsPerSale':
                                            double.tryParse(use.text) ?? 0,
                                        'isActive': active
                                      });
                                  if (!c.mounted) return;
                                  if (result['success'] == true) {
                                    Navigator.pop(c);
                                    await load();
                                    await widget.refresh();
                                  } else {
                                    update(() {
                                      saving = false;
                                      problem = result['error']?.toString();
                                    });
                                  }
                                },
                          child: Text(t('HIFADHI', 'SAVE')))
                    ]))));
    for (final c in [name, price, cost, pack, use]) {
      c.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = products
        .where((p) =>
            (includeHidden || p['isActive'] == true) &&
            (category == null || p['category'] == category) &&
            (station == null || p['defaultStationId'] == station) &&
            '${p['name']} ${p['code']}'.toLowerCase().contains(search))
        .toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ReferencePos.tabs([t('Bidhaa', 'Products'), t('Makundi', 'Categories')],
          groups ? 1 : 0, (v) => setState(() => groups = v == 1)),
      const SizedBox(height: 14),
      ReferencePos.card(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ReferencePos.heading(
            groups
                ? t('Makundi ya Bidhaa', 'Product Categories')
                : t('Bidhaa Zote', 'All Products'),
            trailing: Wrap(spacing: 8, children: [
              OutlinedButton.icon(
                  onPressed: () => saveCategory(),
                  icon: const Icon(Icons.add),
                  label: Text(t('Kundi Jipya', 'New Category'))),
              if (!groups)
                FilledButton.icon(
                    onPressed: () => edit(),
                    icon: const Icon(Icons.add),
                    label: Text(t('Bidhaa Mpya', 'New Product')))
            ])),
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFCD34D)),
            ),
            child: Text(
              error!.contains('404')
                  ? t('Sasisha server ya ofisini kwenda v2.3.2 (Upgrade.cmd) kuhariri catalog moja kwa moja — bidhaa zote za sasa zinaonyeshwa hapa chini.',
                      'Upgrade office server to v2.3.2 (Upgrade.cmd) for live catalog editing — showing all current venue products below.')
                  : error!,
              style: const TextStyle(color: Color(0xFF92400E), fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        if (groups)
          MagiqueDataTable<String>(
              items: categories,
              itemId: (g) => g,
              isSwahili: widget.sw,
              searchMatcher: (g, q) =>
                  g.toLowerCase().contains(q.toLowerCase()),
              columns: [
                MagiqueTableColumn<String>(
                    id: 'name',
                    label: t('KUNDI', 'CATEGORY'),
                    sortable: true,
                    comparator: (a, b) => a.compareTo(b),
                    cellBuilder: (_, g) => Text(g)),
                MagiqueTableColumn<String>(
                    id: 'count',
                    label: t('BIDHAA', 'PRODUCTS'),
                    cellBuilder: (_, g) => Text(
                        '${products.where((p) => p['category'] == g).length}')),
                MagiqueTableColumn<String>(
                    id: 'edit',
                    label: t('BADILI', 'EDIT'),
                    cellBuilder: (_, g) => IconButton(
                        onPressed: () => saveCategory(g),
                        icon: const Icon(Icons.edit_outlined)))
              ])
        else ...[
          Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(spacing: 12, runSpacing: 12, children: [
                SizedBox(
                    width: 260,
                    child: TextField(
                        decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: t('Tafuta jina au kodi...',
                                'Search name or code...')),
                        onChanged: (v) =>
                            setState(() => search = v.toLowerCase()))),
                SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: category,
                        decoration:
                            InputDecoration(labelText: t('Kundi', 'Category')),
                        items: [
                          DropdownMenuItem(
                              value: null,
                              child: Text(t('Makundi Yote', 'All Categories'), overflow: TextOverflow.ellipsis)),
                          for (final g in categories)
                            DropdownMenuItem(value: g, child: Text(g, overflow: TextOverflow.ellipsis))
                        ],
                        onChanged: (v) => setState(() => category = v))),
                SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: station,
                        decoration:
                            InputDecoration(labelText: t('Kituo', 'Station')),
                        items: [
                          DropdownMenuItem(
                              value: null,
                              child: Text(t('Vituo Vyote', 'All Stations'), overflow: TextOverflow.ellipsis)),
                          for (final s in widget.snapshot.stations)
                            DropdownMenuItem(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis))
                        ],
                        onChanged: (v) => setState(() => station = v))),
                FilterChip(
                    label: Text(t('Pamoja na Zilizofichwa', 'Include Hidden')),
                    selected: includeHidden,
                    onSelected: (v) => setState(() => includeHidden = v)),
              ])),
          MagiqueDataTable<Map<String, dynamic>>(
              items: rows,
              itemId: (p) => p['id'],
              isSwahili: widget.sw,
              availablePageSizes: const [10, 25, 50],
              initialPageSize: 10,
              showDensityToggle: false,
              columns: [
                MagiqueTableColumn(
                    id: 'name',
                    label: t('BIDHAA', 'PRODUCT'),
                    sortable: true,
                    comparator: (a, b) =>
                        a['name'].toString().compareTo(b['name'].toString()),
                    cellBuilder: (_, p) => Text(p['name'],
                        style: const TextStyle(fontWeight: FontWeight.w800))),
                MagiqueTableColumn(
                    id: 'cat',
                    label: t('KUNDI', 'CATEGORY'),
                    cellBuilder: (_, p) =>
                        ReferencePos.badge(p['category'], ReferencePos.muted)),
                MagiqueTableColumn(
                    id: 'unit',
                    label: t('KIPIMO', 'UNIT'),
                    cellBuilder: (_, p) => Text(p['unitType'])),
                MagiqueTableColumn(
                    id: 'cost',
                    label: t('BEI YA KUNUNUA', 'COST'),
                    cellBuilder: (_, p) => Text('${p['costPriceTzs']}')),
                MagiqueTableColumn(
                    id: 'sale',
                    label: t('BEI YA KUUZA', 'PRICE'),
                    numeric: true,
                    sortable: true,
                    comparator: (a, b) =>
                        (a['priceTzs'] as num).compareTo(b['priceTzs'] as num),
                    cellBuilder: (_, p) => Text('${p['priceTzs']}')),
                MagiqueTableColumn(
                    id: 'station',
                    label: t('KITUO', 'STATION'),
                    cellBuilder: (_, p) => Text(widget.snapshot.stations
                            .where((s) => s.id == p['defaultStationId'])
                            .firstOrNull
                            ?.name ??
                        '')),
                MagiqueTableColumn(
                    id: 'edit',
                    label: t('BADILI', 'EDIT'),
                    isActionColumn: true,
                    cellBuilder: (_, p) => IconButton(
                        onPressed: () => edit(p),
                        icon: const Icon(Icons.edit_outlined))),
              ])
        ]
      ]))
    ]);
  }
}
