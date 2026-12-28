import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_hardware/services/workstation_hardware_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('document printing never falls back to an unrelated customer bill printer', () async {
    final store = WorkstationHardwareStore.instance;
    await store.load();
    final before = store.config.value;
    addTearDown(() => store.config.value = before);
    store.config.value = before.copyWith(printRoutes: {'customerBill': 'existing-receipt-printer'});
    for (final route in ['grn', 'stockTransfer', 'cashHandover', 'closeout', 'reports']) {
      await expectLater(BarBill.printDocument(route, Uint8List(0), 'test'), throwsA(isA<StateError>()));
    }
  });
}
