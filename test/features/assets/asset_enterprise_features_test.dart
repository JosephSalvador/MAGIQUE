import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/models/app_models.dart';
import 'package:magique_business_os/core/services/csv_export_service.dart';
import 'package:magique_business_os/core/state/app_state.dart';
import 'package:magique_business_os/features/assets/presentation/components/asset_cycle_count_dialog.dart';

void main() {
  group('Asset Enterprise Upgrades & State Tests', () {
    late AppState state;

    setUp(() {
      state = AppState();
    });

    test('Multi-item Gig Packing Manifest batch dispatch works accurately', () {
      final camera = state.assets.firstWhere((a) => a.id == '1');
      final mixer = state.assets.firstWhere((a) => a.id == '8');

      final initialAvailCam = camera.availableQuantity;
      final initialAvailMixer = mixer.availableQuantity;

      final staged = [
        ManifestStagedItem(asset: camera, quantity: 1),
        ManifestStagedItem(asset: mixer, quantity: 1),
      ];

      final count = state.dispatchManifestBatch(
        items: staged,
        custodianName: 'Baraka Mnyika',
        purpose: 'InterCompanyLending',
        projectName: 'Wasafi Festival 2026',
        borrowingBusinessUnitId: '22222222-2222-2222-2222-222222222222',
        borrowingBusinessUnitName: 'Magique Luxury Lounge',
      );

      expect(count, 2);

      // Verify availability was decremented
      final updatedCam = state.assets.firstWhere((a) => a.id == '1');
      final updatedMixer = state.assets.firstWhere((a) => a.id == '8');

      expect(updatedCam.availableQuantity, initialAvailCam - 1);
      expect(updatedMixer.availableQuantity, initialAvailMixer - 1);

      // Verify inter-company loan state
      expect(updatedCam.isLoaned, true);
      expect(updatedCam.loanedToBusinessUnitName, 'Magique Luxury Lounge');

      // Verify checkout records created
      final records = state.assetCheckoutHistory.where((r) => r.projectName == 'Wasafi Festival 2026').toList();
      expect(records.length, 2);
      expect(records.first.borrowingBusinessUnitName, 'Magique Luxury Lounge');
    });

    test('Bulk check-in by Gig ingests all gear in 1 action', () {
      // First dispatch available gear to a distinct gig
      final gear = state.assets.firstWhere((a) => a.id == '9');
      state.dispatchManifestBatch(
        items: [ManifestStagedItem(asset: gear, quantity: 1)],
        custodianName: 'Driver Juma',
        purpose: 'GigOrProject',
        projectName: 'Zanzibar Retreat Shoot',
      );

      // Now run bulk check-in for the gig
      final returnedCount = state.bulkCheckInGig('Zanzibar Retreat Shoot');
      expect(returnedCount, greaterThanOrEqualTo(1));

      // Check all records for this gig are marked returned
      final unreturned = state.assetCheckoutHistory
          .where((r) => r.projectName == 'Zanzibar Retreat Shoot' && r.returnedAt == null)
          .toList();
      expect(unreturned.isEmpty, true);
    });

    test('Preventive maintenance logging updates interval and clears overdue alert', () {
      final item = state.assets.firstWhere((a) => a.id == '1');

      final initialLogsCount = state.preventiveMaintenanceLogs.length;

      state.logPreventiveMaintenance(
        assetId: item.id,
        taskDescription: 'Sensor Ultrasonic Cleaning',
        costTzs: 150000,
        technicianName: 'Sony Authorized Center DSM',
        nextServiceDueDate: DateTime.now().add(const Duration(days: 120)),
      );

      expect(state.preventiveMaintenanceLogs.length, initialLogsCount + 1);

      final updated = state.assets.firstWhere((a) => a.id == item.id);
      expect(updated.lastServiceDate, isNotNull);
      expect(updated.nextServiceDueDate, isNotNull);
      expect(updated.isServiceDue, false);
    });

    test('FAR CSV Generator formats TRA / IFRS depreciation schedule columns', () {
      final csv = CsvExportService.generateFixedAssetRegisterCsv(state.assets);

      // Verify standard inventory header columns exist
      expect(csv.contains('AssetTag'), true);
      expect(csv.contains('AssetCode'), true);
      expect(csv.contains('CostTZS'), true);
      expect(csv.contains('SalvageValueTZS'), true);
      expect(csv.contains('DepreciationMethod'), true);
      expect(csv.contains('MonthlyDepreciationTZS'), true);
      expect(csv.contains('AccumulatedDepreciationTZS'), true);
      expect(csv.contains('CurrentValueTZS'), true);
      expect(csv.contains('ServiceDue'), true);
    });

    test('Cycle Count Reconciliation CSV generator compares book vs physical counts', () {
      final auditedBu = state.businessUnits.first;
      final verifiedAssets = state.assets.take(2).toList();
      final missingAssets = state.assets.skip(2).take(1).toList();
      final foreignTags = ['LNG-CHAIR-001'];

      final csv = CsvExportService.generateStocktakeReconciliationCsv(
        businessUnitName: auditedBu.name,
        officeLocation: 'Masaki Creative Hub, Dar es Salaam',
        verifiedAssets: verifiedAssets,
        missingAssets: missingAssets,
        foreignScannedTags: foreignTags,
      );

      expect(csv.contains('Stocktake Location: Masaki Creative Hub'), true);
      expect(csv.contains('VERIFIED_PRESENT'), true);
      expect(csv.contains('UNACCOUNTED_MISSING'), true);
      expect(csv.contains('LNG-CHAIR-001'), true);
    });

    testWidgets('AssetCycleCountDialog renders and responds to search input', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssetCycleCountDialog(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify dialog title and elements
      expect(find.text('Physical Asset Stocktake & Cycle Count'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.textContaining('Progress:'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Enter a valid asset tag
      await tester.enterText(find.byType(TextField), 'MQ-0001');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // Verified count increments
      expect(find.text('Verified Present (1)'), findsOneWidget);
    });
  });
}
