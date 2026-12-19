import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/bar_local_workspace.dart';
import 'package:magique_core/core/services/bar_offline_journal.dart';

void main() {
  final base = <String, dynamic>{
    'products': [
      {'id': 'p', 'name': 'Beer', 'defaultStationId': 's', 'priceTzs': 5000,
        'trackingMode': 'CrateAndUnit', 'counterSealedUnits': 10, 'counterOpenFraction': 0,
        'totsPerBottle': 25}
    ],
    'stations': [{'id': 's', 'name': 'Bar'}], 'recipes': [], 'zones': [],
    'activeOrders': [], 'stationTickets': [],
  };
  BarJournalEntry entry(String id, String operation, Map<String, dynamic> payload) =>
      BarJournalEntry(id: id, grant: 'signed', operation: operation,
        occurredUtc: DateTime.utc(2026), payload: {'unit': 'u', ...payload});

  test('Local orders, payment and issue project onto the normal workspace', () {
    final items = [<String, dynamic>{'barProductId': 'p', 'saleMode': 'WholeUnit', 'quantity': 2}];
    BarLocalWorkspace.validateStock(base, items);
    final order = BarLocalWorkspace.order(base, orderId: BarLocalWorkspace.id(),
      label: 'T1', waiter: 'Asha', mode: 'PayFirst', items: items);
    final ticket = (order['tickets'] as List).first as Map;
    final entries = [
      entry('a', 'CashOrder', {'localOrder': order}),
      entry('b', 'OrderPayment', {'localOrderId': order['id'], 'amount': 10000}),
      entry('c', 'TicketPhase', {'localTicketId': ticket['id'], 'phase': 'Preparing'}),
      entry('d', 'TicketIssue', {'localTicketId': ticket['id']}),
    ];
    final projected = BarLocalWorkspace.project(base, entries, 'u');
    final saved = (projected['activeOrders'] as List).first as Map;
    final issued = (projected['stationTickets'] as List).first as Map;
    expect(saved['paymentStatus'], 'Paid');
    expect(issued['status'], 'Issued');
    expect(issued['prepPhase'], 'Preparing');
    expect(((projected['products'] as List).first as Map)['counterSealedUnits'], 8);
    expect(((base['products'] as List).first as Map)['counterSealedUnits'], 10);
  });

  test('Rejects quantities exceeding cached stock', () {
    expect(() => BarLocalWorkspace.validateStock(base, [
      {'barProductId': 'p', 'saleMode': 'WholeUnit', 'quantity': 11}
    ]), throwsStateError);
  });

  test('An unrelated pending energy drink cannot block nyama choma', () {
    final workspace = <String, dynamic>{
      'products': [
        {'id': 'nyama', 'name': 'Nyama Choma', 'trackingMode': 'PortionOrService', 'availablePortions': 5},
        {'id': 'energy', 'name': 'Energy Drink', 'trackingMode': 'CrateAndUnit',
          'counterSealedUnits': 0, 'counterOpenFraction': 0},
      ],
      'stationTickets': [
        {'status': 'Queued', 'items': [{'barProductId': 'energy', 'quantity': 2}]},
      ],
    };
    expect(() => BarLocalWorkspace.validateStock(workspace, [
      {'barProductId': 'nyama', 'quantity': 1, 'saleMode': 'Portion'},
    ]), returnsNormally);
    expect(() => BarLocalWorkspace.validateStock(workspace, [
      {'barProductId': 'energy', 'quantity': 1, 'saleMode': 'WholeUnit'},
    ]), throwsStateError);
  });
}
