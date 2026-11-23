import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/models/app_models.dart' hide InvoiceLineItem;
import 'package:magique_business_os/core/models/invoice_models.dart';
import 'package:magique_business_os/core/services/esc_pos_receipt_service.dart';
import 'package:magique_business_os/core/services/hardware_scanner_service.dart';
import 'package:magique_business_os/core/state/app_state.dart';

void main() {
  group('Peripheral Device Hardware Integration Tests', () {
    final sampleInvoice = Invoice(
      id: 'inv-test-01',
      invoiceNumber: 'INV-TEST-2026-001',
      businessUnitId: 'bu-studios',
      businessUnitName: 'Magique Studios',
      registeredClient: const ClientProfile(
        id: 'client-01',
        name: 'Azam Media Group',
        tinNumber: '123-456-789',
        vrnNumber: '40012345',
        billingAddress: 'Tabata Relini, Dar es Salaam',
      ),
      currencyCode: 'TZS',
      exchangeRate: 1.0,
      documentType: DocumentType.taxInvoice,
      status: InvoiceStatus.sent,
      issueDate: DateTime(2026, 11, 19, 10, 30),
      dueDate: DateTime(2026, 12, 3),
      items: const [
        InvoiceLineItem(
          id: 'item-1',
          description: 'Cinema Rig Rental (3 Days)',
          quantity: 2,
          unitPrice: 1500000,
          applyVat: true,
        ),
      ],
    );

    final sampleAsset = AssetItem(
      id: 'ast-cam-0042',
      businessUnitId: 'bu-studios',
      businessUnitName: 'Magique Studios',
      code: 'AST-MQ-CAM-0042',
      shortTag: 'MQ-CAM-0042',
      name: 'Sony FX6 Cinema Camera Body',
      serialNumber: '4081927',
      category: 'Cameras',
      trackingType: AssetTrackingType.serialized,
      totalQuantity: 1,
      availableQuantity: 1,
      valueTzs: 16500000,
      officeLocation: 'Oysterbay Studio Hub',
      storageLocationNote: 'Pelican Case #4',
      status: 'Available',
    );

    test('ESC/POS Cash Drawer Kick bytes match hardware RJ11 standard (ESC p)', () {
      final pin2Bytes = EscPosReceiptService.buildCashDrawerKickBytes(pin5: false);
      expect(pin2Bytes, containsAllInOrder([0x1B, 0x40, 0x1B, 0x70, 0x00, 0x19, 0xFA]));

      final pin5Bytes = EscPosReceiptService.buildCashDrawerKickBytes(pin5: true);
      expect(pin5Bytes, containsAllInOrder([0x1B, 0x40, 0x1B, 0x70, 0x01, 0x19, 0xFA]));
    });

    test('ESC/POS Invoice Receipt generates valid byte stream with cut and drawer pulse', () {
      final receiptBytes = EscPosReceiptService.buildInvoiceReceiptBytes(
        sampleInvoice,
        width: ReceiptPaperWidth.width80mm,
        kickCashDrawer: true,
        language: AppLanguage.swahili,
      );

      expect(receiptBytes, isNotEmpty);
      // Starts with ESC @ (Init)
      expect(receiptBytes.sublist(0, 2), equals([0x1B, 0x40]));
      // Contains company and invoice details
      final text = String.fromCharCodes(receiptBytes.where((b) => b >= 32 && b <= 126));
      expect(text.contains('MAGIQUE GROUP'), isTrue);
      expect(text.contains('INV-TEST-2026-001'), isTrue);
      expect(text.contains('Azam Media Group'), isTrue);
      expect(text.contains('Cinema Rig Rental'), isTrue);
      // Contains paper cut command [0x1D, 0x56, 0x42, 0x00]
      expect(receiptBytes, containsAllInOrder([0x1D, 0x56, 0x42, 0x00]));
      // Contains cash drawer kick pulse [0x1B, 0x70, 0x00, 0x19, 0xFA]
      expect(receiptBytes, containsAllInOrder([0x1B, 0x70, 0x00, 0x19, 0xFA]));
    });

    test('ESC/POS Asset Gate Pass Voucher generates valid warehouse hand-over slip', () {
      final voucherBytes = EscPosReceiptService.buildAssetVoucherBytes(
        asset: sampleAsset,
        custodian: 'Asha Daniel (Sound Engineer)',
        eventOrProject: 'Serengeti Music Festival',
        actionType: 'DISPATCH',
        language: AppLanguage.english,
      );

      final text = String.fromCharCodes(voucherBytes.where((b) => b >= 32 && b <= 126));
      expect(text.contains('MAGIQUE ASSET LOGISTICS'), isTrue);
      expect(text.contains('OUTBOUND GATE PASS'), isTrue);
      expect(text.contains('MQ-CAM-0042'), isTrue);
      expect(text.contains('Sony FX6 Cinema Camera Body'), isTrue);
      expect(text.contains('DISPATCHED BY:'), isTrue);
      expect(text.contains('RECEIVED BY:'), isTrue);
      // Terminated with paper cut
      expect(voucherBytes, containsAllInOrder([0x1D, 0x56, 0x42, 0x00]));
    });

    test('HardwareScannerService dispatches simulated laser scans to registered listeners', () {
      final scanner = HardwareScannerService.instance;
      String? receivedScan;

      scanner.registerListener('test_listener', (barcode) {
        receivedScan = barcode;
      });

      scanner.simulateScan('MQ-CAM-0042');
      expect(receivedScan, equals('MQ-CAM-0042'));
      expect(scanner.lastScannedBarcode.value, equals('MQ-CAM-0042'));

      scanner.unregisterListener('test_listener');
      receivedScan = null;
      scanner.simulateScan('MQ-DRONE-009');
      // Should not receive because unregistered
      expect(receivedScan, isNull);
    });
  });
}
