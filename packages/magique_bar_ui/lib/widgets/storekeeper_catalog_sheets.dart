import 'package:flutter/material.dart';

/// Clean modal/side-sheet forms for Storekeeper Catalog Management matching
/// PDF screens 02-08, 14-18, and 24:
/// - Short Product Registration / Edit form (Ya kuuza vs Ingredient, inline
///   + Category mpya preserving typed fields, optional Packaging & More Settings)
/// - Category Create / Edit (name only + optional default print station)
/// - Product & Category Deletion Request (mandatory reason + category reassignment)
class StorekeeperCatalogSheets {
  static const Color _plum = Color(0xFF674258);
  static const Color _plumSoft = Color(0xFFF4EEF2);
  static const Color _border = Color(0xFFE2E8F0);
  static const Color _inputBorder = Color(0xFFCBD5E1);
  static const Color _ink = Color(0xFF111827);
  static const Color _muted = Color(0xFF64748B);
  static const Color _danger = Color(0xFFDC2626);
  static const Color _surface = Color(0xFFFFFFFF);
  static const Color _rowTint = Color(0xFFF8FAFC);

  static InputDecoration _deco({String? hint}) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: _surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: _inputBorder)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: _inputBorder)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: _plum, width: 1.4)),
      );

  /// Short Product Registration / Edit dialog.
  /// Returns command payload `{operation: CreateProduct|UpdateProduct, ...}` or null.
  static Future<Map<String, dynamic>?> showProductForm(
    BuildContext context, {
    required bool sw,
    required List<Map<String, dynamic>> categories,
    required List<Map<String, dynamic>> stations,
    required Future<String?> Function(String name) onQuickCreateCategory,
    Map<String, dynamic>? existing,
    VoidCallback? onRequestDelete,
  }) async {
    String t(String s, String e) => sw ? s : e;
    final isEdit = existing != null;
    bool isIngredient = existing?['isIngredient'] == true;
    final nameCtrl = TextEditingController(text: '${existing?['name'] ?? ''}');
    final priceCtrl = TextEditingController(
        text: existing != null && (existing['priceTzs'] is num) && (existing['priceTzs'] as num) > 0
            ? (existing['priceTzs'] as num).toStringAsFixed(0)
            : '');
    final packFactorCtrl = TextEditingController(
        text: existing != null && ((existing['unitsPerCrate'] as num?)?.toInt() ?? 1) > 1
            ? '${existing['unitsPerCrate']}'
            : '');
    final lowStockCtrl = TextEditingController(
        text: '${existing?['minReorderPoint'] ?? 12}');
    final inlineCatCtrl = TextEditingController();

    final catNames = <String>[
      for (final c in categories) '${c['name']}',
    ];
    if (catNames.isEmpty) catNames.addAll(['Vinywaji', 'Vyakula', 'Ingredients']);
    String selectedCategory = existing != null && '${existing['category'] ?? ''}'.isNotEmpty
        ? '${existing['category']}'
        : (isIngredient ? 'Ingredients' : catNames.first);
    if (!catNames.contains(selectedCategory)) catNames.insert(0, selectedCategory);

    String unitType = '${existing?['unitType'] ?? 'BTL'}';
    const units = [
      ('BTL', 'Bottle'),
      ('CAN', 'Can'),
      ('KG', 'kg'),
      ('LITRE', 'litre'),
      ('PIECE', 'piece'),
      ('PLATE', 'Plate'),
      ('POT', 'Pot'),
    ];
    if (!units.any((u) => u.$1.toUpperCase() == unitType.toUpperCase())) {
      unitType = 'BTL';
    } else {
      unitType = units.firstWhere((u) => u.$1.toUpperCase() == unitType.toUpperCase()).$1;
    }

    String? stationId = existing?['defaultStationId']?.toString();
    bool showPackaging = ((existing?['unitsPerCrate'] as num?)?.toInt() ?? 1) > 1;
    bool showMore = false;
    bool showInlineCat = false;
    bool creatingCat = false;
    String? formError;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final inheritedCat = categories
              .where((c) => '${c['name']}'.toLowerCase() == selectedCategory.toLowerCase())
              .firstOrNull;
          final inheritedStationName = inheritedCat?['defaultStationName']?.toString();

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEdit
                                    ? t('Hariri bidhaa', 'Edit product')
                                    : t('Usajili wa bidhaa mpya', 'Register new product'),
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                t('Usajili hauhitaji manager approval na hauongezi stock.',
                                    'Registration needs no manager approval and does not add stock.'),
                                style: const TextStyle(fontSize: 12, color: _muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Type toggle: Ya kuuza vs Ingredient
                    Row(
                      children: [
                        Expanded(
                          child: _typePill(
                            label: t('Ya kuuza', 'Sellable item'),
                            active: !isIngredient,
                            onTap: () => setDlg(() => isIngredient = false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _typePill(
                            label: t('Ingredient / Kiungo', 'Ingredient'),
                            active: isIngredient,
                            onTap: () => setDlg(() {
                              isIngredient = true;
                              if (catNames.contains('Ingredients')) {
                                selectedCategory = 'Ingredients';
                              }
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _label(t('Jina la bidhaa', 'Product name')),
                    TextField(
                      controller: nameCtrl,
                      autofocus: !isEdit,
                      decoration: _deco(
                          hint: isIngredient
                              ? t('Mfano: Mafuta ya kupikia', 'e.g. Cooking oil')
                              : t('Mfano: Safari Lager', 'e.g. Safari Lager')),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _label(t('Kundi (Category)', 'Category')),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            minimumSize: Size.zero,
                            foregroundColor: _plum,
                          ),
                          onPressed: () => setDlg(() => showInlineCat = !showInlineCat),
                          child: Text(t('+ Category mpya', '+ New category'),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                    DropdownButtonFormField<String>(
                      value: selectedCategory,
                      decoration: _deco(),
                      items: [
                        for (final cn in catNames)
                          DropdownMenuItem(value: cn, child: Text(cn)),
                      ],
                      onChanged: (v) {
                        if (v != null) setDlg(() => selectedCategory = v);
                      },
                    ),
                    if (showInlineCat) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _plumSoft,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _plum.withOpacity(0.25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              t('Jina la category pekee (fields za bidhaa hazitapotea)',
                                  'Category name only (product fields stay intact)'),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _plum),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: inlineCatCtrl,
                                    decoration: _deco(hint: t('Mfano: Snacks', 'e.g. Snacks')),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _plum,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: creatingCat
                                      ? null
                                      : () async {
                                          final cn = inlineCatCtrl.text.trim();
                                          if (cn.isEmpty) return;
                                          setDlg(() => creatingCat = true);
                                          final saved = await onQuickCreateCategory(cn);
                                          setDlg(() {
                                            creatingCat = false;
                                            if (saved != null) {
                                              if (!catNames.contains(saved)) catNames.add(saved);
                                              selectedCategory = saved;
                                              inlineCatCtrl.clear();
                                              showInlineCat = false;
                                            }
                                          });
                                        },
                                  child: Text(t('Sajili', 'Save')),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label(t('Kizio cha msingi (Unit)', 'Base unit')),
                              DropdownButtonFormField<String>(
                                value: unitType,
                                decoration: _deco(),
                                items: [
                                  for (final u in units)
                                    DropdownMenuItem(value: u.$1, child: Text(u.$2)),
                                ],
                                onChanged: (v) {
                                  if (v != null) setDlg(() => unitType = v);
                                },
                              ),
                            ],
                          ),
                        ),
                        if (!isIngredient) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _label(t('Bei ya kuuza (TSh)', 'Selling price (TSh)')),
                                TextField(
                                  controller: priceCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: _deco(hint: '3500'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (isIngredient)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          t('Ingredient haina bei ya kuuza.', 'Ingredients do not have a selling price.'),
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                      ),
                    const SizedBox(height: 14),
                    // Optional collapsible 1: Packaging ya hiari
                    _collapsibleHeader(
                      title: t('Inanunuliwa kwa crate, carton au bag? (hiari)',
                          'Bought in crates, cartons or bags? (optional)'),
                      expanded: showPackaging,
                      onTap: () => setDlg(() => showPackaging = !showPackaging),
                    ),
                    if (showPackaging)
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _rowTint,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(t('Idadi ya base units kwa kifurushi 1 (mfano: 24 kwa crate)',
                                'Base units per 1 pack/crate/bag (e.g. 24)')),
                            TextField(
                              controller: packFactorCtrl,
                              keyboardType: TextInputType.number,
                              decoration: _deco(hint: '24'),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t('Mfano: crate 1 = chupa 24. Hii ni mpangilio tu, si stock receiving.',
                                  'Example: 1 crate = 24 bottles. Setup only, not stock receiving.'),
                              style: const TextStyle(fontSize: 11.5, color: _muted),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    // Optional collapsible 2: Mipangilio zaidi
                    _collapsibleHeader(
                      title: t('Mipangilio zaidi (Print station & Low-stock)',
                          'More settings (Print station & Low-stock level)'),
                      expanded: showMore,
                      onTap: () => setDlg(() => showMore = !showMore),
                    ),
                    if (showMore)
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _rowTint,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _label(t('Sehemu ya print (hurithiwa kutoka category)',
                                'Print station (inherited from category)')),
                            DropdownButtonFormField<String?>(
                              value: stations.any((s) => s['id'] == stationId) ? stationId : null,
                              decoration: _deco(),
                              items: [
                                DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text(inheritedStationName != null
                                      ? '${t('Rithi kutoka category', 'Inherit from category')} ($inheritedStationName)'
                                      : t('Rithi kutoka category', 'Inherit from category')),
                                ),
                                for (final st in stations)
                                  DropdownMenuItem<String?>(
                                    value: '${st['id']}',
                                    child: Text('${st['name']}'),
                                  ),
                              ],
                              onChanged: (v) => setDlg(() => stationId = v),
                            ),
                            const SizedBox(height: 10),
                            _label(t('Kiwango cha chini (Low-stock alert)', 'Low-stock threshold')),
                            TextField(
                              controller: lowStockCtrl,
                              keyboardType: TextInputType.number,
                              decoration: _deco(hint: '12'),
                            ),
                          ],
                        ),
                      ),
                    if (formError != null) ...[
                      const SizedBox(height: 10),
                      Text(formError!, style: const TextStyle(color: _danger, fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (isEdit && onRequestDelete != null)
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _danger,
                              side: BorderSide(color: _danger.withOpacity(0.4)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              onRequestDelete();
                            },
                            child: Text(t('Omba kufuta', 'Request delete')),
                          ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(t('Ghairi', 'Cancel')),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _plum,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                          ),
                          onPressed: () {
                            final nm = nameCtrl.text.trim();
                            if (nm.isEmpty) {
                              setDlg(() => formError = t('Ingiza jina la bidhaa.', 'Enter a product name.'));
                              return;
                            }
                            final price = isIngredient ? 0.0 : (double.tryParse(priceCtrl.text.trim()) ?? 0.0);
                            if (!isIngredient && price < 0) {
                              setDlg(() => formError = t('Ingiza bei sahihi ya kuuza.', 'Enter a valid selling price.'));
                              return;
                            }
                            final pack = int.tryParse(packFactorCtrl.text.trim()) ?? 1;
                            final minPt = int.tryParse(lowStockCtrl.text.trim()) ?? 12;
                            Navigator.pop(ctx, {
                              'operation': isEdit ? 'UpdateProduct' : 'CreateProduct',
                              if (isEdit) 'productId': existing['id'],
                              'name': nm,
                              'categoryName': selectedCategory,
                              'unitType': unitType,
                              'isIngredient': isIngredient,
                              'sellingPriceTzs': price,
                              'unitsPerCrate': pack > 1 ? pack : 1,
                              if (stationId != null) 'defaultStationId': stationId,
                              'minReorderPoint': minPt >= 0 ? minPt : 12,
                            });
                          },
                          child: Text(isEdit ? t('Hifadhi mabadiliko', 'Save changes') : t('Hifadhi bidhaa', 'Save product')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    priceCtrl.dispose();
    packFactorCtrl.dispose();
    lowStockCtrl.dispose();
    inlineCatCtrl.dispose();
    return result;
  }

  /// Category Create / Edit dialog (name only + optional default print station, no manager approval).
  static Future<Map<String, dynamic>?> showCategoryForm(
    BuildContext context, {
    required bool sw,
    required List<Map<String, dynamic>> stations,
    Map<String, dynamic>? existing,
  }) async {
    String t(String s, String e) => sw ? s : e;
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: '${existing?['name'] ?? ''}');
    String? stationId = existing?['defaultStationId']?.toString();
    String? err;

    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(isEdit ? t('Hariri category', 'Edit category') : t('Category mpya', 'New category')),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t('Category inahifadhiwa moja kwa moja bila manager approval.',
                      'Categories are saved immediately without manager approval.'),
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
                const SizedBox(height: 12),
                _label(t('Jina la category', 'Category name')),
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: _deco(hint: t('Mfano: Snacks', 'e.g. Snacks')),
                ),
                if (stations.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _label(t('Sehemu ya print ya kawaida (hiari)', 'Default print station (optional)')),
                  DropdownButtonFormField<String?>(
                    value: stations.any((s) => s['id'] == stationId) ? stationId : null,
                    decoration: _deco(),
                    items: [
                      DropdownMenuItem<String?>(value: null, child: Text(t('Hakuna / chagua baadaye', 'None'))),
                      for (final st in stations)
                        DropdownMenuItem<String?>(value: '${st['id']}', child: Text('${st['name']}')),
                    ],
                    onChanged: (v) => setDlg(() => stationId = v),
                  ),
                ],
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: const TextStyle(color: _danger, fontWeight: FontWeight.w700, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Ghairi', 'Cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _plum, foregroundColor: Colors.white),
              onPressed: () {
                final nm = nameCtrl.text.trim();
                if (nm.isEmpty) {
                  setDlg(() => err = t('Ingiza jina la category.', 'Enter a category name.'));
                  return;
                }
                Navigator.pop(ctx, {
                  'operation': isEdit ? 'UpdateCategory' : 'CreateCategory',
                  if (isEdit) 'targetCategoryName': existing['name'],
                  'categoryName': nm,
                  if (stationId != null) 'defaultStationId': stationId,
                });
              },
              child: Text(t('Hifadhi', 'Save')),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    return res;
  }

  /// Request Product Deletion dialog (mandatory reason -> Pending manager approval).
  static Future<Map<String, dynamic>?> showDeleteProductRequest(
    BuildContext context, {
    required bool sw,
    required Map<String, dynamic> product,
  }) async {
    String t(String s, String e) => sw ? s : e;
    final reasonCtrl = TextEditingController();
    String? err;
    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('${t('Omba kufuta bidhaa', 'Request product deletion')} · ${product['name']}'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: _plumSoft, borderRadius: BorderRadius.circular(9)),
                  child: Text(
                    t('Bidhaa itaendelea kutumika wakati ombi linasubiri. Baada ya manager kuapprove itaondolewa kwenye matumizi mapya; historia ya stock na mauzo haitafutwa.',
                        'The product stays active while pending. On manager approval it is removed from new use while preserving all stock and sales history.'),
                    style: const TextStyle(fontSize: 12, color: _ink),
                  ),
                ),
                const SizedBox(height: 12),
                _label(t('Sababu ya kufuta', 'Reason for deletion')),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  autofocus: true,
                  decoration: _deco(hint: t('Mfano: Bidhaa haitapatikana tena kwenye menu', 'e.g. Discontinued from menu')),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: const TextStyle(color: _danger, fontWeight: FontWeight.w700, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Ghairi', 'Cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _plum, foregroundColor: Colors.white),
              onPressed: () {
                if (reasonCtrl.text.trim().length < 2) {
                  setDlg(() => err = t('Weka sababu ya kufuta.', 'Enter a deletion reason.'));
                  return;
                }
                Navigator.pop(ctx, {
                  'operation': 'RequestDeleteProduct',
                  'productId': product['id'],
                  'reason': reasonCtrl.text.trim(),
                });
              },
              child: Text(t('Tuma ombi kwa manager', 'Submit to manager')),
            ),
          ],
        ),
      ),
    );
    reasonCtrl.dispose();
    return res;
  }

  /// Request Category Deletion dialog (requires reassign category if productCount > 0).
  static Future<Map<String, dynamic>?> showDeleteCategoryRequest(
    BuildContext context, {
    required bool sw,
    required Map<String, dynamic> category,
    required List<Map<String, dynamic>> allCategories,
  }) async {
    String t(String s, String e) => sw ? s : e;
    final name = '${category['name']}';
    final count = (category['productCount'] as num?)?.toInt() ?? 0;
    final others = allCategories
        .map((c) => '${c['name']}')
        .where((cn) => cn.toLowerCase() != name.toLowerCase())
        .toList();
    String? reassignTo = others.isNotEmpty ? others.first : null;
    final reasonCtrl = TextEditingController();
    String? err;

    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('${t('Omba kufuta category', 'Request category deletion')} · $name'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (count > 0) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: _plumSoft, borderRadius: BorderRadius.circular(9)),
                    child: Text(
                      t('Category ina bidhaa $count. Chagua category ya kuzihamishia BAADA ya manager kuapprove.',
                          'This category has $count products. Choose a category to move them to AFTER manager approval.'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _ink),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _label(t('Hamishia bidhaa baada ya approval', 'Move products to after approval')),
                  if (others.isEmpty)
                    Text(t('Sajili category nyingine kwanza.', 'Create another category first.'),
                        style: const TextStyle(color: _danger, fontSize: 12.5))
                  else
                    DropdownButtonFormField<String>(
                      value: reassignTo,
                      decoration: _deco(),
                      items: [
                        for (final o in others)
                          DropdownMenuItem(value: o, child: Text(o)),
                      ],
                      onChanged: (v) => setDlg(() => reassignTo = v),
                    ),
                  const SizedBox(height: 12),
                ],
                _label(t('Sababu ya kufuta', 'Reason for deletion')),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  autofocus: true,
                  decoration: _deco(hint: t('Mfano: Kuunganisha categories zinazofanana', 'e.g. Merging duplicate categories')),
                ),
                const SizedBox(height: 8),
                Text(
                  t('Hakuna kinachofutwa wakati ombi linasubiri. Historia haitafutwa.',
                      'Nothing is deleted while pending. History is never deleted.'),
                  style: const TextStyle(fontSize: 11.5, color: _muted),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: const TextStyle(color: _danger, fontWeight: FontWeight.w700, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Ghairi', 'Cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _plum, foregroundColor: Colors.white),
              onPressed: () {
                if (count > 0 && (reassignTo == null || reassignTo!.isEmpty)) {
                  setDlg(() => err = t('Chagua category ya kuhamishia bidhaa.', 'Select a destination category.'));
                  return;
                }
                if (reasonCtrl.text.trim().length < 2) {
                  setDlg(() => err = t('Weka sababu ya kufuta.', 'Enter a deletion reason.'));
                  return;
                }
                Navigator.pop(ctx, {
                  'operation': 'RequestDeleteCategory',
                  'targetCategoryName': name,
                  if (count > 0) 'reassignToCategoryName': reassignTo,
                  'reason': reasonCtrl.text.trim(),
                });
              },
              child: Text(t('Tuma ombi kwa manager', 'Submit to manager')),
            ),
          ],
        ),
      ),
    );
    reasonCtrl.dispose();
    return res;
  }

  static Widget _typePill({required String label, required bool active, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _plum : _surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: active ? _plum : _border),
        ),
        child: Text(
          label,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: active ? Colors.white : _ink),
        ),
      ),
    );
  }

  static Widget _collapsibleHeader({required String title, required bool expanded, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _rowTint,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: _border),
        ),
        child: Row(
          children: [
            Expanded(child: Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink))),
            Icon(expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 19, color: _muted),
          ],
        ),
      ),
    );
  }

  static Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _muted)),
      );
}
