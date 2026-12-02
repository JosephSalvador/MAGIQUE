import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';

class _SampleRecord {
  final String id;
  final String name;
  final int amount;

  const _SampleRecord(this.id, this.name, this.amount);
}

List<_SampleRecord> _generateRecords(int count) {
  return List.generate(
    count,
    (i) => _SampleRecord(
      'id-${i + 1}',
      'Item ${(i + 1).toString().padLeft(2, '0')}',
      (i + 1) * 1000,
    ),
  );
}

Widget _wrapWithSurface({
  required Widget child,
  required Size size,
}) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  group('MagiqueDataTable', () {
    testWidgets('paginates with 10, 20, 50 page sizes and navigates pages', (tester) async {
      final records = _generateRecords(25);

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithSurface(
          size: const Size(1280, 900),
          child: MagiqueDataTable<_SampleRecord>(
            items: records,
            itemId: (r) => r.id,
            title: 'Test Registry',
            columns: [
              MagiqueTableColumn(
                id: 'name',
                label: 'NAME',
                sortable: true,
                comparator: (a, b) => a.name.compareTo(b.name),
                cellBuilder: (_, r) => Text(r.name),
              ),
              MagiqueTableColumn(
                id: 'amount',
                label: 'AMOUNT',
                numeric: true,
                sortable: true,
                comparator: (a, b) => a.amount.compareTo(b.amount),
                cellBuilder: (_, r) => Text('${r.amount}'),
              ),
            ],
          ),
        ),
      );

      // Default page size is 10
      expect(find.text('Showing 1–10 of 25'), findsOneWidget);
      expect(find.text('Item 01'), findsOneWidget);
      expect(find.text('Item 10'), findsOneWidget);
      expect(find.text('Item 11'), findsNothing);

      // Navigate to page 2
      await tester.ensureVisible(find.text('2'));
      await tester.tap(find.text('2'));
      await tester.pumpAndSettle();
      expect(find.text('Showing 11–20 of 25'), findsOneWidget);
      expect(find.text('Item 11'), findsOneWidget);
      expect(find.text('Item 01'), findsNothing);

      // Switch page size to 20
      await tester.ensureVisible(find.byType(DropdownButton<int>));
      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('20').last);
      await tester.pumpAndSettle();
      expect(find.text('Showing 1–20 of 25'), findsOneWidget);
      expect(find.text('Item 01'), findsOneWidget);
      expect(find.text('Item 20'), findsOneWidget);
      expect(find.text('Item 21'), findsNothing);

      // Switch page size to 50
      await tester.ensureVisible(find.byType(DropdownButton<int>));
      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('50').last);
      await tester.pumpAndSettle();
      expect(find.text('Showing 1–25 of 25'), findsOneWidget);
      expect(find.text('Item 25'), findsOneWidget);
    });

    testWidgets('supports sorting, search filtering, and bulk selection', (tester) async {
      final records = _generateRecords(5);
      List<_SampleRecord> bulkCaptured = [];

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithSurface(
          size: const Size(1280, 900),
          child: MagiqueDataTable<_SampleRecord>(
            items: records,
            itemId: (r) => r.id,
            title: 'Selectable Table',
            selectable: true,
            searchMatcher: (r, q) => r.name.toLowerCase().contains(q),
            bulkActionsBuilder: (_, selected, clear) => [
              ElevatedButton(
                onPressed: () {
                  bulkCaptured = List.from(selected);
                  clear();
                },
                child: Text('Run Bulk (${selected.length})'),
              ),
            ],
            columns: [
              MagiqueTableColumn(
                id: 'name',
                label: 'NAME',
                sortable: true,
                comparator: (a, b) => a.name.compareTo(b.name),
                cellBuilder: (_, r) => Text(r.name),
              ),
            ],
          ),
        ),
      );

      // Select first data row checkbox (index 1, index 0 is header select-all)
      final checkboxes = find.byType(Checkbox);
      expect(checkboxes, findsNWidgets(6));
      await tester.tap(checkboxes.at(1));
      await tester.pumpAndSettle();

      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Run Bulk (1)'), findsOneWidget);

      await tester.tap(find.text('Run Bulk (1)'));
      await tester.pumpAndSettle();
      expect(bulkCaptured.length, 1);
      expect(bulkCaptured.first.id, 'id-1');
      expect(find.text('1 selected'), findsNothing);

      // Search filters to no matches and Clear Filters restores records
      await tester.enterText(find.byType(TextField), 'no-match-xyz');
      await tester.pumpAndSettle();
      expect(find.text('No matching records found'), findsOneWidget);

      await tester.tap(find.text('Clear Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Item 01'), findsOneWidget);
    });

    testWidgets('switches automatically from DataTable on Desktop to Cards on Mobile', (tester) async {
      final records = _generateRecords(3);

      Widget buildTable(Size size) => _wrapWithSurface(
            size: size,
            child: MagiqueDataTable<_SampleRecord>(
              items: records,
              itemId: (r) => r.id,
              mobileCardBuilder: (_, r) => Card(
                key: ValueKey('mobile-card-${r.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Card: ${r.name}'),
                ),
              ),
              columns: [
                MagiqueTableColumn(
                  id: 'name',
                  label: 'NAME',
                  cellBuilder: (_, r) => Text('Row: ${r.name}'),
                ),
              ],
            ),
          );

      // Desktop renders DataTable
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      await tester.pumpWidget(buildTable(const Size(1280, 800)));
      expect(find.byType(DataTable), findsOneWidget);
      expect(find.text('Row: Item 01'), findsOneWidget);
      expect(find.byKey(const ValueKey('mobile-card-id-1')), findsNothing);

      // Mobile (< 640px) renders mobileCardBuilder cards
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(buildTable(const Size(390, 844)));
      await tester.pumpAndSettle();
      expect(find.byType(DataTable), findsNothing);
      expect(find.byKey(const ValueKey('mobile-card-id-1')), findsOneWidget);
      expect(find.text('Card: Item 01'), findsOneWidget);

      addTearDown(() => tester.binding.setSurfaceSize(null));
    });

    testWidgets('opens MagiqueDetailDrawer on row tap', (tester) async {
      final records = _generateRecords(2);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithSurface(
          size: const Size(1280, 800),
          child: Builder(
            builder: (context) => MagiqueDataTable<_SampleRecord>(
              items: records,
              itemId: (r) => r.id,
              onRowTap: (r) => MagiqueDetailDrawer.show(
                context,
                title: r.name,
                subtitle: r.id,
                body: Text('Details for ${r.name}'),
              ),
              columns: [
                MagiqueTableColumn(
                  id: 'name',
                  label: 'NAME',
                  cellBuilder: (_, r) => Text(r.name),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Item 01'));
      await tester.pumpAndSettle();
      expect(find.text('Details for Item 01'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Details for Item 01'), findsNothing);
    });

    testWidgets('renders MagiqueRowActionMenu and executes menu actions', (tester) async {
      final records = _generateRecords(1);
      bool actionTriggered = false;

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithSurface(
          size: const Size(1280, 800),
          child: MagiqueDataTable<_SampleRecord>(
            items: records,
            itemId: (r) => r.id,
            columns: [
              MagiqueTableColumn(
                id: 'name',
                label: 'NAME',
                cellBuilder: (_, r) => Text(r.name),
              ),
              MagiqueTableColumn(
                id: 'actions',
                label: 'ACTIONS',
                isActionColumn: true,
                cellBuilder: (_, r) => MagiqueRowActionMenu<_SampleRecord>(
                  item: r,
                  primaryAction: ElevatedButton(
                    onPressed: () {},
                    child: const Text('Primary Act'),
                  ),
                  actions: [
                    MagiqueRowAction(
                      label: 'Action One',
                      icon: Icons.check,
                      onTap: (item) {
                        actionTriggered = true;
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      expect(find.text('Primary Act'), findsOneWidget);
      expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Action One'), findsOneWidget);

      await tester.tap(find.text('Action One'));
      await tester.pumpAndSettle();
      expect(actionTriggered, isTrue);
    });

    testWidgets('supports server-side pagination, 300ms debounced search, and sort callbacks', (tester) async {
      int? requestedPage;
      String? searchedTerm;
      String? sortedCol;
      bool? sortedAsc;

      final page2Items = [
        const _SampleRecord('id-11', 'Item 11', 11000),
        const _SampleRecord('id-12', 'Item 12', 12000),
      ];

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithSurface(
          size: const Size(1280, 900),
          child: MagiqueDataTable<_SampleRecord>(
            items: page2Items,
            itemId: (r) => r.id,
            title: 'Server Registry',
            searchHint: 'Search server...',
            serverPagination: MagiqueServerPaginationConfig(
              totalCount: 42,
              currentPage: 2,
              pageSize: 10,
              onPageChanged: (p) => requestedPage = p,
              onSearchChanged: (s) => searchedTerm = s,
              onSortChanged: (col, asc) {
                sortedCol = col;
                sortedAsc = asc;
              },
            ),
            columns: [
              MagiqueTableColumn(
                id: 'name',
                label: 'NAME',
                sortable: true,
                cellBuilder: (_, r) => Text(r.name),
              ),
              MagiqueTableColumn(
                id: 'amount',
                label: 'AMOUNT',
                numeric: true,
                cellBuilder: (_, r) => Text('${r.amount}'),
              ),
            ],
          ),
        ),
      );

      // Server slice displays page 2 items directly and range "Showing 11–12 of 42"
      expect(find.text('Item 11'), findsOneWidget);
      expect(find.text('Item 12'), findsOneWidget);
      expect(find.text('Showing 11–12 of 42'), findsOneWidget);

      // Page 3 button triggers 1-based callback
      await tester.tap(find.text('3'));
      await tester.pump();
      expect(requestedPage, 3);

      // Column sort header triggers server sort callback
      await tester.tap(find.text('NAME'));
      await tester.pump();
      expect(sortedCol, 'name');
      expect(sortedAsc, isNotNull);

      // Search input debounces 300ms before calling server search
      await tester.enterText(find.byType(TextField), 'shure');
      await tester.pump(const Duration(milliseconds: 150));
      expect(searchedTerm, isNull);
      await tester.pump(const Duration(milliseconds: 200));
      expect(searchedTerm, 'shure');
    });
  });
}
