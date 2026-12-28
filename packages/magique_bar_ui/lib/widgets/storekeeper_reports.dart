import 'package:magique_hardware/services/bar_bill.dart';

/// Pure report dataset builder for the 12 Storekeeper reports.
/// Shared by on-screen tables, PDF, Excel (.xlsx), 80mm thermal, and A4 printing.
class StorekeeperReportData {
  final String key;
  final String title;
  final String subtitle;
  final String? notice;
  final List<String> headers;
  final List<List<String>> rows;
  final List<Map<String, dynamic>> rowMeta;

  const StorekeeperReportData({
    required this.key,
    required this.title,
    required this.subtitle,
    this.notice,
    required this.headers,
    required this.rows,
    required this.rowMeta,
  });
}

class StorekeeperReports {
  static const List<String> reportKeys = [
    'balances',
    'movements',
    'purchases',
    'transfers',
    'valuation',
    'low_stock',
    'count_differences',
    'wastage',
    'expiry',
    'ingredient_consumption',
    'price_changes',
    'activity_approvals',
  ];

  static String label(String key, bool sw) {
    switch (key) {
      case 'balances':
        return sw ? '1. Salio la bidhaa kwa eneo' : '1. Stock balances by location';
      case 'movements':
        return sw ? '2. Mienendo ya stock' : '2. Stock movements';
      case 'purchases':
        return sw ? '3. Manunuzi / Bidhaa zilizopokelewa' : '3. Purchases & receivings';
      case 'transfers':
        return sw ? '4. Uhamisho wa bidhaa' : '4. Transfers';
      case 'valuation':
        return sw ? '5. Thamani ya stock' : '5. Stock valuation';
      case 'low_stock':
        return sw ? '6. Bidhaa zinazokaribia kuisha' : '6. Low stock';
      case 'count_differences':
        return sw ? '7. Tofauti za hesabu ya stoo' : '7. Stock count differences';
      case 'wastage':
        return sw ? '8. Uharibifu na upotevu' : '8. Damage & wastage';
      case 'expiry':
        return sw ? '9. Muda wa matumizi (Expiry)' : '9. Expiry & near-expiry';
      case 'ingredient_consumption':
        return sw ? '10. Matumizi ya viungo (Recipes & Mauzo)' : '10. Ingredient consumption (Recipes & Sales)';
      case 'price_changes':
        return sw ? '11. Mabadiliko ya bei za kununulia' : '11. Purchase-price changes';
      case 'activity_approvals':
        return sw ? '12. Shughuli na idhini za stoo' : '12. Activity & approvals';
      default:
        return key;
    }
  }

  static List<Map<String, dynamic>> _list(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];

  static double _num(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  static int _int(dynamic v) =>
      v is int ? v : (v is num ? v.round() : int.tryParse('$v') ?? 0);

  static String _money(dynamic v) => 'TSh ${BarBill.money(_num(v))}';

  static String _dateOnly(dynamic v) {
    final s = '${v ?? ''}'.trim();
    return s.length >= 10 ? s.substring(0, 10) : s;
  }

  static bool _inRange(dynamic dateVal, DateTime from, DateTime to) {
    final s = _dateOnly(dateVal);
    if (s.length < 10) return true;
    final parsed = DateTime.tryParse(s);
    if (parsed == null) return true;
    final f = DateTime(from.year, from.month, from.day);
    final t = DateTime(to.year, to.month, to.day, 23, 59, 59);
    return !parsed.isBefore(f) && !parsed.isAfter(t);
  }

  static int productQtyForLocation(Map<String, dynamic> p, String locationId) {
    if (locationId == 'ALL') return _int(p['totalUnits']);
    final map = p['locationBalances'];
    if (map is Map && map.containsKey(locationId)) return _int(map[locationId]);
    if (locationId == 'MAIN_STORE') return _int(p['mainStoreUnits']);
    return 0;
  }

  static StorekeeperReportData build({
    required Map<String, dynamic> data,
    required String reportKey,
    required bool detailed,
    required String locationId,
    required String locationName,
    required DateTime from,
    required DateTime to,
    required bool sw,
  }) {
    final products = _list(data['products']);
    final receivings = _list(data['receivings']);
    final transfers = _list(data['transfers']);
    final stockCounts = _list(data['stockCounts']);
    final damages = _list(data['damages']);
    final approvals = _list(data['approvals']);
    final movements = _list(data['movements']);
    final priceChanges = _list(data['priceChanges']);
    final expiryBatches = _list(data['expiryBatches']);
    final consumption = _list(data['ingredientConsumption']);
    final audit = _list(data['audit']);
    final recipesCount = _int(data['recipesConfiguredCount']);

    final viewLabel = detailed
        ? (sw ? 'Kwa undani' : 'Detailed')
        : (sw ? 'Muhtasari' : 'Summary');
    final title = '${label(reportKey, sw)} · $viewLabel';
    final subtitle =
        '$locationName · ${_dateOnly(from.toIso8601String())} → ${_dateOnly(to.toIso8601String())}';

    final rows = <List<String>>[];
    final meta = <Map<String, dynamic>>[];

    switch (reportKey) {
      case 'balances':
        final headers = detailed
            ? [
                sw ? 'Msimbo' : 'Code',
                sw ? 'Bidhaa' : 'Product',
                sw ? 'Kundi' : 'Group',
                sw ? 'Stoo kuu' : 'Main store',
                sw ? 'Bar / Jikoni' : 'Outlets',
                sw ? 'Jumla' : 'Total',
                sw ? 'Kizio' : 'Unit',
              ]
            : [
                sw ? 'Bidhaa' : 'Product',
                sw ? 'Kiasi' : 'Quantity',
                sw ? 'Kizio' : 'Unit',
              ];
        for (final p in products) {
          final qty = productQtyForLocation(p, locationId);
          if (detailed) {
            rows.add([
              '${p['code'] ?? ''}',
              '${p['name'] ?? ''}',
              '${p['group'] ?? ''}',
              '${_int(p['mainStoreUnits'])}',
              '${_int(p['frontBarUnits'])}',
              '$qty',
              '${p['baseUnit'] ?? ''}',
            ]);
          } else {
            rows.add([
              '${p['name'] ?? ''}',
              '$qty',
              '${p['baseUnit'] ?? ''}',
            ]);
          }
          meta.add({'kind': 'product', 'item': p});
        }
        return StorekeeperReportData(
            key: reportKey, title: title, subtitle: subtitle, headers: headers, rows: rows, rowMeta: meta);

      case 'movements':
        final filtered = movements.where((m) => _inRange(m['createdAt'], from, to)).toList();
        if (!detailed) {
          final byProd = <String, Map<String, dynamic>>{};
          for (final m in filtered) {
            final pid = '${m['barProductId']}';
            final cur = byProd.putIfAbsent(pid, () => {
              'productId': pid,
              'name': m['productName'],
              'unit': m['baseUnit'],
              'inQty': 0,
              'outQty': 0,
              'count': 0,
            });
            final net = _int(m['deltaMainStoreUnits']) + _int(m['deltaFrontBarUnits']);
            final delta = locationId == 'MAIN_STORE'
                ? _int(m['deltaMainStoreUnits'])
                : (locationId == 'ALL' ? net : _int(m['deltaFrontBarUnits']));
            if (delta >= 0) {
              cur['inQty'] = _int(cur['inQty']) + delta;
            } else {
              cur['outQty'] = _int(cur['outQty']) + delta.abs();
            }
            cur['count'] = _int(cur['count']) + 1;
          }
          for (final v in byProd.values) {
            rows.add([
              '${v['name']}',
              '+${v['inQty']}',
              '-${v['outQty']}',
              '${v['count']}',
              '${v['unit']}',
            ]);
            final prod = products.where((p) => p['id'] == v['productId']).firstOrNull;
            meta.add(prod != null ? {'kind': 'product', 'item': prod} : {'kind': 'raw', 'item': v});
          }
          return StorekeeperReportData(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            headers: [
              sw ? 'Bidhaa' : 'Product',
              sw ? 'Iliyoingia' : 'In',
              sw ? 'Iliyotoka' : 'Out',
              sw ? 'Rekodi' : 'Entries',
              sw ? 'Kizio' : 'Unit',
            ],
            rows: rows,
            rowMeta: meta,
          );
        }
        for (final m in filtered) {
          rows.add([
            _dateOnly(m['createdAt']),
            '${m['productName']}',
            '${m['movementType']}',
            '${_int(m['deltaMainStoreUnits'])}',
            '${_int(m['deltaFrontBarUnits'])}',
            '${m['referenceCode'] ?? ''}',
            '${m['notes'] ?? ''}',
          ]);
          final prod = products.where((p) => p['id'] == m['barProductId']).firstOrNull;
          meta.add(prod != null ? {'kind': 'product', 'item': prod} : {'kind': 'raw', 'item': m});
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          headers: [
            sw ? 'Tarehe' : 'Date',
            sw ? 'Bidhaa' : 'Product',
            sw ? 'Aina' : 'Type',
            sw ? 'Stoo kuu' : 'Main store',
            sw ? 'Bar/Jikoni' : 'Outlet',
            sw ? 'Rejea' : 'Ref',
            sw ? 'Maelezo' : 'Notes',
          ],
          rows: rows,
          rowMeta: meta,
        );

      case 'purchases':
        final filtered = receivings
            .where((r) =>
                _inRange(r['date'] ?? r['submittedAt'], from, to) &&
                (locationId == 'ALL' || r['locationId'] == locationId))
            .toList();
        if (!detailed) {
          for (final r in filtered) {
            rows.add([
              '${r['number']}',
              '${r['date']}',
              '${r['supplierName']}',
              '${r['locationName']}',
              '${_int(r['totalBaseUnits'])}',
              _money(r['totalCostTzs']),
              '${r['status']}',
            ]);
            meta.add({'kind': 'receiving', 'item': r});
          }
          return StorekeeperReportData(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            headers: [
              sw ? 'Namba' : 'Number',
              sw ? 'Tarehe' : 'Date',
              sw ? 'Msambazaji' : 'Supplier',
              sw ? 'Eneo' : 'Location',
              sw ? 'Units' : 'Base units',
              sw ? 'Jumla' : 'Total cost',
              sw ? 'Hali' : 'Status',
            ],
            rows: rows,
            rowMeta: meta,
          );
        }
        for (final r in filtered) {
          for (final l in _list(r['lines'])) {
            rows.add([
              '${r['number']}',
              '${r['supplierName']}',
              '${l['productName']}',
              '${l['quantity']} ${l['entryUnitLabel']} (${l['baseUnits']} ${l['baseUnit']})',
              _money(l['costPerBaseUnitTzs']),
              _money(l['totalCostTzs']),
              '${r['status']}',
            ]);
            meta.add({'kind': 'receiving', 'item': r});
          }
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          headers: [
            sw ? 'Namba' : 'Number',
            sw ? 'Msambazaji' : 'Supplier',
            sw ? 'Bidhaa' : 'Product',
            sw ? 'Idadi' : 'Quantity',
            sw ? 'Gharama/Unit' : 'Unit cost',
            sw ? 'Jumla' : 'Total',
            sw ? 'Hali' : 'Status',
          ],
          rows: rows,
          rowMeta: meta,
        );

      case 'transfers':
        final filtered = transfers
            .where((t) =>
                _inRange(t['date'] ?? t['createdAt'], from, to) &&
                (locationId == 'ALL' || t['fromLocationId'] == locationId || t['toLocationId'] == locationId))
            .toList();
        if (!detailed) {
          for (final t in filtered) {
            rows.add([
              '${t['number']}',
              '${t['date']}',
              '${t['fromLocationName']} → ${t['toLocationName']}',
              '${_int(t['totalBaseUnits'])}',
              _money(t['totalValueTzs']),
              '${t['status']}',
            ]);
            meta.add({'kind': 'transfer', 'item': t});
          }
          return StorekeeperReportData(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            headers: [
              sw ? 'Namba' : 'Number',
              sw ? 'Tarehe' : 'Date',
              sw ? 'Njia' : 'Route',
              sw ? 'Units' : 'Base units',
              sw ? 'Thamani' : 'Value',
              sw ? 'Hali' : 'Status',
            ],
            rows: rows,
            rowMeta: meta,
          );
        }
        for (final t in filtered) {
          for (final l in _list(t['lines'])) {
            rows.add([
              '${t['number']}',
              '${t['toLocationName']}',
              '${l['productName']}',
              '${l['quantity']} ${l['entryUnitLabel']} (${l['baseUnits']} ${l['baseUnit']})',
              _money(l['totalCostTzs']),
              '${t['createdByName']}',
            ]);
            meta.add({'kind': 'transfer', 'item': t});
          }
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          headers: [
            sw ? 'Namba' : 'Number',
            sw ? 'Kwenda' : 'Destination',
            sw ? 'Bidhaa' : 'Product',
            sw ? 'Idadi' : 'Quantity',
            sw ? 'Thamani' : 'Value',
            sw ? 'Aliyerekodi' : 'Posted by',
          ],
          rows: rows,
          rowMeta: meta,
        );

      case 'valuation':
        double grandTotal = 0;
        for (final p in products) {
          final qty = productQtyForLocation(p, locationId);
          final cost = _num(p['costPriceTzs']);
          final val = qty * cost;
          grandTotal += val;
          if (detailed) {
            rows.add([
              '${p['code']}',
              '${p['name']}',
              '${p['group']}',
              '$qty ${p['baseUnit']}',
              _money(cost),
              _money(val),
            ]);
          } else {
            rows.add([
              '${p['name']}',
              '$qty ${p['baseUnit']}',
              _money(val),
            ]);
          }
          meta.add({'kind': 'product', 'item': p});
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: '$subtitle · ${sw ? 'Jumla ya thamani' : 'Total value'}: ${_money(grandTotal)}',
          headers: detailed
              ? [
                  sw ? 'Msimbo' : 'Code',
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Kundi' : 'Group',
                  sw ? 'Kiasi' : 'Quantity',
                  sw ? 'Bei kununulia' : 'Unit cost',
                  sw ? 'Thamani' : 'Valuation',
                ]
              : [
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Kiasi' : 'Quantity',
                  sw ? 'Thamani' : 'Valuation',
                ],
          rows: rows,
          rowMeta: meta,
        );

      case 'low_stock':
        for (final p in products) {
          final qty = productQtyForLocation(p, locationId);
          final minPt = _int(p['minReorderPoint']);
          if (qty > minPt) continue;
          final deficit = (minPt - qty).clamp(0, 1000000);
          rows.add(detailed
              ? [
                  '${p['code']}',
                  '${p['name']}',
                  '${p['group']}',
                  '$qty ${p['baseUnit']}',
                  '$minPt',
                  '$deficit',
                ]
              : [
                  '${p['name']}',
                  '$qty ${p['baseUnit']}',
                  '$minPt',
                ]);
          meta.add({'kind': 'product', 'item': p});
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          headers: detailed
              ? [
                  sw ? 'Msimbo' : 'Code',
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Kundi' : 'Group',
                  sw ? 'Kilichopo' : 'On hand',
                  sw ? 'Kiwango cha chini' : 'Min level',
                  sw ? 'Upungufu' : 'Shortfall',
                ]
              : [
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Kilichopo' : 'On hand',
                  sw ? 'Kiwango cha chini' : 'Min level',
                ],
          rows: rows,
          rowMeta: meta,
        );

      case 'count_differences':
        final filtered = stockCounts
            .where((c) =>
                _inRange(c['date'] ?? c['submittedAt'], from, to) &&
                (locationId == 'ALL' || c['locationId'] == locationId))
            .toList();
        if (!detailed) {
          for (final c in filtered) {
            rows.add([
              '${c['number']}',
              '${c['date']}',
              '${c['locationName']}',
              '-${_int(c['totalShortageUnits'])}',
              '+${_int(c['totalExcessUnits'])}',
              _money(c['netVarianceValueTzs']),
              '${c['status']}',
            ]);
            meta.add({'kind': 'stockCount', 'item': c});
          }
          return StorekeeperReportData(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            headers: [
              sw ? 'Namba' : 'Number',
              sw ? 'Tarehe' : 'Date',
              sw ? 'Eneo' : 'Location',
              sw ? 'Upungufu' : 'Shortage',
              sw ? 'Ziada' : 'Excess',
              sw ? 'Thamani tofauti' : 'Variance value',
              sw ? 'Hali' : 'Status',
            ],
            rows: rows,
            rowMeta: meta,
          );
        }
        for (final c in filtered) {
          for (final l in _list(c['lines'])) {
            rows.add([
              '${c['number']}',
              '${c['locationName']}',
              '${l['productName']}',
              '${l['systemQty']}',
              '${l['countedQty']}',
              '${_int(l['difference']) > 0 ? '+' : ''}${l['difference']}',
              '${c['status']}',
            ]);
            meta.add({'kind': 'stockCount', 'item': c});
          }
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          headers: [
            sw ? 'Namba' : 'Number',
            sw ? 'Eneo' : 'Location',
            sw ? 'Bidhaa' : 'Product',
            sw ? 'Mfumo' : 'System',
            sw ? 'Hesabu' : 'Counted',
            sw ? 'Tofauti' : 'Difference',
            sw ? 'Hali' : 'Status',
          ],
          rows: rows,
          rowMeta: meta,
        );

      case 'wastage':
        final filtered = damages
            .where((d) =>
                _inRange(d['submittedAt'], from, to) &&
                (locationId == 'ALL' || d['locationId'] == locationId))
            .toList();
        for (final d in filtered) {
          rows.add(detailed
              ? [
                  '${d['number']}',
                  _dateOnly(d['submittedAt']),
                  '${d['locationName']}',
                  '${d['productName']}',
                  '-${d['quantity']} ${d['baseUnit']}',
                  '${d['category']}: ${d['reason']}',
                  _money(d['totalLossTzs']),
                  '${d['status']}',
                ]
              : [
                  '${d['productName']}',
                  '-${d['quantity']} ${d['baseUnit']}',
                  _money(d['totalLossTzs']),
                  '${d['status']}',
                ]);
          meta.add({'kind': 'damage', 'item': d});
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          headers: detailed
              ? [
                  sw ? 'Namba' : 'Number',
                  sw ? 'Tarehe' : 'Date',
                  sw ? 'Eneo' : 'Location',
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Kiasi' : 'Quantity',
                  sw ? 'Sababu' : 'Reason',
                  sw ? 'Hasara' : 'Loss',
                  sw ? 'Hali' : 'Status',
                ]
              : [
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Kiasi' : 'Quantity',
                  sw ? 'Hasara' : 'Loss',
                  sw ? 'Hali' : 'Status',
                ],
          rows: rows,
          rowMeta: meta,
        );

      case 'expiry':
        final now = DateTime.now();
        final filtered = expiryBatches
            .where((b) => locationId == 'ALL' || b['locationId'] == locationId)
            .toList();
        for (final b in filtered) {
          final exp = DateTime.tryParse('${b['expiryDate'] ?? ''}');
          final days = exp == null ? 999 : exp.difference(DateTime(now.year, now.month, now.day)).inDays;
          final badge = days < 0
              ? (sw ? 'Imeisha muda' : 'Expired')
              : days <= 30
                  ? (sw ? 'Siku $days zimebaki' : '$days days left')
                  : (sw ? 'Sawa ($days siku)' : 'OK ($days days)');
          rows.add(detailed
              ? [
                  '${b['productName']}',
                  '${b['locationName']}',
                  '${b['baseUnits']} ${b['baseUnit']}',
                  '${b['expiryDate']}',
                  badge,
                  '${b['receivingNumber']}',
                ]
              : [
                  '${b['productName']}',
                  '${b['expiryDate']}',
                  badge,
                ]);
          final prod = products.where((p) => p['id'] == b['productId']).firstOrNull;
          meta.add(prod != null ? {'kind': 'product', 'item': prod} : {'kind': 'raw', 'item': b});
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          headers: detailed
              ? [
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Eneo' : 'Location',
                  sw ? 'Kiasi' : 'Batch qty',
                  sw ? 'Tarehe ya kuisha' : 'Expiry date',
                  sw ? 'Hali' : 'Status',
                  sw ? 'Mapokezi' : 'Receiving #',
                ]
              : [
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Tarehe ya kuisha' : 'Expiry date',
                  sw ? 'Hali' : 'Status',
                ],
          rows: rows,
          rowMeta: meta,
        );

      case 'ingredient_consumption':
        final filtered = consumption.where((c) => _inRange(c['date'], from, to)).toList();
        final notice = sw
            ? 'Kumbuka: Transfer ya kwenda jikoni haimaanishi chakula kimetumika. Ripoti hii inakokotoa matumizi halisi kutokana na recipes zilizounganishwa na mauzo ($recipesCount recipes zimesajiliwa).'
            : 'Note: Transfers to Kitchen are NOT counted as consumption. Actual ingredient consumption is calculated strictly from sales linked to recipes ($recipesCount recipes configured).';
        if (!detailed) {
          final grouped = <String, Map<String, dynamic>>{};
          for (final c in filtered) {
            final pid = '${c['productId']}';
            final cur = grouped.putIfAbsent(pid, () => {
              'productId': pid,
              'name': c['productName'],
              'unit': c['baseUnit'],
              'consumed': 0.0,
              'cost': 0.0,
            });
            cur['consumed'] = _num(cur['consumed']) + _num(c['consumedUnits']);
            cur['cost'] = _num(cur['cost']) + _num(c['estimatedCostTzs']);
          }
          for (final g in grouped.values) {
            rows.add([
              '${g['name']}',
              '${_num(g['consumed']).toStringAsFixed(2)} ${g['unit']}',
              _money(g['cost']),
            ]);
            final prod = products.where((p) => p['id'] == g['productId']).firstOrNull;
            meta.add(prod != null ? {'kind': 'product', 'item': prod} : {'kind': 'raw', 'item': g});
          }
          return StorekeeperReportData(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            notice: notice,
            headers: [
              sw ? 'Kiungo / Bidhaa' : 'Ingredient / Product',
              sw ? 'Kiasi kilichotumika' : 'Consumed qty',
              sw ? 'Gharama' : 'Estimated cost',
            ],
            rows: rows,
            rowMeta: meta,
          );
        }
        for (final c in filtered) {
          rows.add([
            _dateOnly(c['date']),
            '${c['recipeName']}',
            '${c['productName']}',
            '${c['soldQty']}',
            '${_num(c['consumedUnits']).toStringAsFixed(2)} ${c['baseUnit']}',
            _money(c['estimatedCostTzs']),
          ]);
          final prod = products.where((p) => p['id'] == c['productId']).firstOrNull;
          meta.add(prod != null ? {'kind': 'product', 'item': prod} : {'kind': 'raw', 'item': c});
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          notice: notice,
          headers: [
            sw ? 'Tarehe' : 'Date',
            sw ? 'Recipe' : 'Recipe',
            sw ? 'Kiungo' : 'Ingredient',
            sw ? 'Mauzo' : 'Sold qty',
            sw ? 'Matumizi' : 'Consumed',
            sw ? 'Gharama' : 'Cost',
          ],
          rows: rows,
          rowMeta: meta,
        );

      case 'price_changes':
        final filtered = priceChanges.where((x) => _inRange(x['occurredAt'], from, to)).toList();
        for (final x in filtered) {
          final prev = _num(x['previousCostTzs']);
          final next = _num(x['newCostTzs']);
          final diff = next - prev;
          rows.add(detailed
              ? [
                  _dateOnly(x['occurredAt']),
                  '${x['productName']}',
                  _money(prev),
                  _money(next),
                  '${diff >= 0 ? '+' : ''}${_money(diff)}',
                  '${x['supplierName']}',
                  '${x['receivingNumber']}',
                ]
              : [
                  '${x['productName']}',
                  _money(prev),
                  _money(next),
                  '${diff >= 0 ? '+' : ''}${_money(diff)}',
                ]);
          final prod = products.where((p) => p['id'] == x['productId']).firstOrNull;
          meta.add(prod != null ? {'kind': 'product', 'item': prod} : {'kind': 'raw', 'item': x});
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          headers: detailed
              ? [
                  sw ? 'Tarehe' : 'Date',
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Bei ya awali' : 'Old cost',
                  sw ? 'Bei mpya' : 'New cost',
                  sw ? 'Tofauti' : 'Change',
                  sw ? 'Msambazaji' : 'Supplier',
                  sw ? 'Mapokezi' : 'Receiving #',
                ]
              : [
                  sw ? 'Bidhaa' : 'Product',
                  sw ? 'Bei ya awali' : 'Old cost',
                  sw ? 'Bei mpya' : 'New cost',
                  sw ? 'Tofauti' : 'Change',
                ],
          rows: rows,
          rowMeta: meta,
        );

      case 'activity_approvals':
      default:
        if (!detailed) {
          final filtered = approvals.where((a) => _inRange(a['createdAt'], from, to)).toList();
          for (final a in filtered) {
            rows.add([
              '${a['documentNumber']}',
              '${a['type']}',
              '${a['summary']}',
              '${a['status']}',
              '${a['decision'] ?? a['reason'] ?? ''}',
            ]);
            meta.add({'kind': 'approval', 'item': a});
          }
          return StorekeeperReportData(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            headers: [
              sw ? 'Namba' : 'Doc #',
              sw ? 'Aina' : 'Type',
              sw ? 'Muhtasari' : 'Summary',
              sw ? 'Hali' : 'Status',
              sw ? 'Sababu / Uamuzi' : 'Reason / Decision',
            ],
            rows: rows,
            rowMeta: meta,
          );
        }
        final filtered = audit.where((a) => _inRange(a['createdAt'], from, to)).toList();
        for (final a in filtered) {
          rows.add([
            _dateOnly(a['createdAt']),
            '${a['actorName']}',
            '${a['action']}',
            '${a['summary'] ?? a['resourceId'] ?? ''}',
          ]);
          meta.add({'kind': 'raw', 'item': a});
        }
        return StorekeeperReportData(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          headers: [
            sw ? 'Tarehe' : 'Date',
            sw ? 'Mtumiaji' : 'Staff',
            sw ? 'Kitendo' : 'Action',
            sw ? 'Maelezo' : 'Details',
          ],
          rows: rows,
          rowMeta: meta,
        );
    }
  }

  /// Known location names helper for headers.
  static String locationNameOf(List<Map<String, dynamic>> locations, String id, bool sw) {
    if (id == 'ALL') return sw ? 'Maeneo yote' : 'All locations';
    final found = locations.where((l) => l['id'] == id).firstOrNull;
    return '${found?['name'] ?? (id == 'MAIN_STORE' ? (sw ? 'Stoo kuu' : 'Main store') : id)}';
  }
}
