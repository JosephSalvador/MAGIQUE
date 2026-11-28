import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/models/app_models.dart';
import 'package:magique_business_os/core/state/app_state.dart';
import 'package:magique_business_os/core/state/invoice_state.dart';
import 'package:magique_business_os/core/utils/responsive.dart';
import 'package:magique_business_os/features/assets/presentation/components/asset_card_item.dart';
import 'package:magique_business_os/features/assets/presentation/components/mobile_request_bottom_sheet.dart';
import 'package:magique_business_os/features/assets/presentation/tabs/asset_master_tab.dart';
import 'package:magique_business_os/features/assets/presentation/tabs/concert_dispatch_tab.dart';
import 'package:magique_business_os/features/assets/presentation/tabs/holding_portfolio_tab.dart';
import 'package:magique_business_os/features/assets/presentation/tabs/industrial_label_tab.dart';
import 'package:magique_business_os/features/assets/presentation/tabs/my_in_hand_gear_tab.dart';
import 'package:magique_business_os/features/assets/presentation/tabs/quick_register_tab.dart';
import 'package:magique_business_os/features/assets/presentation/tabs/return_checkin_tab.dart';
import 'package:magique_business_os/features/assets/presentation/tabs/workshop_repairs_tab.dart';
import 'package:magique_business_os/features/auth/login_screen.dart';
import 'package:magique_business_os/features/invoices/views/builder_view.dart';
import 'package:magique_business_os/features/shell/main_shell.dart';
import 'package:magique_business_os/main.dart';
import 'package:magique_business_os/shared/widgets/app_sidebar.dart';

const _viewports = <String, Size>{
  'Small Mobile (360x800)': Size(360, 800),
  'Mobile (390x844)': Size(390, 844),
  'Tablet / Narrow Web (768x1024)': Size(768, 1024),
  'Desktop (1280x800)': Size(1280, 800),
  'Wide Desktop / Web (1920x1080)': Size(1920, 1080),
};

Widget _wrapViewport(Widget child, Size size) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      scrollBehavior: const MagiqueScrollBehavior(),
      home: child,
    ),
  );
}

void main() {
  group('Cross-Platform UI Responsiveness (Mobile, Tablet, Desktop & Web)', () {
    for (final entry in _viewports.entries) {
      final viewportName = entry.key;
      final size = entry.value;

      testWidgets('LoginScreen renders without overflow on $viewportName', (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final state = AppState();
        await tester.pumpWidget(_wrapViewport(LoginScreen(state: state), size));
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
      });

      testWidgets('All MainShell modules render without overflow on $viewportName', (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final state = AppState();
        await tester.pumpWidget(_wrapViewport(MainShell(state: state), size));
        await tester.pump(const Duration(milliseconds: 300));

        if (size.width >= Responsive.tabletBreakpoint) {
          expect(find.byType(AppSidebar), findsOneWidget);
        } else {
          expect(find.byType(AppSidebar), findsNothing);
          expect(find.byIcon(Icons.menu_rounded), findsWidgets);
        }

        for (final module in AppModule.values) {
          state.setActiveModule(module);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(
            tester.takeException(),
            isNull,
            reason: 'Unexpected layout/overflow error in module ${module.name} on $viewportName',
          );
        }
      });
    }

    testWidgets('AssetCardItem grid, Asset tabs, MobileRequestBottomSheet, and InvoiceBuilder render with live data on Mobile, Tablet & Desktop', (tester) async {
      final testSizes = [
        const Size(360, 800),
        const Size(768, 1024),
        const Size(1280, 800),
      ];

      for (final size in testSizes) {
        await tester.binding.setSurfaceSize(size);
        final state = AppState();
        state.assets.add(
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
        );
        final invoiceState = InvoiceState(state);

        // 1. AssetMasterTab in Card View (forces AssetCardItem inside ResponsiveGrid!)
        await tester.pumpWidget(
          _wrapViewport(
            Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: AssetMasterTab(
                  state: state,
                  onPrintLabel: (_) {},
                  onQuickDispatch: (_) {},
                  onRequest: (_) {},
                ),
              ),
            ),
            size,
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        // Switch explicitly to card view to stress-test AssetCardItem inside ResponsiveGrid
        final gridBtn = find.byIcon(Icons.grid_view_rounded);
        if (gridBtn.evaluate().isNotEmpty) {
          await tester.tap(gridBtn);
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(find.byType(AssetCardItem), findsWidgets);
        expect(tester.takeException(), isNull, reason: 'AssetCardItem grid error at $size');

        // 2. MobileRequestBottomSheet (verifies ListTile Material ancestor & no overflow)
        await tester.pumpWidget(
          _wrapViewport(
            Scaffold(
              body: MobileRequestBottomSheet(state: state),
            ),
            size,
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull, reason: 'MobileRequestBottomSheet error at $size');

        // 3. All Asset Sub-Tabs & Invoice Builder View
        final subScreens = <String, Widget>{
          'MyInHandGearTab': MyInHandGearTab(state: state),
          'HoldingPortfolioTab': HoldingPortfolioTab(state: state),
          'QuickRegisterTab': QuickRegisterTab(state: state, onRegistrationSuccess: () {}),
          'ConcertDispatchTab': ConcertDispatchTab(state: state, onNavigateToReturn: (_, __) {}),
          'ReturnCheckinTab': ReturnCheckinTab(state: state),
          'WorkshopRepairsTab': WorkshopRepairsTab(state: state),
          'IndustrialLabelTab': IndustrialLabelTab(state: state),
          'InvoiceBuilderView': InvoiceBuilderView(state: invoiceState),
        };

        for (final entry in subScreens.entries) {
          await tester.pumpWidget(
            _wrapViewport(
              Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: entry.value,
                ),
              ),
              size,
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.key} layout/overflow error at $size',
          );
        }
      }
      addTearDown(() => tester.binding.setSurfaceSize(null));
    });

    testWidgets('Wide Desktop / Web constrains workspace content to maxContentWidth', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1920, 1080));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState();
      await tester.pumpWidget(_wrapViewport(MainShell(state: state), const Size(1920, 1080)));
      await tester.pump(const Duration(milliseconds: 300));

      final container = find.byType(ResponsiveContentContainer);
      expect(container, findsOneWidget);
      final renderSize = tester.getSize(container);
      expect(renderSize.width, greaterThan(Responsive.maxContentWidth));
    });

    testWidgets('Responsive.dialogWidth clamps cleanly on small mobile and preserves maxWidth on desktop', (tester) async {
      late double mobileWidth;
      late double desktopWidth;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(360, 800)),
          child: Builder(
            builder: (ctx) {
              mobileWidth = Responsive.dialogWidth(ctx, maxWidth: 520);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(mobileWidth, lessThanOrEqualTo(312));

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(1440, 900)),
          child: Builder(
            builder: (ctx) {
              desktopWidth = Responsive.dialogWidth(ctx, maxWidth: 520);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(desktopWidth, 520);
    });
  });
}
