import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void seed({bool expired = false}) {
    const pepper = 'test-device-key';
    final verifier = Hmac(sha256, utf8.encode(pepper)).convert(utf8.encode('staff:1234')).toString();
    FlutterSecureStorage.setMockInitialValues({
      'bar_till_id': 'test-till',
      'bar_staff_unit_station_staff': jsonEncode({
        'pepper': pepper, 'verifier': verifier, 'grant': 'test-grant',
        'role': 'BarCashier', 'failures': 0, 'lockedUntil': 0,
        'expiresUtc': DateTime.now().toUtc().add(Duration(hours: expired ? -1 : 1)).toIso8601String(),
      }),
    });
  }

  test('PIN and role are checked before a journal write', () async {
    seed();
    final till = BarOfflineTill();
    await expectLater(till.authenticate('unit', 'station', 'staff', '0000'), throwsStateError);
    await expectLater(till.record('unit', 'station', 'staff', '1234', 'CashOrder', {}), throwsStateError);
    final entry = await till.record('unit', 'station', 'staff', '1234', 'CashConfirm', {'batchRef': 'batch', 'amount': 100});
    expect((await till.entries()).single.id, entry.id);
    expect(entry.toJson().toString(), isNot(contains('1234')));
  });

  test('expired grants and repeated incorrect PINs are rejected', () async {
    seed(expired: true);
    await expectLater(BarOfflineTill().authenticate('unit', 'station', 'staff', '1234'), throwsStateError);
    seed();
    final till = BarOfflineTill();
    for (var i = 0; i < 5; i++) {
      await expectLater(till.authenticate('unit', 'station', 'staff', '0000'), throwsStateError);
    }
    await expectLater(till.authenticate('unit', 'station', 'staff', '1234'), throwsStateError);
  });
}
