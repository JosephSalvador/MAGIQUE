import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';

void main() {
  group('Milestone 1 Shared UI Foundations', () {
    testWidgets('MagiqueStatusBadge.trafficLight maps strictly to traffic-light tokens', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                MagiqueStatusBadge.trafficLight(
                  status: 'In Store',
                  tone: TrafficLightTone.green,
                ),
                MagiqueStatusBadge.trafficLight(
                  status: 'Pending',
                  tone: TrafficLightTone.amber,
                ),
                MagiqueStatusBadge.trafficLight(
                  status: 'In Repair',
                  tone: TrafficLightTone.red,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('In Store'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('In Repair'), findsOneWidget);
      expect(TrafficLightTone.green.foreground, AppColors.successGreen);
      expect(TrafficLightTone.green.background, AppColors.successGreenBg);
      expect(TrafficLightTone.amber.foreground, AppColors.warningAmber);
      expect(TrafficLightTone.amber.background, AppColors.warningAmberBg);
      expect(TrafficLightTone.red.foreground, AppColors.dangerRed);
      expect(TrafficLightTone.red.background, AppColors.dangerRedBg);
    });

    testWidgets('StatusBadge simplifies equipment labels to 1-3 everyday words', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                StatusBadge(status: 'Available'),
                StatusBadge(status: 'On Location (Gig)'),
                StatusBadge(status: 'Personal Custody'),
                StatusBadge(status: 'Workshop Repair'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('In Store'), findsOneWidget);
      expect(find.text('At Event'), findsOneWidget);
      expect(find.text('With Staff'), findsOneWidget);
      expect(find.text('In Repair'), findsOneWidget);
    });

    testWidgets('MagiqueQuickStepper supports increment, decrement, and preset chips', (tester) async {
      int currentValue = 2;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => MagiqueQuickStepper(
                value: currentValue,
                min: 1,
                max: 20,
                presets: const [1, 5, 12],
                onChanged: (next) => setState(() => currentValue = next),
              ),
            ),
          ),
        ),
      );

      expect(find.text('2'), findsOneWidget);
      expect(find.text('+1'), findsOneWidget);
      expect(find.text('+5'), findsOneWidget);
      expect(find.text('+12'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
      expect(currentValue, 3);

      await tester.tap(find.byIcon(Icons.remove_rounded));
      await tester.pump();
      expect(currentValue, 2);

      await tester.tap(find.text('+5'));
      await tester.pump();
      expect(currentValue, 7);

      await tester.tap(find.text('+12'));
      await tester.pump();
      expect(currentValue, 19);

      // Clamped to max (20)
      await tester.tap(find.text('+5'));
      await tester.pump();
      expect(currentValue, 20);
    });

    testWidgets('ModulePageHeader hides eyebrow by default and omits empty subtitle', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ModulePageHeader(
                  eyebrow: 'HIDDEN EYEBROW',
                  title: 'All Assets',
                  subtitle: '',
                ),
                ModulePageHeader(
                  eyebrow: 'VISIBLE EYEBROW',
                  title: 'Settings',
                  subtitle: 'Short context',
                  showEyebrow: true,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('HIDDEN EYEBROW'), findsNothing);
      expect(find.text('All Assets'), findsOneWidget);
      expect(find.text('VISIBLE EYEBROW'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Short context'), findsOneWidget);
    });

    testWidgets('MagiqueStepUpPinDialog supports Swahili mode and 52x52 keypad', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      String? authorizedPin;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  authorizedPin = await MagiqueStepUpPinDialog.show<String>(
                    context: context,
                    title: 'Thibitisha',
                    summaryReceipt: const {'Kifaa': 'Sony FX6'},
                    authorizerLabel: 'Juma',
                    isSwahili: true,
                    onAuthorize: (pin) async => StepUpAuthOutcome<String>(
                      success: true,
                      data: pin,
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('MUHTASARI'), findsOneWidget);
      expect(find.text('Weka PIN · Juma'), findsOneWidget);
      expect(find.text('Ghairi'), findsOneWidget);

      await tester.tap(find.text('1'));
      await tester.tap(find.text('2'));
      await tester.tap(find.text('3'));
      await tester.tap(find.text('4'));
      await tester.pumpAndSettle();

      expect(authorizedPin, '1234');
    });

    testWidgets('TopHeaderBar filters fallback alerts by authorizedModules', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      addTearDown(state.dispose);
      state.setLanguage(AppLanguage.english);

      // Seed alerts across Users, Assets, and Bar
      state.employees.add(
        EmployeeAccount(
          id: 'emp-pend',
          code: 'EMP-901',
          name: 'Pending Staff',
          roleTitle: 'Waiter',
          department: 'Bar',
          lastLogin: 'Never',
          status: 'PendingActivation',
        ),
      );
      state.assetRequests.add(
        AssetRequest(
          id: 'req-pend',
          requestCode: 'AR-901',
          requesterName: 'Joel',
          requesterInitials: 'JM',
          department: 'Media',
          assetName: 'Camera',
          dates: 'Today',
          businessPurpose: 'Shoot',
          assetValue: 100000,
          valueTier: 'Medium',
          status: 'Pending',
        ),
      );
      state.grns.add(
        GrnRecord(
          id: 'grn-pend',
          grnCode: 'GRN-901',
          supplier: 'Supplier',
          units: 12,
          totalValueTzs: 250000,
          submissionTime: '10:00',
          status: 'Pending',
        ),
      );

      // Waiter only has systemHub + barInventory + settings -> must NOT see Users or Asset Ops alerts
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TopHeaderBar(state: state),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Operational Alerts'));
      await tester.pumpAndSettle();

      expect(find.textContaining('bar deliveries'), findsOneWidget);
      expect(find.textContaining('staff waiting'), findsNothing);
      expect(find.textContaining('asset requests'), findsNothing);
      expect(find.textContaining('in repair'), findsNothing);
    });

    testWidgets('MagiqueTopPanel defaults to neutral searchHint without invoices', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            appBar: MagiqueTopPanel(
              currentBusinessUnit: 'Magique Bar',
            ),
          ),
        ),
      );

      expect(find.text('Search tag or item...'), findsOneWidget);
      expect(find.textContaining('invoices'), findsNothing);
    });

    test('MagiqueStatusBadge.toneForStatus maps English and Swahili statuses accurately', () {
      // Regression: Partially Paid / Partial Paid must be Amber, not Green
      expect(MagiqueStatusBadge.toneForStatus('Partially Paid'), TrafficLightTone.amber);
      expect(MagiqueStatusBadge.toneForStatus('Partial Paid'), TrafficLightTone.amber);
      expect(MagiqueStatusBadge.toneForStatus('Waiting'), TrafficLightTone.amber);
      expect(MagiqueStatusBadge.toneForStatus('Pending'), TrafficLightTone.amber);

      // Maintenance & Out of Stock must be Red (matching In Repair)
      expect(MagiqueStatusBadge.toneForStatus('Maintenance'), TrafficLightTone.red);
      expect(MagiqueStatusBadge.toneForStatus('In Repair'), TrafficLightTone.red);
      expect(MagiqueStatusBadge.toneForStatus('Out of Stock'), TrafficLightTone.red);
      expect(MagiqueStatusBadge.toneForStatus('Overdue'), TrafficLightTone.red);
      expect(MagiqueStatusBadge.toneForStatus('Unpaid'), TrafficLightTone.red);
      expect(MagiqueStatusBadge.toneForStatus('Offline'), TrafficLightTone.red);
      expect(MagiqueStatusBadge.toneForStatus('Locked'), TrafficLightTone.red);
      expect(MagiqueStatusBadge.toneForStatus('Rejected'), TrafficLightTone.red);

      // Green
      expect(MagiqueStatusBadge.toneForStatus('Paid'), TrafficLightTone.green);
      expect(MagiqueStatusBadge.toneForStatus('Available'), TrafficLightTone.green);
      expect(MagiqueStatusBadge.toneForStatus('In Store'), TrafficLightTone.green);
      expect(MagiqueStatusBadge.toneForStatus('Clean'), TrafficLightTone.green);
      expect(MagiqueStatusBadge.toneForStatus('Ready'), TrafficLightTone.green);
      expect(MagiqueStatusBadge.toneForStatus('Online'), TrafficLightTone.green);

      // Swahili status tones
      expect(MagiqueStatusBadge.toneForStatus('Imelipwa'), TrafficLightTone.green);
      expect(MagiqueStatusBadge.toneForStatus('Kipo Stoo'), TrafficLightTone.green);
      expect(MagiqueStatusBadge.toneForStatus('Safi'), TrafficLightTone.green);
      expect(MagiqueStatusBadge.toneForStatus('Tayari'), TrafficLightTone.green);
      expect(MagiqueStatusBadge.toneForStatus('Mkondoni'), TrafficLightTone.green);

      expect(MagiqueStatusBadge.toneForStatus('Nusu'), TrafficLightTone.amber);
      expect(MagiqueStatusBadge.toneForStatus('Inasubiri'), TrafficLightTone.amber);
      expect(MagiqueStatusBadge.toneForStatus('Safisha'), TrafficLightTone.amber);
      expect(MagiqueStatusBadge.toneForStatus('Kwenye Kazi'), TrafficLightTone.amber);
      expect(MagiqueStatusBadge.toneForStatus('Kwa Mfanyakazi'), TrafficLightTone.amber);

      expect(MagiqueStatusBadge.toneForStatus('Imechelewa'), TrafficLightTone.red);
      expect(MagiqueStatusBadge.toneForStatus('Haijalipwa'), TrafficLightTone.red);
      expect(MagiqueStatusBadge.toneForStatus('Matengenezo'), TrafficLightTone.red);
    });

    testWidgets('StatusBadge renders Maintenance and Out of Stock in Red and Partially Paid in Amber', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                StatusBadge(status: 'Maintenance'),
                StatusBadge(status: 'Out of Stock'),
                StatusBadge(status: 'Partially Paid'),
              ],
            ),
          ),
        ),
      );

      final repairText = tester.widget<Text>(find.text('In Repair'));
      expect(repairText.style?.color, AppColors.dangerRed);

      final outOfStockText = tester.widget<Text>(find.text('Out of Stock'));
      expect(outOfStockText.style?.color, AppColors.dangerRed);

      final partialText = tester.widget<Text>(find.text('Partial'));
      expect(partialText.style?.color, AppColors.warningAmber);
    });

    testWidgets('MagiqueQuickStepper preset chips meet >= 48px touch target height', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MagiqueQuickStepper(
              value: 1,
              presets: const [1, 5, 12],
              onChanged: (_) {},
            ),
          ),
        ),
      );

      for (final label in const ['+1', '+5', '+12']) {
        final chipInkWell = find.ancestor(
          of: find.text(label),
          matching: find.byType(InkWell),
        );
        final size = tester.getSize(chipInkWell);
        expect(size.height, greaterThanOrEqualTo(48.0), reason: 'Chip $label height must be >= 48px');
        expect(size.width, greaterThanOrEqualTo(48.0), reason: 'Chip $label width must be >= 48px');
      }
    });

    testWidgets('TopHeaderBar gates quick asset search and Add Company by RBAC', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      addTearDown(state.dispose);
      state.setLanguage(AppLanguage.english);

      // 1. Waiter has neither AppModule.assetManagement nor registerNewCompany
      state.switchRole(UserRole.waiterFloorStaff);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TopHeaderBar(state: state),
          ),
        ),
      );

      expect(find.text('Search tag or asset...'), findsNothing);
      expect(find.byIcon(Icons.search_rounded), findsNothing);

      // Waiter is locked to a single company, so the scope control is a static
      // badge rather than a switcher — there is no menu, and therefore no
      // "Add Company" action to leak.
      expect(find.byTooltip('Select Company'), findsNothing);
      expect(find.text('Add Company'), findsNothing);

      // 2. Asset Store Keeper has AppModule.assetManagement, but NOT registerNewCompany
      state.switchRole(UserRole.assetStoreKeeper);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TopHeaderBar(state: state),
          ),
        ),
      );

      expect(find.text('Search tag or asset...'), findsOneWidget);

      // Asset Store Keeper is scoped to one company and cannot register new
      // companies, so the scope control stays a static badge with no Add Company.
      expect(find.byTooltip('Select Company'), findsNothing);
      expect(find.text('Add Company'), findsNothing);

      // 3. Managing Director (Group Owner) sees both Asset Search and Add Company
      state.switchRole(UserRole.managingDirector);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TopHeaderBar(state: state),
          ),
        ),
      );

      expect(find.text('Search tag or asset...'), findsOneWidget);

      await tester.tap(find.byTooltip('Select Company'));
      await tester.pumpAndSettle();
      expect(find.text('Add Company'), findsOneWidget);
    });
  });
}
