import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';

AssetRequest _createTestRequest({
  String id = '1',
  String requestCode = 'AR-2026-001',
  String status = 'Pending',
  String requesterName = 'Joel Mrema',
}) {
  return AssetRequest(
    id: id,
    requestCode: requestCode,
    assetId: '1',
    requesterName: requesterName,
    requesterInitials: 'JM',
    department: 'Production & Media',
    assetName: 'Sony Alpha A7 IV Camera',
    status: status,
    dates: '20–23 Mar 2026',
    startDate: DateTime(2026, 3, 20),
    endDate: DateTime(2026, 3, 23),
    businessPurpose: 'Commercial shoot for Serengeti Breweries',
    assetValue: 9800000,
    valueTier: 'High value',
  );
}

AssetItem _createTestAsset({
  String id = '1',
  String code = 'AST-001',
  String name = 'Sony Alpha A7 IV Camera',
  String status = 'Available',
}) {
  return AssetItem(
    id: id,
    code: code,
    name: name,
    serialNumber: 'SN-100200',
    category: 'Camera Gear',
    status: status,
    valueTzs: 9800000,
  );
}

void main() {
  testWidgets('Approving an Asset Requisition must prompt MagiqueStepUpPinDialog and sign with PIN', (tester) async {
    final state = AppState();
    state.setLanguage(AppLanguage.english);
    final targetReq = _createTestRequest(status: 'Pending');
    state.assetRequests.add(targetReq);
    expect(state.assetRequests.isNotEmpty, isTrue);
    expect(targetReq.status.toLowerCase(), 'pending');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: IncomingRequisitionsTab(state: state),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify requisition card is present
    expect(find.text(targetReq.requestCode), findsOneWidget);

    // Tap Approve button
    final approveBtn = find.widgetWithText(ElevatedButton, 'Approve');
    expect(approveBtn, findsWidgets);
    await tester.ensureVisible(approveBtn.first);
    await tester.pumpAndSettle();
    await tester.tap(approveBtn.first);
    await tester.pumpAndSettle();

    // Verify Step-Up PIN modal opens with title, authorizer label, and requisition code in summary receipt
    expect(find.byType(MagiqueStepUpPinDialog<bool>), findsOneWidget);
    expect(find.text('Approve Request'), findsOneWidget);
    expect(find.text(targetReq.requestCode), findsWidgets);
    expect(find.textContaining(state.currentPersona.name), findsOneWidget);

    // Enter 4-digit PIN '1234'
    await tester.enterText(find.byType(TextField), '1234');
    await tester.pumpAndSettle();

    // Verify dialog closes and requisition is now approved
    expect(find.byType(MagiqueStepUpPinDialog<bool>), findsNothing);
    expect(targetReq.status, 'Approved');

    // Verify immutable audit log recorded PIN verification
    expect(state.securityAuditLogs.any((l) => l.action == 'APPROVE_ASSET_REQUEST' && l.isSuccess), isTrue);
  });

  testWidgets('Declining an Asset Requisition prompts decline reason and then MagiqueStepUpPinDialog', (tester) async {
    final state = AppState();
    state.setLanguage(AppLanguage.english);
    final targetReq = _createTestRequest(status: 'Pending');
    state.assetRequests.add(targetReq);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: IncomingRequisitionsTab(state: state),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap Decline button
    final declineBtn = find.widgetWithText(OutlinedButton, 'Decline');
    expect(declineBtn, findsWidgets);
    await tester.ensureVisible(declineBtn.first);
    await tester.pumpAndSettle();
    await tester.tap(declineBtn.first);
    await tester.pumpAndSettle();

    // Verify reason dialog appears
    expect(find.text('Decline Reason'), findsOneWidget);
    final proceedBtn = find.widgetWithText(ElevatedButton, 'Next');
    expect(proceedBtn, findsOneWidget);
    await tester.tap(proceedBtn);
    await tester.pumpAndSettle();

    // Verify Step-Up PIN dialog appears with Decline title
    expect(find.byType(MagiqueStepUpPinDialog<bool>), findsOneWidget);
    expect(find.text('Decline Request'), findsOneWidget);

    // Enter 4-digit PIN '5678'
    await tester.enterText(find.byType(TextField), '5678');
    await tester.pumpAndSettle();

    // Verify dialog closes, status is Rejected, and audit log is created
    expect(find.byType(MagiqueStepUpPinDialog<bool>), findsNothing);
    expect(targetReq.status, 'Rejected');
    expect(state.securityAuditLogs.any((l) => l.action == 'REJECT_ASSET_REQUEST' && l.isSuccess), isTrue);
  });

  testWidgets('Approved requisition remains Approved after sync and refresh, and unsynced requests are preserved', (tester) async {
    final state = AppState();
    state.setLanguage(AppLanguage.english);
    final targetReq = _createTestRequest(status: 'Pending');
    state.assetRequests.add(targetReq);
    expect(targetReq.status, 'Pending');

    // 1. Approve the request
    state.approveAssetRequest(targetReq.id, pin: '1234');
    expect(targetReq.status, 'Approved');
    expect(state.locallyApprovedRequestIds.contains(targetReq.id), isTrue);

    // 2. Submit a new request as staff member (e.g. Joseph)
    final newReq = await state.submitAssetRequest(
      assetName: 'Shure SM7B Microphone',
      businessPurpose: 'Podcast recording session',
      department: 'Audio Production',
      dates: '25-27 Mar 2026',
      assetValue: 1200000,
    );
    expect(state.assetRequests.any((r) => r.id == newReq.id), isTrue);

    // 3. Simulate sync / refresh with remote backend returning Pending
    await state.syncAllLiveDataFromApi();

    // Verify original approved request is STILL Approved (sticky status reconciliation)
    final refreshedTarget = state.assetRequests.firstWhere((r) => r.id == targetReq.id || r.requestCode == targetReq.requestCode);
    expect(refreshedTarget.status, 'Approved');

    // Verify Joseph's newly submitted request was preserved and not wiped out
    expect(state.assetRequests.any((r) => r.requestCode == newReq.requestCode), isTrue);
  });

  testWidgets('ConcertDispatchTab renders staged item from initialAssetId without IntrinsicHeight or ScaffoldMessenger errors', (tester) async {
    final state = AppState();
    state.setLanguage(AppLanguage.english);
    final firstAsset = _createTestAsset();
    state.assets.add(firstAsset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConcertDispatchTab(
              state: state,
              initialAssetId: firstAsset.id,
              onNavigateToReturn: (_, __) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(firstAsset.name), findsWidgets);
    expect(find.textContaining('Authorize & Dispatch'), findsOneWidget);
  });

  testWidgets('Approved requisition can be handed over via quick modal in IncomingRequisitionsTab', (tester) async {
    final state = AppState();
    state.setLanguage(AppLanguage.english);
    final approvedReq = _createTestRequest(status: 'Approved');
    state.assetRequests.add(approvedReq);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: IncomingRequisitionsTab(state: state),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Check-Out button is present on approved card
    final checkoutBtn = find.widgetWithText(ElevatedButton, 'Check-Out');
    expect(checkoutBtn, findsOneWidget);

    // Click Check-Out button
    await tester.ensureVisible(checkoutBtn);
    await tester.pumpAndSettle();
    await tester.tap(checkoutBtn);
    await tester.pumpAndSettle();

    // Verify quick modal appears right on top of Requisitions tab without leaving
    expect(find.text('CHECK OUT'), findsOneWidget);
    expect(find.text(approvedReq.requesterName), findsWidgets);
    expect(find.text('Issue Pass'), findsOneWidget);

    // Confirm Check-Out
    await tester.tap(find.text('Issue Pass'));
    await tester.pumpAndSettle();

    // Verify Gate Pass dialog pops up directly!
    expect(find.text('MAGIQUE GROUP · GATE PASS'), findsOneWidget);
    expect(find.text(approvedReq.requesterName), findsWidgets);
  });

  testWidgets('Desktop clicking requisition row opens right Inspector Panel with lifecycle stepper and dossier', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState();
    state.setLanguage(AppLanguage.english);
    final targetReq = _createTestRequest(status: 'Pending');
    state.assetRequests.add(targetReq);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: IncomingRequisitionsTab(state: state),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Before click, Inspector panel is not visible
    expect(find.text('Asset Request'), findsNothing);

    // Tap on the requisition row/card
    await tester.tap(find.text(targetReq.requestCode));
    await tester.pumpAndSettle();

    // Now Desktop Right Inspector Panel is open with complete dossier & lifecycle
    expect(find.text('Asset Request'), findsOneWidget);
    expect(find.text('STAGE'), findsOneWidget);
    expect(find.text('1. Requested'), findsOneWidget);
    expect(find.text('2. PIN Approved'), findsOneWidget);
  });

  testWidgets('Mobile clicking requisition row opens modal bottom sheet with lifecycle stepper', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState();
    state.setLanguage(AppLanguage.english);
    final targetReq = _createTestRequest(status: 'Pending');
    state.assetRequests.add(targetReq);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: IncomingRequisitionsTab(state: state),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap on the requisition row on mobile
    final targetFinder = find.text(targetReq.requestCode);
    await tester.ensureVisible(targetFinder);
    await tester.pumpAndSettle();
    await tester.tap(targetFinder);
    await tester.pumpAndSettle();

    // Verify Bottom Sheet opened
    expect(find.text('Asset Request'), findsOneWidget);
    expect(find.text('STAGE'), findsOneWidget);
    expect(find.byType(DraggableScrollableSheet), findsOneWidget);
  });

  testWidgets('Checking in a dispatched requisition from inspector panel marks it Returned and restores asset to Available', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState();
    state.setLanguage(AppLanguage.english);
    final targetReq = _createTestRequest(status: 'Checked Out');
    state.assetRequests.add(targetReq);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: IncomingRequisitionsTab(state: state),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open Inspector
    await tester.tap(find.text(targetReq.requestCode));
    await tester.pumpAndSettle();

    // Verify Check-In button in inspector panel (or data table)
    final checkInBtn = find.widgetWithText(ElevatedButton, 'Check-In').last;
    expect(checkInBtn, findsOneWidget);

    // Tap Check-In
    await tester.ensureVisible(checkInBtn);
    await tester.pumpAndSettle();
    await tester.tap(checkInBtn);
    await tester.pumpAndSettle();

    // Verify return check-in dialog
    expect(find.text('CHECK IN'), findsOneWidget);
    expect(find.text('Mark Returned'), findsOneWidget);

    // Confirm Return
    await tester.tap(find.text('Mark Returned'));
    await tester.pumpAndSettle();

    // Verify Requisition is now Returned
    expect(targetReq.status, 'Returned');
  });
}
