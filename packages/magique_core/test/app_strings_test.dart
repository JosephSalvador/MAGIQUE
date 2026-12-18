import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';

void main() {
  group('AppStrings concise bilingual contract', () {
    test('English getters use plain everyday 1-3 word labels without camera copy', () {
      final s = AppStrings.of(AppLanguage.english);

      expect(s.btnScanCamera, 'Scan Tag');
      expect(s.btnScanCamera.toLowerCase(), isNot(contains('camera')));
      expect(s.assetMasterTitle, 'All Assets');
      expect(s.assetMasterSubtitle, isEmpty);
      expect(s.enterPin, 'Enter PIN');
      expect(s.confirmLabel, 'Confirm');
      expect(s.cancelLabel, 'Cancel');
      expect(s.verifyingPin, 'Verifying...');
      expect(s.moreOptions, 'More Options');
      expect(s.moreDetails, 'More Details');
      expect(s.usePassword, 'Use Password');
      expect(s.deliveryReceiptRef, 'Delivery Receipt #');
      expect(s.barQueueTab, 'Order Queue');
      expect(s.barShiftCash, 'Shift Cash');
      expect(s.unpaidBillsLabel, 'Unpaid Bills');
      expect(s.clientsLabel, 'Clients');
      expect(s.statusInStore, 'In Store');
      expect(s.statusAtEvent, 'At Event');
      expect(s.statusWithStaff, 'With Staff');
      expect(s.statusInRepair, 'In Repair');
    });

    test('Swahili getters use plain everyday 1-3 word labels without camera copy', () {
      final s = AppStrings.of(AppLanguage.swahili);

      expect(s.btnScanCamera, 'Skani Stika');
      expect(s.btnScanCamera.toLowerCase(), isNot(contains('kamera')));
      expect(s.assetMasterTitle, 'Vifaa Vyote');
      expect(s.assetMasterSubtitle, isEmpty);
      expect(s.enterPin, 'Weka PIN');
      expect(s.confirmLabel, 'Thibitisha');
      expect(s.cancelLabel, 'Ghairi');
      expect(s.verifyingPin, 'Inahakiki...');
      expect(s.moreOptions, 'Zaidi');
      expect(s.moreDetails, 'Maelezo Zaidi');
      expect(s.usePassword, 'Tumia Neno la Siri');
      expect(s.deliveryReceiptRef, 'Risiti ya Mzigo');
      expect(s.barQueueTab, 'Foleni ya Oda');
      expect(s.barShiftCash, 'Hesabu ya Siku');
      expect(s.unpaidBillsLabel, 'Madeni');
      expect(s.clientsLabel, 'Wateja');
      expect(s.statusInStore, 'Kipo Stoo');
      expect(s.statusAtEvent, 'Kwenye Kazi');
      expect(s.statusWithStaff, 'Kwa Mfanyakazi');
      expect(s.statusInRepair, 'Matengenezo');
    });
  });
}
