import 'package:flutter/foundation.dart';
import '../models/paged_response.dart';

typedef ServerPageFetcher<T> = Future<PagedResponse<T>?> Function({
  required int page,
  required int pageSize,
  required String search,
  String? sortBy,
  required String sortDir,
});

/// Reusable server-side pagination, debounced search, and sort state controller.
/// Gracefully falls back (`hasServerData == false`) when offline or unauthenticated.
class ServerPagedController<T> extends ChangeNotifier {
  final ServerPageFetcher<T> fetcher;

  List<T> _items = const [];
  int _totalCount = 0;
  int _page = 1;
  int _pageSize;
  int _totalPages = 1;
  String _search = '';
  String? _sortBy;
  bool _sortAscending;
  bool _isLoading = false;
  bool _hasServerData = false;
  int _requestToken = 0;

  ServerPagedController({
    required this.fetcher,
    int initialPageSize = 10,
    String? initialSortBy,
    bool initialSortAscending = true,
  })  : _pageSize = initialPageSize,
        _sortBy = initialSortBy,
        _sortAscending = initialSortAscending;

  List<T> get items => _items;
  int get totalCount => _totalCount;
  int get page => _page;
  int get pageSize => _pageSize;
  int get totalPages => _totalPages;
  String get search => _search;
  String? get sortBy => _sortBy;
  bool get sortAscending => _sortAscending;
  bool get isLoading => _isLoading;
  bool get hasServerData => _hasServerData;

  Future<void> loadPage({
    int? page,
    int? pageSize,
    String? search,
    String? sortBy,
    bool clearSort = false,
    bool? sortAscending,
  }) async {
    _page = (page ?? _page).clamp(1, 100000);
    _pageSize = (pageSize ?? _pageSize).clamp(1, 100);
    if (search != null) _search = search;
    if (clearSort) {
      _sortBy = null;
    } else if (sortBy != null) {
      _sortBy = sortBy;
    }
    if (sortAscending != null) _sortAscending = sortAscending;

    final token = ++_requestToken;
    _isLoading = true;
    notifyListeners();

    try {
      final result = await fetcher(
        page: _page,
        pageSize: _pageSize,
        search: _search,
        sortBy: _sortBy,
        sortDir: _sortAscending ? 'asc' : 'desc',
      );
      if (token != _requestToken) return;
      if (result != null) {
        _items = result.items;
        _totalCount = result.totalCount;
        _page = result.page;
        _pageSize = result.pageSize;
        _totalPages = result.totalPages;
        _hasServerData = true;
      } else {
        _hasServerData = false;
      }
    } finally {
      if (token == _requestToken) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }
}
