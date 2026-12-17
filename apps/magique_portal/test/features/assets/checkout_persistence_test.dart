import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';

AssetRequest _createTestRequest() {
  return AssetRequest(
    id: '1',
    requestCode: 'AR-2026-001',
    assetId: '1',
    requesterName: 'Test Requester',
    requesterInitials: 'TR',
    department: 'Production & Media',
    assetName: 'Sony Alpha A7 IV Camera',
    status: 'Approved',
    dates: '20–23 Mar 2026',
    startDate: DateTime(2026, 3, 20),
    endDate: DateTime(2026, 3, 23),
    businessPurpose: 'Commercial shoot for Serengeti Breweries',
    assetValue: 9800000,
    valueTier: 'High value',
  );
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });
  test('checkoutAssetRequest updates state and retains status across syncAllLiveDataFromApi', () async {
    final state = AppState();
    final req = _createTestRequest();
    state.assetRequests.add(req);

    // Perform check-out
    state.checkoutAssetRequest(req.id, waybillNumber: 'WB-TEST-999', notes: 'Checked out for sound stage');
    expect(req.status, 'Checked Out');
    expect(req.waybillNumber, 'WB-TEST-999');

    // Simulate background sync with backend / refresh
    await state.syncAllLiveDataFromApi();

    // Verify status does NOT revert back to Approved or Pending
    final refreshedReq = state.assetRequests.firstWhere((r) => r.id == req.id);
    expect(refreshedReq.status, 'Checked Out');
    expect(refreshedReq.waybillNumber, 'WB-TEST-999');

    // Perform check-in
    state.checkInAssetRequest(req.id);
    expect(refreshedReq.status, 'Returned');

    // Sync again and verify it stays Returned
    await state.syncAllLiveDataFromApi();
    expect(refreshedReq.status, 'Returned');
  });

  testWidgets('DataTable view toggles and renders requisitions table cleanly', (tester) async {
    final state = AppState();
    state.setLanguage(AppLanguage.english);
    final req = _createTestRequest();
    state.assetRequests.add(req);

    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: IncomingRequisitionsTab(state: state),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify DataTable is rendered by default on wide screen
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text(req.requestCode), findsWidgets);
    expect(find.text('Check-Out'), findsWidgets);

    // Switch to Cards view
    final cardsViewButton = find.byTooltip('Cards');
    if (cardsViewButton.evaluate().isNotEmpty) {
      await tester.tap(cardsViewButton);
      await tester.pumpAndSettle();
      expect(find.byType(DataTable), findsNothing);
    }
  });
}
