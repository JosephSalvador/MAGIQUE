import 'bar_local_workspace.dart';
import 'bar_offline_journal.dart';

/// Quantities use 1/10000 of a bottle, matching backend decimal precision.
class BarStockAllocation {
  static void validate(Map<String, dynamic> snapshot, Map<String, dynamic> workspace,
      List<BarJournalEntry> journal, String unit, List<Map<String, dynamic>> requested) {
    final available = <(String, String?), int>{};
    for (final row in BarLocalWorkspace.rows(snapshot['allocations'])) {
      final key = (row['productId'] as String, row['stationId'] as String?);
      available[key] = (available[key] ?? 0) + ((row['units'] as num) * 10000).round();
    }
    final applied = (snapshot['appliedOrderIds'] as List? ?? []).toSet();
    final products = {for (final p in BarLocalWorkspace.rows(workspace['products'])) p['id']: p};
    final recipes = {for (final r in BarLocalWorkspace.rows(workspace['recipes'])) r['id']: r};
    void consume(Map<String, dynamic> line) {
      final quantity = line['quantity'] as num? ?? 0;
      if (quantity <= 0 || quantity != quantity.roundToDouble()) throw StateError('Invalid quantity.');
      void debit(String id, num units, {bool ingredient = false, bool kitchen = false}) {
        final product = products[id];
        if (product == null) throw StateError('Refresh the product catalog.');
        final portions = product['trackingMode'] == 'PortionOrService';
        if (portions && product['availablePortions'] == null && !ingredient) return;
        final key = (id, portions || kitchen ? null : line['barStationId'] as String?);
        final remaining = (available[key] ?? 0) - (units * 10000).round();
        if (remaining < 0) throw StateError('Allocation haitoshi kwa ${product['name']}. Msimamizi aongeze stock ya POS hii.');
        available[key] = remaining;
      }
      if (line['drinkRecipeId'] != null) {
        final recipe = recipes[line['drinkRecipeId']];
        if (recipe == null) throw StateError('Refresh the recipe catalog.');
        final ingredients = BarLocalWorkspace.rows(recipe['ingredients']);
        if (ingredients.isEmpty) throw StateError('Recipe ingredients unavailable.');
        for (final ingredient in ingredients) {
          if (!ingredient.containsKey('totUnits')) throw StateError('Refresh the recipe catalog.');
          final id = ingredient['barProductId'] as String;
          final tots = ingredient['totUnits'] as num? ?? 0;
          final yield = (products[id]?['totsPerBottle'] as num? ?? 25).clamp(1, 1000000);
          debit(id, tots > 0 ? tots * quantity / yield : (ingredient['servingsCount'] as num? ?? 0) * quantity, ingredient: true);
        }
      } else {
        final id = line['barProductId'] as String;
        final source = products[id]?['kitchenSourceId'] as String?;
        if (source != null) {
          debit(source, quantity * (products[id]?['kitchenUnitsPerSale'] as num? ?? 1), kitchen: true);
          return;
        }
        if (products[id]?['category']?.toString().toLowerCase() == 'malighafi') throw StateError('Stock material cannot be sold.');
        final mode = line['saleMode'];
        final tots = mode == 'SingleTot' ? 1 : mode == 'DoubleTot' ? 2 : 0;
        final yield = (products[id]?['totsPerBottle'] as num? ?? 25).clamp(1, 1000000);
        debit(id, tots == 0 ? quantity : quantity * tots / yield);
      }
    }
    // An acknowledgement alone does not update a previously downloaded balance.
    for (final entry in journal.where((e) => e.payload['unit'] == unit && !applied.contains(e.id))) {
      if (entry.operation != 'CashOrder' && entry.operation != 'TabOrder') continue;
      final order = entry.payload['localOrder'] as Map?;
      for (final line in BarLocalWorkspace.rows(order?['items'])) { consume(line); }
    }
    for (final line in requested) { consume(line); }
  }
}
