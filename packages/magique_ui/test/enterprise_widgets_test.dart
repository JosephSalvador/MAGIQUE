import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_ui/magique_ui.dart';

void main() {
  group('Enterprise Skeletons, EmptyState & UnsavedChangesGuard', () {
    testWidgets('MagiqueTableSkeleton and MagiqueKpiSkeletonStrip render cleanly in light & dark mode', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                children: [
                  MagiqueKpiSkeletonStrip(cardCount: 4),
                  SizedBox(height: 16),
                  MagiqueChartSkeleton(height: 140, bars: 6),
                  SizedBox(height: 16),
                  MagiqueTableSkeleton(rows: 6, columns: 5),
                  SizedBox(height: 16),
                  MagiqueTableSkeleton(rows: 3, columns: 3, darkMode: true),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(MagiqueSkeletonBox), findsWidgets);
    });

    testWidgets('MagiqueEmptyState triggers primary and clear filter callbacks', (tester) async {
      bool primaryTapped = false;
      bool clearedTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MagiqueEmptyState(
              title: 'Hakuna Rekodi',
              subtitle: 'Hakuna taarifa za kuonyesha kwa sasa.',
              primaryActionLabel: 'Ongeza Mpya',
              onPrimaryAction: () => primaryTapped = true,
              clearFilterLabel: 'Ondoa Vichujio',
              onClearFilters: () => clearedTapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Hakuna Rekodi'), findsOneWidget);
      await tester.tap(find.text('Ongeza Mpya'));
      await tester.tap(find.text('Ondoa Vichujio'));
      expect(primaryTapped, isTrue);
      expect(clearedTapped, isTrue);
    });

    testWidgets('MagiqueUnsavedChangesGuard blocks pop when dirty and discards on confirmation', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MagiqueUnsavedChangesGuard(
                        hasUnsavedChanges: true,
                        child: Scaffold(body: Center(child: Text('Dirty Form'))),
                      ),
                    ),
                  );
                },
                child: const Text('Open Form'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Form'));
      await tester.pumpAndSettle();
      expect(find.text('Dirty Form'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);

      await tester.tap(find.text('Keep Editing'));
      await tester.pumpAndSettle();
      expect(find.text('Dirty Form'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard Changes'));
      await tester.pumpAndSettle();
      expect(find.text('Open Form'), findsOneWidget);
    });
  });
}
