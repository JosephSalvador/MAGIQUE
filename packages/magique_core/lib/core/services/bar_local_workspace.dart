import 'dart:convert';
import 'dart:math';

import 'bar_offline_journal.dart';

/// Builds the same workspace shape consumed by the online POS.
class BarLocalWorkspace {
  static String id() {
    final random = Random.secure();
    final h = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  static List<Map<String, dynamic>> rows(dynamic value) => (value as List? ?? [])
      .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  static void validateStock(Map<String, dynamic> workspace, List<Map<String, dynamic>> requested) {
    final products = {for (final p in rows(workspace['products'])) p['id']: p};
    final recipes = {for (final r in rows(workspace['recipes'])) r['id']: r};
    final cocktail = rows(workspace['stations']).where((s) => s['stationType'] == 'Cocktail').firstOrNull?['id'];
    final reserved = <(String, String?), (num, num)>{};
    void add(String productId, String? station, num whole, num tots) {
      final product = products[productId];
      if (product == null) throw StateError('Product is unavailable in the cached catalog.');
      if (product['trackingMode'] == 'PortionOrService') station = null;
      final key = (productId, station);
      final old = reserved[key] ?? (0, 0);
      reserved[key] = (old.$1 + whole, old.$2 + tots);
    }
    void reserve(Map<String, dynamic> line, [dynamic ticketStation]) {
      final qty = line['quantity'] as num? ?? 0;
      if (qty <= 0 || qty != qty.roundToDouble()) throw StateError('Invalid quantity.');
      final recipeId = line['drinkRecipeId'];
      if (recipeId != null) {
        final recipe = recipes[recipeId];
        if (recipe == null || line['barStationId'] == null && ticketStation == null && cocktail == null) {
          throw StateError('Recipe station is unavailable.');
        }
        final ingredients = rows(recipe['ingredients']);
        if (ingredients.isEmpty) throw StateError('Recipe ingredients are unavailable.');
        for (final ingredient in ingredients) {
          final id = ingredient['barProductId'] as String?;
          if (id == null || !ingredient.containsKey('totUnits')) throw StateError('Refresh the recipe catalog online.');
          final tots = ingredient['totUnits'] as num? ?? 0;
          add(id, (line['barStationId'] ?? ticketStation ?? cocktail) as String?,
            tots > 0 ? 0 : (ingredient['servingsCount'] as num? ?? 0) * qty, tots * qty);
        }
        return;
      }
      final id = line['barProductId'] as String?;
      final product = products[id];
      if (id == null || product == null) throw StateError('Product is unavailable in the cached catalog.');
      final station = (line['barStationId'] ?? ticketStation ?? product['defaultStationId']) as String?;
      final mode = line['saleMode'];
      add(id, station, mode == 'SingleTot' || mode == 'DoubleTot' ? 0 : qty,
        mode == 'SingleTot' ? qty : mode == 'DoubleTot' ? qty * 2 : 0);
    }
    for (final line in requested) { reserve(line); }
    final wanted = reserved.keys.toSet();
    reserved.clear();
    for (final ticket in rows(workspace['stationTickets']).where((t) =>
        t['status'] == 'Queued' || t['status'] == 'AwaitingPayment')) {
      for (final line in rows(ticket['items'])) {
        reserve(line, ticket['barStationId']);
      }
    }
    for (final line in requested) {
      reserve(line);
    }
    for (final entry in reserved.entries) {
      if (!wanted.contains(entry.key)) continue;
      final p = products[entry.key.$1]!;
      final whole = entry.value.$1;
      final tots = entry.value.$2;
      if (p['trackingMode'] == 'PortionOrService') {
        final available = p['availablePortions'] as num?;
        if (available != null && whole > available) throw StateError('Insufficient portions for ${p['name']}.');
      } else {
        final balances = rows(p['stationBalances']);
        final balance = balances.where((b) => b['stationId'] == entry.key.$2).firstOrNull;
        final legacy = balances.isEmpty && entry.key.$2 == p['defaultStationId'];
        final sealed = balance?['sealedUnits'] as num? ?? (legacy ? p['counterSealedUnits'] as num? ?? 0 : 0);
        final open = balance?['openFraction'] as num? ?? (legacy ? p['counterOpenFraction'] as num? ?? 0 : 0);
        final perBottle = max(1, (p['totsPerBottle'] as num? ?? 25).toInt());
        if (whole > sealed || (sealed - whole + open) * perBottle + 0.0001 < tots) {
          throw StateError('Insufficient stock for ${p['name']}.');
        }
      }
    }
  }

  static Map<String, dynamic> order(Map<String, dynamic> workspace, {
    required String orderId, required String label, required String waiter,
    required String mode, required List<Map<String, dynamic>> items,
    String? tableId, String? waiterId,
  }) {
    final products = {for (final p in rows(workspace['products'])) p['id']: p};
    final recipes = {for (final p in rows(workspace['recipes'])) p['id']: p};
    final stations = {for (final s in rows(workspace['stations'])) s['id']: s};
    final lines = <Map<String, dynamic>>[];
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final item in items) {
      final product = products[item['barProductId']];
      final recipe = recipes[item['drinkRecipeId']];
      final source = product ?? recipe;
      var station = product?['defaultStationId'] ?? recipe?['defaultStationId'] ??
          (recipe == null ? null : stations.values.where((s) => s['stationType'] == 'Cocktail').firstOrNull?['id']) ??
          stations.keys.firstOrNull;
      final zone = rows(workspace['zones']).where((z) => rows(z['tables']).any((t) => t['id'] == tableId)).firstOrNull;
      final zoneStation = zone?['defaultBarStationId'];
      if (product != null && product['trackingMode'] != 'PortionOrService' && zoneStation != null &&
          stations.containsKey(zoneStation) && !const {'Kitchen', 'Chipsi', 'Shisha'}.contains(stations[station]?['stationType'])) {
        station = zoneStation;
      }
      final quantity = (item['quantity'] as num?)?.toInt() ?? 0;
      if (source == null || station is! String || quantity <= 0) {
        throw StateError('Item or station is unavailable in the cached catalog.');
      }
      final saleMode = item['saleMode']?.toString() ?? 'WholeUnit';
      num? price;
      if (recipe != null) {
        price = recipe['sellingPriceTzs'] as num?;
      } else {
        final whole = product!['priceTzs'] as num?;
        if (saleMode == 'SingleTot' || saleMode == 'DoubleTot') {
          final configured = product['totSellingPriceTzs'] as num? ?? 0;
          final single = configured > 0 ? configured :
              ((whole ?? 0) / ((product['totsPerBottle'] as num?) ?? 25)).round();
          price = single * (saleMode == 'DoubleTot' ? 2 : 1);
        } else {
          price = whole;
        }
      }
      if (price == null || price <= 0) throw StateError('Cached price is unavailable.');
      final line = <String, dynamic>{
        'id': id(), 'barProductId': item['barProductId'], 'drinkRecipeId': item['drinkRecipeId'], 'barStationId': station, 'stationName': stations[station]?['name'] ?? '',
        'saleMode': saleMode, 'itemName': source['name'], 'quantity': quantity,
        'unitPriceTzs': price, 'lineTotalTzs': price * quantity,
      };
      lines.add(line);
      (groups[station] ??= []).add(line);
    }
    final number = 'LOCAL-${orderId.substring(0, 8).toUpperCase()}';
    final tickets = <Map<String, dynamic>>[];
    for (final group in groups.entries) {
      final ticketId = id();
      final stationMode = stations[group.key]?['defaultPaymentMode']?.toString() ?? 'OpenTab';
      final waiting = mode == 'PayFirst' || stationMode != 'OpenTab';
      for (final line in group.value) { line['barStationTicketId'] = ticketId; }
      tickets.add({
        'id': ticketId, 'barOrderId': orderId, 'ticketNumber': number, 'orderNumber': number,
        'tableOrTabLabel': label, 'waiterName': waiter, 'paymentMode': mode,
        'paymentStatus': 'Unpaid', 'barStationId': group.key,
        'stationName': stations[group.key]?['name'] ?? '',
        'status': waiting ? 'AwaitingPayment' : 'Queued', 'items': group.value,
      });
    }
    final total = lines.fold<num>(0, (a, l) => a + (l['lineTotalTzs'] as num));
    return {'id': orderId, 'orderNumber': number, 'tableOrTabLabel': label,
      'venueTableId': tableId, 'waiterName': waiter, 'waiterUserId': waiterId,
      'paymentMode': mode, 'paymentStatus': 'Unpaid',
      'status': 'Open', 'totalAmountTzs': total, 'paidAmountTzs': 0, 'balanceDueTzs': total,
      'items': lines, 'tickets': tickets, 'localPending': true};
  }

  static Map<String, dynamic> project(Map<String, dynamic> base, List<BarJournalEntry> entries, String unit) {
    final result = Map<String, dynamic>.from(jsonDecode(jsonEncode(base)) as Map);
    final orders = rows(result['activeOrders']);
    final tickets = rows(result['stationTickets']);
    final products = rows(result['products']);
    final recipes = {for (final r in rows(result['recipes'])) r['id']: r};
    void consume(Map<String, dynamic> line, String? station) {
      if (line['offlineStockDeducted'] == true) return;
      final recipe = recipes[line['drinkRecipeId']];
      final qty = line['quantity'] as num? ?? 0;
      void deduct(dynamic id, num whole, num tots) {
        final p = products.where((p) => p['id'] == id).firstOrNull;
        if (p == null) return;
        if (p['trackingMode'] == 'PortionOrService') {
          if (p['availablePortions'] != null) {
            p['availablePortions'] = (p['availablePortions'] as num) - whole;
          }
          return;
        }
        final balances = rows(p['stationBalances']);
        final balance = balances.where((b) => b['stationId'] == station).firstOrNull;
        final primary = p['defaultStationId'] == station;
        if (balance == null && !primary) return;
        var sealed = (balance?['sealedUnits'] ?? p['counterSealedUnits']) as num? ?? 0;
        var open = (balance?['openFraction'] ?? p['counterOpenFraction']) as num? ?? 0;
        sealed -= whole;
        open -= tots / max(1, (p['totsPerBottle'] as num? ?? 25).toInt());
        while (open < -0.00001 && sealed > 0) { sealed--; open++; }
        if (open.abs() < 0.00001) open = 0;
        if (balance != null) {
          balance.addAll({'sealedUnits': sealed, 'openFraction': open});
          p['stationBalances'] = balances;
        }
        if (primary) {
          p['counterSealedUnits'] = sealed;
          p['counterOpenFraction'] = open;
        }
      }
      if (recipe != null) {
        for (final ingredient in rows(recipe['ingredients'])) {
          final tots = ingredient['totUnits'] as num? ?? 0;
          deduct(ingredient['barProductId'], tots > 0 ? 0 : (ingredient['servingsCount'] as num? ?? 0) * qty, tots * qty);
        }
      } else {
        final mode = line['saleMode'];
        deduct(line['barProductId'], mode == 'SingleTot' || mode == 'DoubleTot' ? 0 : qty,
          mode == 'SingleTot' ? qty : mode == 'DoubleTot' ? qty * 2 : 0);
      }
    }
    for (final entry in entries.where((e) => !e.acknowledged && e.payload['unit'] == unit)) {
      final local = entry.payload['localOrder'];
      if (local is Map) {
        final delta = Map<String, dynamic>.from(local);
        final index = orders.indexWhere((o) => o['id'] == delta['id']);
        if (index < 0) {
          orders.add(delta);
        } else {
          final prior = orders[index];
          final total = (prior['totalAmountTzs'] as num) + (delta['totalAmountTzs'] as num);
          orders[index] = {...prior, 'totalAmountTzs': total,
            'balanceDueTzs': total - (prior['paidAmountTzs'] as num? ?? 0) - (prior['discountTzs'] as num? ?? 0),
            'items': [...rows(prior['items']), ...rows(delta['items'])],
            'tickets': [...rows(prior['tickets']), ...rows(delta['tickets'])], 'localPending': true};
        }
        tickets.addAll(rows(delta['tickets']));
        final tableId = delta['venueTableId'];
        if (tableId != null) {
          final zones = rows(result['zones']);
          for (final zone in zones) {
            final tables = rows(zone['tables']);
            for (final table in tables.where((t) => t['id'] == tableId)) {
              final order = orders.firstWhere((o) => o['id'] == delta['id']);
              table.addAll({'hasOpenTab': true, 'activeOrderId': order['id'],
                'activeTabTotalTzs': order['totalAmountTzs'], 'floorStatus': 'Occupied'});
              final tabs = rows(table['activeTabs'])..removeWhere((t) => t['orderId'] == order['id']);
              tabs.add({'orderId': order['id'], 'orderNumber': order['orderNumber'],
                'tabLabel': order['tableOrTabLabel'], 'waiterName': order['waiterName'],
                'totalAmountTzs': order['totalAmountTzs'], 'balanceDueTzs': order['balanceDueTzs']});
              table['activeTabs'] = tabs;
            }
            zone['tables'] = tables;
          }
          result['zones'] = zones;
        }
      }
      if (entry.operation == 'OrderPayment') {
        final index = orders.indexWhere((o) => o['id'] == entry.payload['localOrderId']);
        if (index < 0) continue;
        final order = orders[index];
        final paid = (order['paidAmountTzs'] as num? ?? 0) + (entry.payload['amount'] as num);
        final due = (order['totalAmountTzs'] as num) - (order['discountTzs'] as num? ?? 0) - paid;
        order.addAll({'paidAmountTzs': paid, 'balanceDueTzs': due, 'paymentStatus': due <= 0 ? 'Paid' : 'PartiallyPaid',
          'localPending': true});
        if (due <= 0) {
          for (final ticket in tickets.where((t) => t['barOrderId'] == order['id'])) {
            ticket['paymentStatus'] = 'Paid';
            if (ticket['status'] == 'AwaitingPayment') ticket['status'] = 'Queued';
          }
          result['zones'] = rows(result['zones']).map((zone) {
            final tables = rows(zone['tables']);
            for (final table in tables.where((t) => t['id'] == order['venueTableId'])) {
              final tabs = rows(table['activeTabs'])..removeWhere((t) => t['orderId'] == order['id']);
              table['activeTabs'] = tabs;
              if (tabs.isEmpty) { table['floorStatus'] = 'NeedsClearing'; table['hasOpenTab'] = false; }
            }
            return {...zone, 'tables': tables};
          }).toList();
          final nested = rows(order['tickets']);
          for (final ticket in nested) {
            ticket['paymentStatus'] = 'Paid';
            if (ticket['status'] == 'AwaitingPayment') ticket['status'] = 'Queued';
          }
          order['tickets'] = nested;
          if (nested.every((t) => t['status'] == 'Issued' || t['status'] == 'Voided')) order['status'] = 'Completed';
        }
      }
      if (entry.operation == 'TicketIssue') {
        final id = entry.payload['localTicketId'];
        final issued = tickets.where((t) => t['id'] == id && t['status'] != 'Issued').firstOrNull;
        if (issued != null) {
          for (final line in rows(issued['items'])) {
            consume(line, issued['barStationId'] as String?);
          }
        }
        for (final ticket in tickets.where((t) => t['id'] == id)) { ticket['status'] = 'Issued'; }
        for (final order in orders) {
          final nested = rows(order['tickets']);
          for (final ticket in nested.where((t) => t['id'] == id)) { ticket['status'] = 'Issued'; }
          order['tickets'] = nested;
          if (order['paymentStatus'] == 'Paid' && nested.every((t) => t['status'] == 'Issued' || t['status'] == 'Voided')) {
            order['status'] = 'Completed';
          }
        }
      }
      if (entry.operation == 'TicketPhase') {
        final id = entry.payload['localTicketId'];
        for (final ticket in tickets.where((t) => t['id'] == id)) { ticket['prepPhase'] = entry.payload['phase']; }
        for (final order in orders) {
          final nested = rows(order['tickets']);
          for (final ticket in nested.where((t) => t['id'] == id)) { ticket['prepPhase'] = entry.payload['phase']; }
          order['tickets'] = nested;
        }
      }
    }
    result['activeOrders'] = orders;
    result['stationTickets'] = tickets;
    result['products'] = products;
    return result;
  }
}
