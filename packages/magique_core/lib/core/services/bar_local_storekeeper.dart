import 'dart:convert';
import 'bar_offline_journal.dart';

/// Deterministic offline-first storekeeper projection over a server checkpoint.
/// Submissions requiring manager approval (Receiving, StockCount, Damage) always
/// remain Pending locally and never self-approve without manager authorization.
class BarLocalStorekeeper {
  static const String mainStoreId = 'MAIN_STORE';
  static const String generalSupplierId = '00000000-0000-0000-0000-000000000001';
  static const String generalSupplierName = 'General Supplier';

  static List<Map<String, dynamic>> rows(dynamic value) => (value as List? ?? [])
      .whereType<Map>()
      .map((v) => Map<String, dynamic>.from(v))
      .toList();

  static double numVal(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  static int intVal(dynamic v) =>
      v is int ? v : (v is num ? v.round() : int.tryParse('$v') ?? 0);

  static String key(dynamic v) => '$v'.replaceAll('-', '').toLowerCase();

  static Map<String, dynamic> copy(Map<String, dynamic> value) =>
      Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);

  static Map<String, dynamic> project(
    Map<String, dynamic> base,
    List<BarJournalEntry> entries,
    String unit,
    String user,
    String server,
  ) {
    final result = copy(base);
    final applied = (result['appliedCommands'] as List? ?? []).map(key).toSet();
    for (final e in entries.where((e) =>
        e.operation == 'StorekeeperCommand' &&
        e.payload['unit'] == unit &&
        e.payload['storekeeperServer'] == server &&
        !applied.contains(key(e.id)))) {
      final command = Map<String, dynamic>.from(e.payload['command'] as Map);
      apply(
        result,
        command,
        '${e.payload['localUser']}',
        '${e.payload['actorName']}',
        e.occurredUtc,
        managerAuthorized: const [
          'BarOperationsManager',
          'BarSupervisor',
          'GroupBarManager',
          'DirectorOfOperations',
        ].contains(e.payload['actorRole']),
      );
    }
    final isManager = result['actor']?['isManager'] == true;
    result['approvals'] = rows(result['approvals'])
        .where((a) => isManager || a['requestedBy'] == user)
        .toList();
    result['drafts'] = rows(result['drafts'])
        .where((d) => isManager || d['createdBy'] == user)
        .toList();
    return result;
  }

  static Map<String, dynamic> apply(
    Map<String, dynamic> state,
    Map<String, dynamic> c,
    String actor,
    String actorName,
    DateTime time, {
    bool? managerAuthorized,
  }) {
    final products = rows(state['products']);
    final locations = rows(state['locations']);
    final stations = rows(state['stations']);
    final suppliers = rows(state['suppliers']);
    final categories = rows(state['categories']);
    final deletionRequests = rows(state['deletionRequests']);
    final drafts = rows(state['drafts']);
    final receivings = rows(state['receivings']);
    final transfers = rows(state['transfers']);
    final stockCounts = rows(state['stockCounts']);
    final damages = rows(state['damages']);
    final approvals = rows(state['approvals']);
    final movements = rows(state['movements']);
    final priceChanges = rows(state['priceChanges']);
    final expiryBatches = rows(state['expiryBatches']);
    final audit = rows(state['audit']);

    final id = '${c['requestId']}';
    final when = time.toUtc().toIso8601String();
    final dateStr = '${c['date'] ?? ''}'.trim().isNotEmpty
        ? '${c['date']}'.trim()
        : time.toUtc().add(const Duration(hours: 3)).toIso8601String().substring(0, 10);

    void require(bool ok, String message) {
      if (!ok) throw StateError(message);
    }

    Map<String, dynamic> findLocation(String? locId) {
      final target = (locId == null || locId.isEmpty) ? mainStoreId : locId;
      final found = locations.where((l) => l['id'] == target).firstOrNull;
      require(found != null, 'Selected location is not available.');
      return found!;
    }

    Map<String, dynamic> resolveSupplier(dynamic sid, dynamic sname) {
      final rawName = '${sname ?? ''}'.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (sid == generalSupplierId ||
          ((sid == null || '$sid'.isEmpty) &&
              (rawName.isEmpty || rawName.toLowerCase() == generalSupplierName.toLowerCase()))) {
        return {'id': generalSupplierId, 'name': generalSupplierName, 'isActive': true};
      }
      if (sid != null && '$sid'.isNotEmpty) {
        final byId = suppliers.where((s) => s['id'] == sid).firstOrNull;
        if (byId != null) return byId;
      }
      if (rawName.isNotEmpty) {
        require(rawName.length <= 150, 'Enter a valid supplier name.');
        final byName = suppliers
            .where((s) => '${s['name']}'.toLowerCase() == rawName.toLowerCase())
            .firstOrNull;
        if (byName != null) return byName;
        final created = {'id': id, 'name': rawName, 'isActive': true, 'createdAt': when};
        suppliers.add(created);
        return created;
      }
      return {'id': generalSupplierId, 'name': generalSupplierName, 'isActive': true};
    }

    Map<String, dynamic> findProduct(dynamic pid) {
      final p = products.where((x) => x['id'] == pid).firstOrNull;
      require(p != null, 'Selected product is not in the local checkpoint.');
      return p!;
    }

    int locBalance(Map<String, dynamic> product, String locId) {
      final map = product['locationBalances'];
      if (map is Map && map.containsKey(locId)) return intVal(map[locId]);
      return locId == mainStoreId ? intVal(product['mainStoreUnits']) : 0;
    }

    void adjustLocBalance(Map<String, dynamic> product, String locId, int delta) {
      final map = Map<String, dynamic>.from(
          product['locationBalances'] is Map ? product['locationBalances'] as Map : {});
      if (locId == mainStoreId) {
        final next = intVal(product['mainStoreUnits']) + delta;
        product['mainStoreUnits'] = next;
        map[mainStoreId] = next;
      } else {
        final next = intVal(map[locId]) + delta;
        map[locId] = next;
        product['frontBarUnits'] = intVal(product['frontBarUnits']) + delta;
      }
      product['locationBalances'] = map;
      product['totalUnits'] = intVal(product['mainStoreUnits']) + intVal(product['frontBarUnits']);
    }

    List<Map<String, dynamic>> buildLines(dynamic rawLines, {required bool requireCost}) {
      final inputs = rows(rawLines);
      require(inputs.isNotEmpty, 'Add at least one product line.');
      final built = <Map<String, dynamic>>[];
      for (final l in inputs) {
        final prod = findProduct(l['productId']);
        final factor = intVal(l['packFactor']) <= 0 ? 1 : intVal(l['packFactor']);
        final qty = intVal(l['quantity']);
        require(qty > 0, 'Enter a positive quantity.');
        final baseUnits = qty * factor;
        final unitCost = requireCost
            ? numVal(l['unitBuyCostTzs'])
            : numVal(prod['costPriceTzs']) * factor;
        require(!requireCost || unitCost >= 0, 'Enter a valid purchase cost.');
        final totalCost = (qty * unitCost * 100).round() / 100;
        final costPerBase = baseUnits > 0 ? (totalCost / baseUnits * 100).round() / 100 : 0.0;
        built.add({
          'productId': prod['id'],
          'productCode': prod['code'],
          'productName': prod['name'],
          'baseUnit': prod['baseUnit'] ?? 'Bottle',
          'entryUnitLabel': '${l['entryUnitLabel'] ?? (factor > 1 ? 'Pack $factor' : prod['baseUnit'] ?? 'Unit')}',
          'packFactor': factor,
          'quantity': qty,
          'baseUnits': baseUnits,
          'unitBuyCostTzs': unitCost,
          'totalCostTzs': totalCost,
          'costPerBaseUnitTzs': costPerBase,
          'expiryDate': '${l['expiryDate'] ?? ''}'.trim().isEmpty ? null : '${l['expiryDate']}'.trim(),
        });
      }
      return built;
    }

    final result = <String, dynamic>{'success': true, 'savedLocally': true};

    switch (c['operation']) {
      case 'CreateSupplier':
        final name = '${c['supplierName'] ?? ''}'.trim();
        require(name.isNotEmpty && name.length <= 150, 'Enter a supplier name.');
        result['supplier'] = resolveSupplier(null, name);
        break;

      case 'CreateCategory':
        final name = '${c['categoryName'] ?? c['name'] ?? ''}'.trim().replaceAll(RegExp(r'\s+'), ' ');
        require(name.isNotEmpty && name.length <= 120, 'Enter a category name.');
        final existing = categories.where((x) => '${x['name']}'.toLowerCase() == name.toLowerCase()).firstOrNull;
        if (existing != null) {
          result['category'] = existing;
        } else {
          final st = stations.where((s) => s['id'] == c['defaultStationId']).firstOrNull;
          final created = {
            'id': id,
            'name': name,
            'productCount': 0,
            'defaultStationId': st?['id'],
            'defaultStationName': st?['name'],
            'status': 'Active',
          };
          categories.add(created);
          result['category'] = created;
        }
        break;

      case 'UpdateCategory':
        final oldName = '${c['targetCategoryName'] ?? ''}'.trim();
        final newName = '${c['categoryName'] ?? c['name'] ?? ''}'.trim().replaceAll(RegExp(r'\s+'), ' ');
        require(oldName.isNotEmpty && newName.isNotEmpty, 'Enter a valid category name.');
        final cat = categories.where((x) => '${x['name']}'.toLowerCase() == oldName.toLowerCase()).firstOrNull;
        final st = stations.where((s) => s['id'] == c['defaultStationId']).firstOrNull;
        if (cat != null) {
          cat['name'] = newName;
          if (c['defaultStationId'] != null) {
            cat['defaultStationId'] = st?['id'];
            cat['defaultStationName'] = st?['name'];
          }
        }
        for (final p in products.where((x) => '${x['category']}'.toLowerCase() == oldName.toLowerCase())) {
          p['category'] = newName;
        }
        result['category'] = cat ?? {'name': newName};
        break;

      case 'RequestDeleteCategory':
        final targetName = '${c['targetCategoryName'] ?? c['categoryName'] ?? ''}'.trim();
        final reason = '${c['reason'] ?? ''}'.trim();
        require(targetName.isNotEmpty && reason.length >= 2, 'Enter a reason for deleting this category.');
        final affected = products.where((p) => '${p['category']}'.toLowerCase() == targetName.toLowerCase()).length;
        final reassign = '${c['reassignToCategoryName'] ?? ''}'.trim();
        require(affected == 0 || (reassign.isNotEmpty && reassign.toLowerCase() != targetName.toLowerCase()),
            'Choose another category to reassign products to.');
        final number = 'DEL-${(id.hashCode.abs() % 9000000) + 1000000}';
        final delReq = {
          'id': id,
          'clientRequestId': id,
          'number': number,
          'targetType': 'Category',
          'targetName': targetName,
          'targetCategoryName': targetName,
          'reassignToCategoryName': affected > 0 ? reassign : null,
          'affectedProductCount': affected,
          'reason': reason,
          'status': 'Pending',
          'requestedBy': actor,
          'requestedByName': actorName,
          'createdAt': when,
          'localPending': true,
        };
        deletionRequests.insert(0, delReq);
        for (final cat in categories.where((x) => '${x['name']}'.toLowerCase() == targetName.toLowerCase())) {
          cat['status'] = 'Pending deletion approval';
        }
        final approval = {
          'id': id,
          'clientRequestId': id,
          'type': 'DeleteCategory',
          'documentNumber': number,
          'summary': affected > 0 ? 'Futa category $targetName ($affected bidhaa → $reassign)' : 'Futa category $targetName',
          'locationName': 'Catalog',
          'totalValueTzs': 0.0,
          'requestedBy': actor,
          'requestedByName': actorName,
          'createdAt': when,
          'resourceId': id,
          'reason': reason,
          'status': 'Pending',
          'localPending': true,
        };
        approvals.insert(0, approval);
        result['deletionRequest'] = delReq;
        result['approval'] = approval;
        break;

      case 'CreateProduct':
        final name = '${c['name'] ?? ''}'.trim().replaceAll(RegExp(r'\s+'), ' ');
        final isIng = c['isIngredient'] == true;
        final catName = '${c['categoryName'] ?? (isIng ? 'Ingredients' : 'Vinywaji')}'.trim();
        require(name.isNotEmpty && name.length <= 120, 'Enter a valid product name.');
        require(!products.any((p) => '${p['name']}'.toLowerCase() == name.toLowerCase()), 'A product with this name already exists.');
        final unitType = '${c['unitType'] ?? 'BTL'}'.trim();
        final baseUnit = switch (unitType.toUpperCase()) {
          'BTL' || 'BOTTLE' => 'Bottle',
          'KG' => 'kg',
          'L' || 'LTR' || 'LITRE' => 'litre',
          'PCS' || 'PC' || 'PIECE' => 'piece',
          _ => unitType,
        };
        final code = 'P${(products.length + 1).toString().padLeft(4, '0')}';
        final st = stations.where((s) => s['id'] == c['defaultStationId']).firstOrNull;
        final createdProd = {
          'id': id,
          'code': code,
          'name': name,
          'category': catName,
          'group': isIng ? 'Ingredients' : (catName.toLowerCase().contains('vyakula') || catName.toLowerCase().contains('food') ? 'Vyakula' : 'Vinywaji'),
          'unitType': unitType,
          'baseUnit': baseUnit,
          'unitsPerCrate': intVal(c['unitsPerCrate']) > 1 ? intVal(c['unitsPerCrate']) : 1,
          'isIngredient': isIng,
          'defaultStationId': st?['id'],
          'defaultStationName': st?['name'],
          'status': 'Active',
          'costPriceTzs': 0.0,
          'priceTzs': isIng ? 0.0 : numVal(c['sellingPriceTzs']),
          'minReorderPoint': intVal(c['minReorderPoint']) >= 0 ? intVal(c['minReorderPoint']) : 12,
          'mainStoreUnits': 0,
          'frontBarUnits': 0,
          'totalUnits': 0,
          'locationBalances': {mainStoreId: 0},
          'localPending': true,
        };
        products.add(createdProd);
        var catEntry = categories.where((x) => '${x['name']}'.toLowerCase() == catName.toLowerCase()).firstOrNull;
        if (catEntry == null) {
          categories.add({'id': 'cat-$id', 'name': catName, 'productCount': 1, 'status': 'Active'});
        } else {
          catEntry['productCount'] = intVal(catEntry['productCount']) + 1;
        }
        result['product'] = createdProd;
        break;

      case 'UpdateProduct':
        final prod = findProduct(c['productId'] ?? c['resourceId']);
        final name = '${c['name'] ?? prod['name']}'.trim();
        final isIng = c['isIngredient'] == true;
        final oldCat = '${prod['category']}';
        final newCat = '${c['categoryName'] ?? oldCat}'.trim();
        prod['name'] = name;
        prod['category'] = newCat;
        if (c['unitType'] != null && '${c['unitType']}'.trim().isNotEmpty) {
          prod['unitType'] = '${c['unitType']}'.trim();
          prod['baseUnit'] = switch ('${c['unitType']}'.trim().toUpperCase()) {
            'BTL' || 'BOTTLE' => 'Bottle',
            'KG' => 'kg',
            'L' || 'LTR' || 'LITRE' => 'litre',
            'PCS' || 'PC' || 'PIECE' => 'piece',
            _ => '${c['unitType']}'.trim(),
          };
        }
        prod['isIngredient'] = isIng;
        prod['priceTzs'] = isIng ? 0.0 : numVal(c['sellingPriceTzs']);
        if (c['unitsPerCrate'] != null) prod['unitsPerCrate'] = intVal(c['unitsPerCrate']) > 1 ? intVal(c['unitsPerCrate']) : 1;
        if (c['minReorderPoint'] != null) prod['minReorderPoint'] = intVal(c['minReorderPoint']);
        if (c['defaultStationId'] != null) {
          final st = stations.where((s) => s['id'] == c['defaultStationId']).firstOrNull;
          prod['defaultStationId'] = st?['id'];
          prod['defaultStationName'] = st?['name'];
        }
        result['product'] = prod;
        break;

      case 'RequestDeleteProduct':
        final prod = findProduct(c['productId'] ?? c['resourceId']);
        final reason = '${c['reason'] ?? ''}'.trim();
        require(reason.length >= 2, 'Enter a reason for deleting this product.');
        final number = 'DEL-${(id.hashCode.abs() % 9000000) + 1000000}';
        final delReq = {
          'id': id,
          'clientRequestId': id,
          'number': number,
          'targetType': 'Product',
          'targetProductId': prod['id'],
          'targetName': prod['name'],
          'targetCategoryName': prod['category'],
          'affectedProductCount': 1,
          'reason': reason,
          'status': 'Pending',
          'requestedBy': actor,
          'requestedByName': actorName,
          'createdAt': when,
          'localPending': true,
        };
        deletionRequests.insert(0, delReq);
        prod['status'] = 'Pending deletion approval';
        final approval = {
          'id': id,
          'clientRequestId': id,
          'type': 'DeleteProduct',
          'documentNumber': number,
          'summary': 'Futa bidhaa: ${prod['name']} (${prod['code']})',
          'locationName': prod['category'],
          'totalValueTzs': 0.0,
          'requestedBy': actor,
          'requestedByName': actorName,
          'createdAt': when,
          'resourceId': id,
          'reason': reason,
          'status': 'Pending',
          'localPending': true,
        };
        approvals.insert(0, approval);
        result['deletionRequest'] = delReq;
        result['approval'] = approval;
        break;

      case 'SaveDraft':
        final kind = c['kind'] == 'Transfer' ? 'Transfer' : 'Receiving';
        final draftId = '${c['draftId'] ?? id}';
        final existingIdx = drafts.indexWhere((d) => d['id'] == draftId);
        final lines = rows(c['lines']).isEmpty
            ? <Map<String, dynamic>>[]
            : buildLines(c['lines'], requireCost: kind == 'Receiving');
        final fromLoc = findLocation(c['fromLocationId']?.toString() ?? mainStoreId);
        final toLoc = findLocation((c['toLocationId'] ?? c['locationId'])?.toString() ?? mainStoreId);
        final supplier = kind == 'Receiving'
            ? resolveSupplier(c['supplierId'], c['supplierName'])
            : null;
        final draft = {
          'id': draftId,
          'kind': kind,
          'code': existingIdx >= 0
              ? drafts[existingIdx]['code']
              : 'DR-${(draftId.hashCode.abs() % 9000000) + 1000000}',
          'supplierId': supplier?['id'],
          'supplierName': supplier?['name'],
          'fromLocationId': fromLoc['id'],
          'fromLocationName': fromLoc['name'],
          'toLocationId': toLoc['id'],
          'toLocationName': toLoc['name'],
          'date': dateStr,
          'reference': '${c['reference'] ?? ''}'.trim().isEmpty ? null : '${c['reference']}'.trim(),
          'notes': '${c['notes'] ?? ''}'.trim().isEmpty ? null : '${c['notes']}'.trim(),
          'receivedByName': '${c['receivedByName'] ?? ''}'.trim().isEmpty ? null : '${c['receivedByName']}'.trim(),
          'lines': lines,
          'createdBy': actor,
          'createdByName': actorName,
          'updatedAt': when,
          'localPending': true,
        };
        if (existingIdx >= 0) {
          drafts[existingIdx] = draft;
        } else {
          drafts.insert(0, draft);
        }
        result['draft'] = draft;
        break;

      case 'DeleteDraft':
        final targetId = c['draftId'] ?? c['resourceId'];
        drafts.removeWhere((d) => d['id'] == targetId);
        break;

      case 'SubmitReceiving':
        final lines = buildLines(c['lines'], requireCost: true);
        final loc = findLocation((c['locationId'] ?? c['toLocationId'])?.toString() ?? mainStoreId);
        final supplier = resolveSupplier(c['supplierId'], c['supplierName']);
        final number = 'RCV-${dateStr.replaceAll('-', '')}-${(receivings.length + 1).toString().padLeft(3, '0')}';
        final totalUnits = lines.fold<int>(0, (s, l) => s + intVal(l['baseUnits']));
        final totalCost = lines.fold<double>(0, (s, l) => s + numVal(l['totalCostTzs']));
        final rcv = {
          'id': id,
          'clientRequestId': id,
          'number': number,
          'supplierId': supplier['id'],
          'supplierName': supplier['name'],
          'locationId': loc['id'],
          'locationName': loc['name'],
          'date': dateStr,
          'reference': '${c['reference'] ?? ''}'.trim().isEmpty ? null : '${c['reference']}'.trim(),
          'notes': '${c['notes'] ?? ''}'.trim().isEmpty ? null : '${c['notes']}'.trim(),
          'lines': lines,
          'totalBaseUnits': totalUnits,
          'totalCostTzs': totalCost,
          'status': 'Pending',
          'submittedBy': actor,
          'submittedByName': actorName,
          'submittedAt': when,
          'localPending': true,
        };
        receivings.insert(0, rcv);
        final approval = {
          'id': id,
          'clientRequestId': id,
          'type': 'Receiving',
          'documentNumber': number,
          'summary': '${supplier['name']} · ${lines.length} bidhaa ($totalUnits units)',
          'locationName': loc['name'],
          'totalValueTzs': totalCost,
          'requestedBy': actor,
          'requestedByName': actorName,
          'createdAt': when,
          'resourceId': id,
          'reason': rcv['reference'] ?? 'Receiving from ${supplier['name']}',
          'status': 'Pending',
          'localPending': true,
        };
        approvals.insert(0, approval);
        if (c['draftId'] != null) drafts.removeWhere((d) => d['id'] == c['draftId']);
        result['receiving'] = rcv;
        result['approval'] = approval;
        break;

      case 'PostTransfer':
        final lines = buildLines(c['lines'], requireCost: false);
        final fromLoc = findLocation(c['fromLocationId']?.toString() ?? mainStoreId);
        final toLoc = findLocation((c['toLocationId'] ?? c['locationId'])?.toString());
        require(fromLoc['id'] == mainStoreId && toLoc['id'] != mainStoreId, 'Choose a Bar or Kitchen destination.');
        final needed = <String, int>{};
        for (final l in lines) {
          final pid = '${l['productId']}';
          needed[pid] = (needed[pid] ?? 0) + intVal(l['baseUnits']);
        }
        for (final entry in needed.entries) {
          final prod = findProduct(entry.key);
          require(locBalance(prod, mainStoreId) >= entry.value,
              'Stock ya ${prod['name']} haitoshi Stoo kuu.');
        }
        final number = 'TRF-${dateStr.replaceAll('-', '')}-${(transfers.length + 1).toString().padLeft(3, '0')}';
        for (final l in lines) {
          final prod = findProduct(l['productId']);
          final qty = intVal(l['baseUnits']);
          adjustLocBalance(prod, mainStoreId, -qty);
          adjustLocBalance(prod, '${toLoc['id']}', qty);
          movements.insert(0, {
            'id': '$id-${l['productId']}',
            'barProductId': prod['id'],
            'productCode': prod['code'],
            'productName': prod['name'],
            'baseUnit': prod['baseUnit'],
            'movementType': 'TransferToFrontBar',
            'deltaMainStoreUnits': -qty,
            'deltaFrontBarUnits': qty,
            'balanceMainStoreAfter': prod['mainStoreUnits'],
            'balanceFrontBarAfter': prod['frontBarUnits'],
            'unitCostTzs': prod['costPriceTzs'],
            'referenceCode': number,
            'notes': 'Transfer ${fromLoc['name']} → ${toLoc['name']}',
            'createdAt': when,
            'localPending': true,
          });
        }
        final trf = {
          'id': id,
          'clientRequestId': id,
          'number': number,
          'fromLocationId': fromLoc['id'],
          'fromLocationName': fromLoc['name'],
          'toLocationId': toLoc['id'],
          'toLocationName': toLoc['name'],
          'date': dateStr,
          'reference': '${c['reference'] ?? ''}'.trim().isEmpty ? null : '${c['reference']}'.trim(),
          'notes': '${c['notes'] ?? ''}'.trim().isEmpty ? null : '${c['notes']}'.trim(),
          'receivedByName': '${c['receivedByName'] ?? ''}'.trim().isEmpty ? null : '${c['receivedByName']}'.trim(),
          'lines': lines,
          'totalBaseUnits': lines.fold<int>(0, (s, l) => s + intVal(l['baseUnits'])),
          'totalValueTzs': lines.fold<double>(0, (s, l) => s + numVal(l['totalCostTzs'])),
          'status': 'Posted',
          'createdBy': actor,
          'createdByName': actorName,
          'createdAt': when,
          'localPending': true,
        };
        transfers.insert(0, trf);
        if (c['draftId'] != null) drafts.removeWhere((d) => d['id'] == c['draftId']);
        result['transfer'] = trf;
        break;

      case 'SubmitStockCount':
        final rawCounts = rows(c['countLines']);
        require(rawCounts.isNotEmpty, 'Add at least one counted product.');
        final loc = findLocation(c['locationId']?.toString() ?? mainStoreId);
        final built = <Map<String, dynamic>>[];
        for (final cl in rawCounts) {
          final prod = findProduct(cl['productId']);
          final counted = intVal(cl['countedQty']);
          require(counted >= 0, 'Counted quantity cannot be negative.');
          final sys = locBalance(prod, '${loc['id']}');
          final diff = counted - sys;
          built.add({
            'productId': prod['id'],
            'productCode': prod['code'],
            'productName': prod['name'],
            'baseUnit': prod['baseUnit'] ?? 'Bottle',
            'systemQty': sys,
            'countedQty': counted,
            'difference': diff,
            'unitCostTzs': prod['costPriceTzs'],
            'varianceValueTzs': (diff * numVal(prod['costPriceTzs']) * 100).round() / 100,
          });
        }
        final hasDiff = built.any((l) => intVal(l['difference']) != 0);
        final reason = '${c['reason'] ?? ''}'.trim();
        require(!hasDiff || reason.length >= 2, 'Enter an explanation for the stock count difference.');
        final number = 'CNT-${dateStr.replaceAll('-', '')}-${(stockCounts.length + 1).toString().padLeft(3, '0')}';
        final shortage = built.where((l) => intVal(l['difference']) < 0).fold<int>(0, (s, l) => s + intVal(l['difference']).abs());
        final excess = built.where((l) => intVal(l['difference']) > 0).fold<int>(0, (s, l) => s + intVal(l['difference']));
        final netVal = built.fold<double>(0, (s, l) => s + numVal(l['varianceValueTzs']));
        final cnt = {
          'id': id,
          'clientRequestId': id,
          'number': number,
          'locationId': loc['id'],
          'locationName': loc['name'],
          'date': dateStr,
          'lines': built,
          'totalShortageUnits': shortage,
          'totalExcessUnits': excess,
          'netVarianceValueTzs': netVal,
          'reason': reason.isEmpty ? 'Stock count matches system balance.' : reason,
          'status': 'Pending',
          'submittedBy': actor,
          'submittedByName': actorName,
          'submittedAt': when,
          'localPending': true,
        };
        stockCounts.insert(0, cnt);
        final approval = {
          'id': id,
          'clientRequestId': id,
          'type': 'StockCount',
          'documentNumber': number,
          'summary': '${loc['name']} · ${built.length} bidhaa (Shortage: $shortage, Excess: $excess)',
          'locationName': loc['name'],
          'totalValueTzs': netVal,
          'requestedBy': actor,
          'requestedByName': actorName,
          'createdAt': when,
          'resourceId': id,
          'reason': cnt['reason'],
          'status': 'Pending',
          'localPending': true,
        };
        approvals.insert(0, approval);
        result['stockCount'] = cnt;
        result['approval'] = approval;
        break;

      case 'SubmitDamage':
        final prod = findProduct(c['productId']);
        final qty = intVal(c['quantity']);
        require(qty > 0, 'Enter a positive damaged quantity.');
        final reason = '${c['reason'] ?? ''}'.trim();
        require(reason.length >= 2, 'Enter a reason for the damage or wastage.');
        final loc = findLocation(c['locationId']?.toString() ?? mainStoreId);
        final sys = locBalance(prod, '${loc['id']}');
        require(qty <= sys, 'Damaged quantity exceeds available stock.');
        final number = 'DMG-${dateStr.replaceAll('-', '')}-${(damages.length + 1).toString().padLeft(3, '0')}';
        final category = '${c['category'] ?? 'Breakage'}';
        final loss = (qty * numVal(prod['costPriceTzs']) * 100).round() / 100;
        final dmg = {
          'id': id,
          'clientRequestId': id,
          'number': number,
          'locationId': loc['id'],
          'locationName': loc['name'],
          'productId': prod['id'],
          'productCode': prod['code'],
          'productName': prod['name'],
          'baseUnit': prod['baseUnit'] ?? 'Bottle',
          'quantity': qty,
          'systemQtyAtSubmit': sys,
          'unitCostTzs': prod['costPriceTzs'],
          'totalLossTzs': loss,
          'category': category,
          'reason': reason,
          'status': 'Pending',
          'submittedBy': actor,
          'submittedByName': actorName,
          'submittedAt': when,
          'localPending': true,
        };
        damages.insert(0, dmg);
        final approval = {
          'id': id,
          'clientRequestId': id,
          'type': 'Damage',
          'documentNumber': number,
          'summary': '${prod['name']} · -$qty ${prod['baseUnit']} ($category)',
          'locationName': loc['name'],
          'totalValueTzs': loss,
          'requestedBy': actor,
          'requestedByName': actorName,
          'createdAt': when,
          'resourceId': id,
          'reason': reason,
          'status': 'Pending',
          'localPending': true,
        };
        approvals.insert(0, approval);
        result['damage'] = dmg;
        result['approval'] = approval;
        break;

      case 'Decide':
        require(managerAuthorized ?? (state['actor']?['isManager'] == true), 'Manager authorization required.');
        final a = approvals.where((x) => x['id'] == c['resourceId'] || x['resourceId'] == c['resourceId']).firstOrNull;
        require(a != null && a['status'] == 'Pending', 'Submission is unavailable.');
        require(a!['requestedBy'] != actor, 'You cannot approve your own submission.');
        final decision = '${c['decision'] ?? ''}'.trim();
        require(decision.isNotEmpty, 'Enter the decision reason.');
        final approve = c['approve'] == true;
        final status = approve ? 'Approved' : 'Rejected';
        if (approve) {
          if (a['type'] == 'Receiving') {
            final rcv = receivings.firstWhere((r) => r['id'] == a['resourceId']);
            for (final l in rows(rcv['lines'])) {
              final prod = findProduct(l['productId']);
              final units = intVal(l['baseUnits']);
              final cost = numVal(l['costPerBaseUnitTzs']);
              if (cost > 0 && numVal(prod['costPriceTzs']) != cost) {
                if (numVal(prod['costPriceTzs']) > 0) {
                  priceChanges.insert(0, {
                    'id': '$id-${prod['id']}',
                    'productId': prod['id'],
                    'productCode': prod['code'],
                    'productName': prod['name'],
                    'previousCostTzs': prod['costPriceTzs'],
                    'newCostTzs': cost,
                    'supplierName': rcv['supplierName'],
                    'receivingNumber': rcv['number'],
                    'occurredAt': when,
                  });
                }
                prod['costPriceTzs'] = cost;
              }
              adjustLocBalance(prod, '${rcv['locationId']}', units);
              if (l['expiryDate'] != null) {
                expiryBatches.add({
                  'id': '$id-exp-${prod['id']}',
                  'productId': prod['id'],
                  'productCode': prod['code'],
                  'productName': prod['name'],
                  'baseUnit': prod['baseUnit'],
                  'locationId': rcv['locationId'],
                  'locationName': rcv['locationName'],
                  'baseUnits': units,
                  'expiryDate': l['expiryDate'],
                  'supplierName': rcv['supplierName'],
                  'receivingNumber': rcv['number'],
                  'recordedAt': when,
                });
              }
            }
          } else if (a['type'] == 'StockCount') {
            final cnt = stockCounts.firstWhere((x) => x['id'] == a['resourceId']);
            for (final l in rows(cnt['lines'])) {
              final diff = intVal(l['difference']);
              if (diff != 0) adjustLocBalance(findProduct(l['productId']), '${cnt['locationId']}', diff);
            }
          } else if (a['type'] == 'Damage') {
            final dmg = damages.firstWhere((x) => x['id'] == a['resourceId']);
            adjustLocBalance(findProduct(dmg['productId']), '${dmg['locationId']}', -intVal(dmg['quantity']));
          } else if (a['type'] == 'DeleteProduct') {
            final del = deletionRequests.firstWhere((x) => x['id'] == a['resourceId']);
            products.removeWhere((p) => p['id'] == del['targetProductId']);
          } else if (a['type'] == 'DeleteCategory') {
            final del = deletionRequests.firstWhere((x) => x['id'] == a['resourceId']);
            final oldName = '${del['targetCategoryName'] ?? del['targetName']}';
            final newName = '${del['reassignToCategoryName'] ?? ''}';
            if (newName.isNotEmpty) {
              for (final p in products.where((x) => '${x['category']}'.toLowerCase() == oldName.toLowerCase())) {
                p['category'] = newName;
              }
            }
            categories.removeWhere((x) => '${x['name']}'.toLowerCase() == oldName.toLowerCase());
          }
        }
        a.addAll({'status': status, 'decidedBy': actor, 'decidedByName': actorName, 'decidedAt': when, 'decision': decision, 'localPending': true});
        for (final list in [receivings, stockCounts, damages, deletionRequests]) {
          for (final doc in list.where((d) => d['id'] == a['resourceId'])) {
            doc.addAll({'status': status, 'decidedBy': actor, 'decidedByName': actorName, 'decidedAt': when, 'decision': decision});
          }
        }
        result['approval'] = a;
        break;

      default:
        throw StateError('Unsupported storekeeper operation.');
    }

    audit.insert(0, {
      'actorId': actor,
      'actorName': actorName,
      'action': c['operation'],
      'resourceId': id,
      'createdAt': when,
      'localPending': true,
    });
    state.addAll({
      'products': products,
      'suppliers': suppliers,
      'categories': categories,
      'deletionRequests': deletionRequests,
      'drafts': drafts,
      'receivings': receivings,
      'transfers': transfers,
      'stockCounts': stockCounts,
      'damages': damages,
      'approvals': approvals,
      'movements': movements,
      'priceChanges': priceChanges,
      'expiryBatches': expiryBatches,
      'audit': audit,
    });
    return result;
  }
}
