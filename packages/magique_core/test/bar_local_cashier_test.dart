import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/bar_local_cashier.dart';
import 'package:magique_core/core/services/bar_offline_journal.dart';

Map<String, dynamic> _baseCheckpoint({List<String> appliedCommands = const []}) => {
      'actor': {'id': 'cashier-1', 'fullName': 'Rehema', 'isManager': false},
      'appliedCommands': appliedCommands,
      'waiters': [
        {'id': 'w1', 'name': 'Asha', 'total': 80000, 'remaining': 80000},
      ],
      'bills': [
        {
          'id': 'b1',
          'number': '#1042',
          'waiterId': 'w1',
          'waiterName': 'Asha',
          'table': 'T1',
          'total': 50000,
          'remaining': 50000,
          'pendingSigned': false,
        },
        {
          'id': 'b2',
          'number': '#1043',
          'waiterId': 'w1',
          'waiterName': 'Asha',
          'table': 'T2',
          'total': 30000,
          'remaining': 30000,
          'pendingSigned': false,
        },
      ],
      'accounts': [
        {
          'id': 'acc1',
          'name': 'ABC Company',
          'total': 100000,
          'bills': [
            {
              'id': 'd1',
              'orderId': '#0990',
              'original': 60000,
              'remaining': 60000,
              'createdAt': '2026-12-26T18:00:00Z',
            },
            {
              'id': 'd2',
              'orderId': '#0991',
              'original': 40000,
              'remaining': 40000,
              'createdAt': '2026-12-27T10:00:00Z',
            },
          ],
        },
      ],
      'requests': [],
      'receipts': [],
      'submissions': [],
      'closures': [],
      'audit': [],
    };

BarJournalEntry _entry(String id, Map<String, dynamic> command,
        {String actor = 'cashier-1',
        String actorName = 'Rehema',
        String actorRole = 'BarCashier'}) =>
    BarJournalEntry(
      id: id,
      grant: 'grant-1',
      operation: 'CashierCommand',
      occurredUtc: DateTime.utc(2026, 12, 27, 19, 0),
      payload: {
        'unit': 'venue-1',
        'localUser': actor,
        'actorName': actorName,
        'actorRole': actorRole,
        'cashierServer': 'https://office.local',
        'command': {'requestId': id, ...command},
      },
    );

void main() {
  test('Offline Cash + M-Pesa projection updates waiter balance and marks receipts localPending', () {
    final e1 = _entry('11111111111111111111111111111111', {
      'operation': 'AddPayment',
      'waiterId': 'w1',
      'amount': 30000,
      'method': 'Cash',
      'reference': '',
    });
    final e2 = _entry('22222222222222222222222222222222', {
      'operation': 'AddPayment',
      'waiterId': 'w1',
      'amount': 20000,
      'method': 'M-Pesa',
      'reference': 'MPX78214',
    });

    final view = BarLocalCashier.project(
      _baseCheckpoint(),
      [e1, e2],
      'venue-1',
      'cashier-1',
      'https://office.local',
    );

    final waiter = (view['waiters'] as List).single as Map;
    expect(waiter['total'], 80000);
    expect(waiter['remaining'], 30000);
    final receipts = (view['receipts'] as List).cast<Map>();
    expect(receipts.length, 2);
    expect(receipts.every((r) => r['localPending'] == true), isTrue);
  });

  test('Already-applied server commands are not double-applied during projection', () {
    final e1 = _entry('11111111111111111111111111111111', {
      'operation': 'AddPayment',
      'waiterId': 'w1',
      'amount': 30000,
      'method': 'Cash',
      'reference': '',
    });

    final view = BarLocalCashier.project(
      _baseCheckpoint(appliedCommands: ['11111111-1111-1111-1111-111111111111']),
      [e1],
      'venue-1',
      'cashier-1',
      'https://office.local',
    );

    final waiter = (view['waiters'] as List).single as Map;
    expect(waiter['remaining'], 80000);
    expect((view['receipts'] as List), isEmpty);
  });

  test('Offline debt payment allocates oldest bill first and prevents overpayment', () {
    final state = _baseCheckpoint();
    final res = BarLocalCashier.apply(
      state,
      {
        'requestId': '33333333333333333333333333333333',
        'operation': 'PayDebt',
        'accountId': 'acc1',
        'amount': 70000,
        'method': 'Cash',
        'reference': '',
      },
      'cashier-1',
      'Rehema',
      DateTime.utc(2026, 12, 27, 19, 10),
    );

    expect(res['success'], isTrue);
    expect(res['savedLocally'], isTrue);
    expect(res['remaining'], 30000);

    final acc = (state['accounts'] as List).single as Map;
    final debts = (acc['bills'] as List).cast<Map>();
    expect(debts[0]['remaining'], 0); // oldest #0990 paid off first
    expect(debts[1]['remaining'], 30000); // newer #0991 reduced by 10,000

    expect(
      () => BarLocalCashier.apply(
        state,
        {
          'requestId': '44444444444444444444444444444444',
          'operation': 'PayDebt',
          'accountId': 'acc1',
          'amount': 50000,
          'method': 'Cash',
          'reference': '',
        },
        'cashier-1',
        'Rehema',
        DateTime.utc(2026, 12, 27, 19, 15),
      ),
      throwsStateError,
    );
  });
}
