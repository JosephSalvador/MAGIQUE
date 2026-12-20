import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/bar_offline_journal.dart';
import 'package:magique_core/core/services/bar_stock_allocation.dart';

void main() {
  final workspace = <String, dynamic>{'products': [
    {'id': 'beer', 'name': 'Beer', 'trackingMode': 'CrateAndUnit', 'totsPerBottle': 25},
    {'id': 'food', 'name': 'Pilau', 'trackingMode': 'PortionOrService', 'availablePortions': 20},
  ]};
  Map<String, dynamic> line(int quantity) => {'barProductId': 'beer', 'barStationId': 'counter', 'quantity': quantity, 'saleMode': 'WholeUnit'};
  Map<String, dynamic> allocation(num units, {List<String> applied = const []}) => {
    'allocations': [{'productId': 'beer', 'stationId': 'counter', 'units': units}], 'appliedOrderIds': applied,
  };
  BarJournalEntry sale({bool acknowledged = false}) => BarJournalEntry(id: 'sale-1', grant: 'grant',
    operation: 'TabOrder', occurredUtc: DateTime.utc(2026), acknowledged: acknowledged,
    payload: {'unit': 'venue', 'localOrder': {'items': [line(3)]}});

  test('till blocks a deficit with missing or exhausted allocation', () {
    for (final n in [0, 2]) {
      expect(() => BarStockAllocation.validate(allocation(n), workspace, [], 'venue', [line(5)]), throwsStateError);
    }
  });
  test('a terminal cannot use another terminal allocation or another counter', () {
    expect(() => BarStockAllocation.validate(allocation(4), workspace, [], 'venue', [line(5)]), throwsStateError);
    expect(() => BarStockAllocation.validate(allocation(4), workspace, [], 'venue', [{...line(1), 'barStationId': 'vip'}]), throwsStateError);
    BarStockAllocation.validate(allocation(4), workspace, [], 'venue', [line(4)]);
  });
  test('pending sales and acknowledged sales both consume an older snapshot', () {
    for (final acknowledged in [false, true]) {
      expect(() => BarStockAllocation.validate(allocation(4), workspace, [sale(acknowledged: acknowledged)], 'venue', [line(2)]), throwsStateError);
      BarStockAllocation.validate(allocation(4), workspace, [sale(acknowledged: acknowledged)], 'venue', [line(1)]);
    }
  });
  test('new snapshot does not deduct a synced sale twice even if acknowledgement was lost', () {
    BarStockAllocation.validate(allocation(1, applied: ['sale-1']), workspace, [sale()], 'venue', [line(1)]);
  });
  test('mapped menu items consume the shared kitchen material allocation', () {
    final mapped = <String, dynamic>{'products': [
      {'id': 'half', 'name': 'Half chicken', 'trackingMode': 'PortionOrService', 'kitchenSourceId': 'chicken', 'kitchenUnitsPerSale': 2},
      {'id': 'chicken', 'name': 'Chicken quarters', 'trackingMode': 'CrateAndUnit'},
    ]};
    final stock = <String, dynamic>{'allocations': [{'productId': 'chicken', 'stationId': null, 'units': 3}]};
    final item = {'barProductId': 'half', 'barStationId': 'kitchen', 'quantity': 2, 'saleMode': 'Portion'};
    expect(() => BarStockAllocation.validate(stock, mapped, [], 'venue', [item]), throwsStateError);
    BarStockAllocation.validate(stock, mapped, [], 'venue', [{...item, 'quantity': 1}]);
  });
  test('tracked kitchen portions require a device allocation', () {
    expect(() => BarStockAllocation.validate(allocation(4), workspace, [], 'venue', [
      {'barProductId': 'food', 'barStationId': 'kitchen', 'quantity': 1, 'saleMode': 'Portion'},
    ]), throwsStateError);
  });
}
