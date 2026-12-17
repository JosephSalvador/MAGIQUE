import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';

void main() {
  group('PagedResponse & ServerPagedController', () {
    test('PagedResponse.fromJson parses backend PagedResult envelope', () {
      final parsed = PagedResponse<String>.fromJson({
        'items': [
          {'name': 'Alpha'},
          {'name': 'Beta'},
        ],
        'totalCount': 42,
        'page': 2,
        'pageSize': 20,
        'totalPages': 3,
      }, (json) => json['name'] as String);

      expect(parsed.items, ['Alpha', 'Beta']);
      expect(parsed.totalCount, 42);
      expect(parsed.page, 2);
      expect(parsed.pageSize, 20);
      expect(parsed.totalPages, 3);
    });

    test('ServerPagedController drops stale out-of-order responses and falls back cleanly on null', () async {
      final slowCompleter = Completer<PagedResponse<String>?>();
      final fastCompleter = Completer<PagedResponse<String>?>();
      int call = 0;

      final controller = ServerPagedController<String>(
        initialPageSize: 10,
        fetcher: ({
          required int page,
          required int pageSize,
          required String search,
          String? sortBy,
          required String sortDir,
        }) {
          call++;
          return call == 1 ? slowCompleter.future : fastCompleter.future;
        },
      );

      final firstFuture = controller.loadPage(page: 1, search: 'old');
      final secondFuture = controller.loadPage(page: 1, search: 'new');

      fastCompleter.complete(const PagedResponse<String>(
        items: ['Fresh Row'],
        totalCount: 1,
        page: 1,
        pageSize: 10,
        totalPages: 1,
      ));
      await secondFuture;

      slowCompleter.complete(const PagedResponse<String>(
        items: ['Stale Row'],
        totalCount: 99,
        page: 1,
        pageSize: 10,
        totalPages: 10,
      ));
      await firstFuture;

      expect(controller.hasServerData, isTrue);
      expect(controller.items, ['Fresh Row']);
      expect(controller.totalCount, 1);

      // Graceful offline fallback when API returns null
      final offlineController = ServerPagedController<String>(
        fetcher: ({
          required int page,
          required int pageSize,
          required String search,
          String? sortBy,
          required String sortDir,
        }) async =>
            null,
      );
      await offlineController.loadPage(page: 1);
      expect(offlineController.hasServerData, isFalse);
      expect(offlineController.isLoading, isFalse);
    });
  });
}
