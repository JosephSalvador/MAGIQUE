import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/bar_offline_journal.dart';

class MemoryBarStorage implements BarJournalStorage {
  final values = <String, String>{};
  bool fail = false;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    if (fail) throw StateError('Storage unavailable');
    values[key] = value;
  }
}

void main() {
  test('open tab orders survive a journal restart', () async {
    final storage = MemoryBarStorage();
    final journal = BarOfflineJournal(storage, 'till1');
    final entry = await journal.append(verifiedGrant: 'test-grant', operation: 'TabOrder',
      payload: {'venueTableId': 'table1', 'items': [{'barProductId': 'p1', 'quantity': 2}]});
    final pending = await BarOfflineJournal(storage, 'till1').pending();
    expect(pending.single.id, entry.id);
    expect(pending.single.operation, 'TabOrder');
  });
  test('persists entries across restart and retains acknowledgements', () async {
    final storage = MemoryBarStorage();
    final journal = BarOfflineJournal(storage, 'till1');
    final entries = await Future.wait([
      for (var i = 0; i < 4; i++)
        journal.append(verifiedGrant: 'test-grant', operation: 'CashOrder', payload: {'quantity': i + 1}),
    ]);
    final reopened = BarOfflineJournal(storage, 'till1');
    expect((await reopened.pending()).length, 4);
    await reopened.acknowledge(entries.first.id);
    expect((await reopened.pending()).length, 3);
  });

  test('refuses credentials and reports failed writes', () async {
    final storage = MemoryBarStorage();
    final journal = BarOfflineJournal(storage, 'till1');
    await expectLater(journal.append(verifiedGrant: 'test', operation: 'CashCollect',
        payload: {'pin': '1234'}), throwsArgumentError);
    storage.fail = true;
    await expectLater(journal.append(verifiedGrant: 'test', operation: 'CashCollect',
        payload: {'amount': 100}), throwsStateError);
    expect(await journal.pending(), isEmpty);
  });
}
