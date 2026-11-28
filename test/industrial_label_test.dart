import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/models/app_models.dart';
import 'package:magique_business_os/core/services/industrial_label_service.dart';

void main() {
  group('Industrial Physical Label & Barcode Engine Tests', () {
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

    test('Code128Pattern generates valid alternating bar/space sequences', () {
      final pattern = Code128Pattern.encode('AST-MQ-CAM-0042');
      expect(pattern, isNotEmpty);
      // Code 128 pattern is composed of digits 1, 2, 3, 4
      expect(RegExp(r'^[1-4]+$').hasMatch(pattern), isTrue);
      // Start B (6 modules) + data + checksum + stop (7 modules)
      expect(pattern.length, greaterThan(20));
    });

    test('ZPL II generator produces compliant Zebra industrial commands', () {
      const dualScanFormats = {
        IndustrialLabelFormat.square50,
        IndustrialLabelFormat.standardEquipment,
        IndustrialLabelFormat.flightCaseMaster,
        IndustrialLabelFormat.gatePassReceipt,
      };

      for (final format in IndustrialLabelFormat.values) {
        final zpl = IndustrialLabelService.generateZpl(sampleAsset, format);

        expect(zpl.startsWith('^XA'), isTrue, reason: 'ZPL must start with ^XA format header');
        expect(zpl.trim().endsWith('^XZ'), isTrue, reason: 'ZPL must terminate with ^XZ');
        expect(zpl.contains('^BQN'), isTrue, reason: 'ZPL must include native 2D QR Code ^BQN command');
        if (dualScanFormats.contains(format)) {
          expect(zpl.contains('^BCN'), isTrue, reason: 'Dual-scan ZPL format $format must include 1D Code-128 ^BCN command');
        }
        expect(zpl.contains('MQ-CAM-0042'), isTrue, reason: 'ZPL must include human-readable ShortTag');
        expect(zpl.contains('MAGIQUE'), isTrue, reason: 'ZPL must include company identification');
      }
    });

    test('TSPL generator produces compliant Xprinter/TSC desktop commands', () {
      final tspl = IndustrialLabelService.generateTspl(sampleAsset, IndustrialLabelFormat.standardEquipment);

      expect(tspl.contains('SIZE 58 mm, 40 mm'), isTrue);
      expect(tspl.contains('GAP 2 mm, 0 mm'), isTrue);
      expect(tspl.contains('QRCODE'), isTrue);
      expect(tspl.contains('BARCODE'), isTrue);
      expect(tspl.trim().endsWith('PRINT 1,1'), isTrue);
    });

    test('Square 50mm x 50mm format produces valid TSPL and ZPL specifications', () {
      final squareTspl = IndustrialLabelService.generateTspl(sampleAsset, IndustrialLabelFormat.square50);
      expect(squareTspl.contains('SIZE 50 mm, 50 mm'), isTrue);
      expect(squareTspl.contains('QRCODE'), isTrue);
      expect(squareTspl.contains('BARCODE'), isTrue);

      final squareZpl = IndustrialLabelService.generateZpl(sampleAsset, IndustrialLabelFormat.square50);
      expect(squareZpl.contains('^PW400'), isTrue); // 50mm * 8 dots
    });

    test('Label dimensions match industrial standards', () {
      expect(IndustrialLabelFormat.square50.widthMm, equals(50));
      expect(IndustrialLabelFormat.square50.heightMm, equals(50));
      expect(IndustrialLabelFormat.kd582Mini.widthMm, equals(48));
      expect(IndustrialLabelFormat.kd582Mini.heightMm, equals(25));
      expect(IndustrialLabelFormat.compactHardware.widthMm, equals(50));
      expect(IndustrialLabelFormat.compactHardware.heightMm, equals(25));
      expect(IndustrialLabelFormat.standardEquipment.widthMm, equals(58));
      expect(IndustrialLabelFormat.standardEquipment.heightMm, equals(40));
      expect(IndustrialLabelFormat.flightCaseMaster.widthMm, equals(100));
      expect(IndustrialLabelFormat.flightCaseMaster.heightMm, equals(150));
      expect(IndustrialLabelFormat.gatePassReceipt.widthMm, equals(80));
    });
  });
}
