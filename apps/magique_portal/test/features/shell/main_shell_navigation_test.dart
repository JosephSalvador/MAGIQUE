import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_portal/features/shell/main_shell.dart';
import 'package:magique_ui/shared/widgets/app_sidebar.dart';
import 'package:magique_ui/shared/widgets/module_sub_nav.dart';

Widget _buildShellApp(AppState state, Size size) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      home: MainShell(state: state),
    ),
  );
}

void main() {
  group('MainShell Navigation & Collapsible Sidebar', () {
    testWidgets('Desktop hides ModuleSubNav and supports sidebar collapse/expand', (tester) async {
      final state = AppState();

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildShellApp(state, const Size(1280, 800)));
      await tester.pumpAndSettle();

      // No duplicate horizontal ModuleSubNav
      expect(find.byType(ModuleSubNav), findsNothing);
      // Permanent desktop sidebar starts expanded (256px)
      expect(find.byType(AppSidebar), findsOneWidget);
      expect(tester.getSize(find.byType(AppSidebar)).width, 256);

      // Collapse sidebar via collapse button
      await tester.tap(find.byIcon(Icons.keyboard_double_arrow_left_rounded));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(AppSidebar)).width, 72);

      // Expand sidebar via expand button
      await tester.tap(find.byIcon(Icons.keyboard_double_arrow_right_rounded));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(AppSidebar)).width, 256);
    });

    testWidgets('Tablet shows drawer menu button and opens AppSidebar drawer', (tester) async {
      final state = AppState();

      await tester.binding.setSurfaceSize(const Size(820, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildShellApp(state, const Size(820, 900)));
      await tester.pumpAndSettle();

      expect(find.byType(ModuleSubNav), findsNothing);
      expect(find.byType(AppSidebar), findsNothing);
      expect(find.byIcon(Icons.menu_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(AppSidebar), findsOneWidget);
    });

    testWidgets('Mobile renders menu button, bottom navigation bar, and search icon without overflow', (tester) async {
      final state = AppState();
      state.setLanguage(AppLanguage.english);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildShellApp(state, const Size(390, 844)));
      await tester.pumpAndSettle();

      expect(find.byType(ModuleSubNav), findsNothing);
      expect(find.byIcon(Icons.menu_rounded), findsWidgets);
      expect(find.byIcon(Icons.search_rounded), findsWidgets);
      expect(find.text('All'), findsOneWidget);

      // Verify bottom navigation items render
      expect(find.text('Equipment'), findsWidgets);
      expect(find.text('Invoices'), findsWidgets);
      expect(find.text('More'), findsOneWidget);
    });
  });
}
