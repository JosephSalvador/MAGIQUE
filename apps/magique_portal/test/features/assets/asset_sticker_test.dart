import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_portal/features/assets/asset_management_screen.dart';
import 'package:magique_portal/features/assets/presentation/components/asset_sticker_preview.dart';
import 'package:magique_portal/features/assets/presentation/tabs/industrial_label_tab.dart';

void main() {
  group('50mm × 50mm Asset Sticker Redesign Tests', () {
    late AppState state;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      state = AppState();
      state.setLanguage(AppLanguage.english);
      state.assets.addAll([
        const AssetItem(
          id: '1',
          code: 'AST-001',
          shortTag: 'MQ-0042',
          name: 'Sony Alpha A7 IV Camera',
          serialNumber: 'SN-100200',
          category: 'Camera Gear',
          status: 'Available',
          valueTzs: 9800000,
        ),
      ]);
    });

    test('TSPL square50 Hybrid generates inverted header, ECC-H QR, Code-128, and English footer', () {
      final asset = state.assets.first;
      const options = AssetStickerOptions(
        square50Mode: Square50LayoutMode.hybrid,
        returnContact: '+255 712 345 678',
      );

      final tspl = IndustrialLabelService.generateTspl(
        asset,
        IndustrialLabelFormat.square50,
        options: options,
      );

      expect(tspl.contains('SIZE 50 mm, 50 mm'), isTrue);
      expect(tspl.contains('REVERSE 0,0,400,44'), isTrue);
      expect(tspl.contains('QRCODE 254,60,H,5,A,0,"${asset.displayTag}"'), isTrue);
      expect(tspl.contains('BARCODE 44,234,"128"'), isTrue);
      expect(tspl.contains('PROPERTY OF MAGIQUE GROUP - +255 712 345 678'), isTrue);
      // Dynamic location/shelf should not clutter the physical sticker
      expect(tspl.contains('LOC:'), isFalse);
    });

    test('TSPL square50 QR Hero omits 1D barcode and uses large centered ECC-H QR', () {
      final asset = state.assets.first;
      const options = AssetStickerOptions(square50Mode: Square50LayoutMode.qrHero);

      final tspl = IndustrialLabelService.generateTspl(
        asset,
        IndustrialLabelFormat.square50,
        options: options,
      );

      expect(tspl.contains('QRCODE 120,62,H,6,A,0,"${asset.displayTag}"'), isTrue);
      expect(tspl.contains('BARCODE '), isFalse);
      expect(tspl.contains('PROPERTY OF MAGIQUE GROUP'), isTrue);
    });

    test('ZPL square50 generates ECC-H QR and clean English footer for both modes', () {
      final asset = state.assets.first;

      final hybridZpl = IndustrialLabelService.generateZpl(
        asset,
        IndustrialLabelFormat.square50,
        options: const AssetStickerOptions(square50Mode: Square50LayoutMode.hybrid),
      );
      expect(hybridZpl.contains('^BQN,2,4^FDHA,${asset.displayTag}^FS'), isTrue);
      expect(hybridZpl.contains('^BCN,62,Y,N,N^FD${asset.displayTag}^FS'), isTrue);
      expect(hybridZpl.contains('PROPERTY OF MAGIQUE GROUP'), isTrue);

      final heroZpl = IndustrialLabelService.generateZpl(
        asset,
        IndustrialLabelFormat.square50,
        options: const AssetStickerOptions(square50Mode: Square50LayoutMode.qrHero),
      );
      expect(heroZpl.contains('^BQN,2,6^FDHA,${asset.displayTag}^FS'), isTrue);
      expect(heroZpl.contains('^BCN'), isFalse);
    });

    test('Vector PDF generator builds valid multi-page PDF for 50x50mm Hybrid and QR Hero', () async {
      final batch = state.assets.take(2).toList();

      final hybridPdf = await IndustrialLabelService.generateStickerPdfBytes(
        batch,
        IndustrialLabelFormat.square50,
        options: const AssetStickerOptions(square50Mode: Square50LayoutMode.hybrid),
      );
      expect(hybridPdf.length, greaterThan(500));
      expect(utf8.decode(hybridPdf.take(5).toList()), '%PDF-');

      final heroPdf = await IndustrialLabelService.generateStickerPdfBytes(
        batch,
        IndustrialLabelFormat.square50,
        options: const AssetStickerOptions(
          square50Mode: Square50LayoutMode.qrHero,
          returnContact: 'magiquegroup.tz',
        ),
      );
      expect(heroPdf.length, greaterThan(500));
      expect(utf8.decode(heroPdf.take(5).toList()), '%PDF-');
    });

    testWidgets('AssetStickerPreview renders all formats cleanly without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final asset = state.assets.first;

      for (final fmt in IndustrialLabelFormat.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: AssetStickerPreview.fromAsset(
                  asset: asset,
                  format: fmt,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(asset.displayTag), findsAtLeastNWidgets(1));
      }
    });

    testWidgets('IndustrialLabelTab renders 50x50mm Dual Code and updates footer hotline', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: IndustrialLabelTab(state: state),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default 50x50 Dual Code shows PROPERTY OF MAGIQUE GROUP and 50x50mm badge
      expect(find.text('PROPERTY OF MAGIQUE GROUP'), findsOneWidget);
      expect(find.text('50×50 MM'), findsOneWidget);

      // Enter optional hotline and verify footer updates live
      await tester.enterText(find.byType(TextField), '+255 712 000 111');
      await tester.pumpAndSettle();
      expect(find.text('PROPERTY OF MAGIQUE GROUP • +255 712 000 111'), findsOneWidget);
    });

    testWidgets('AssetManagementScreen Sticker Studio handles empty assets without crashing and updates when synced', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final emptyState = AppState();
      emptyState.setLanguage(AppLanguage.english);
      emptyState.navigateToModule(AppModule.assetManagement, subScreenIndex: 5);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssetManagementScreen(state: emptyState),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Print Tag'), findsOneWidget);
      expect(find.text('No Assets'), findsOneWidget);

      // Simulate background sync completing after tab is already open
      emptyState.assets.add(
        const AssetItem(
          id: 'sync-1',
          code: 'AST-1011',
          shortTag: 'MQ-1011',
          name: 'Shure ULXD4D Receiver',
          serialNumber: 'SH-9988',
          category: 'Audio Gear',
          status: 'Available',
          valueTzs: 4200000,
        ),
      );
      emptyState.toggleLanguage();
      emptyState.toggleLanguage();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('PROPERTY OF MAGIQUE GROUP'), findsOneWidget);
      expect(find.text('MQ-1011'), findsAtLeastNWidgets(1));
    });

    testWidgets('IndustrialLabelTab tolerates inspectedAsset absent from state.assets and duplicate IDs', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const inspected = AssetItem(
        id: 'paged-only-id',
        code: 'AST-900',
        shortTag: 'MQ-CBL-01',
        name: 'XLR Stage Snake 50m × 24ch',
        serialNumber: '',
        category: 'Cables',
        status: 'Available',
        valueTzs: 650000,
      );

      // Duplicate entry sharing id '1' plus missing inspected id
      state.assets.add(state.assets.first);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: IndustrialLabelTab(
                state: state,
                inspectedAsset: inspected,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('MQ-CBL-01'), findsAtLeastNWidgets(1));
      expect(find.text('PROPERTY OF MAGIQUE GROUP'), findsOneWidget);
    });
  });
}
