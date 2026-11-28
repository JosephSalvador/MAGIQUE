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
      state.assets.addAll([
        const AssetItem(
          id: '1',
          code: 'AST-001',
          shortTag: 'MQ-0001',
          name: 'Sony Alpha A7 IV Camera',
          serialNumber: 'SN-100200',
          category: 'Camera Gear',
          status: 'Available',
          trackingType: AssetTrackingType.bulkQuantity,
          valueTzs: 9800000,
          totalQuantity: 2,
          availableQuantity: 2,
        ),
        const AssetItem(
          id: '8',
          code: 'AST-008',
          shortTag: 'MQ-0008',
          name: 'Soundcraft Signature 16 Mixer',
          serialNumber: 'SN-800200',
          category: 'Audio Gear',
          status: 'Available',
          valueTzs: 4500000,
          totalQuantity: 1,
          availableQuantity: 1,
        ),
        const AssetItem(
          id: '9',
          code: 'AST-009',
          shortTag: 'MQ-0009',
          name: 'Aputure LS 600d Pro Light',
          serialNumber: 'SN-900200',
          category: 'Lighting',
          status: 'Available',
          valueTzs: 7200000,
          totalQuantity: 1,
          availableQuantity: 1,
        ),
      ]);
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

    test('AssetItem computed properties enforce single source of truth for store availability', () {
      // 1. Available asset
      const availableCam = AssetItem(
        id: 'test-1',
        code: 'AST-001',
        shortTag: 'MQ-0001',
        name: 'Sony A7 IV',
        serialNumber: 'SN-001',
        category: 'Cameras',
        status: 'Available',
        valueTzs: 5000000,
        totalQuantity: 1,
        availableQuantity: 1,
      );
      expect(availableCam.isAvailableInStore, true);
      expect(availableCam.computedAvailableQuantity, 1);
      expect(availableCam.whoHasItDisplay, 'In Store');

      // 2. Assigned serialized asset (even if raw availableQuantity was 1)
      const assignedLaptop = AssetItem(
        id: 'test-2',
        code: 'AST-002',
        shortTag: 'MQ-0002',
        name: 'MacBook Pro',
        serialNumber: 'SN-002',
        category: 'Computers',
        status: 'Personal Custody',
        assignedTo: 'Baraka Peter',
        valueTzs: 7000000,
        totalQuantity: 1,
        availableQuantity: 1, // Raw inconsistency
      );
      expect(assignedLaptop.isAssigned, true);
      expect(assignedLaptop.isAvailableInStore, false);
      expect(assignedLaptop.computedAvailableQuantity, 0);
      expect(assignedLaptop.whoHasItDisplay, 'Baraka Peter');

      // 3. Asset under repair (AtWorkshopRepair / raw pascal case)
      const repairLens = AssetItem(
        id: 'test-3',
        code: 'AST-003',
        shortTag: 'MQ-0003',
        name: 'Sony 24-70mm',
        serialNumber: 'SN-003',
        category: 'Cameras',
        status: 'AtWorkshopRepair',
        damagePendingAssessment: true,
        valueTzs: 4000000,
        totalQuantity: 1,
        availableQuantity: 1, // Raw inconsistency
      );
      expect(repairLens.isUnderRepair, true);
      expect(repairLens.normalizedStatus, 'Workshop Repair');
      expect(repairLens.isAvailableInStore, false);
      expect(repairLens.computedAvailableQuantity, 0);
      expect(repairLens.whoHasItDisplay, 'Kwa Fundi (Workshop)');
    });
  });
}
