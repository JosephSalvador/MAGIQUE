/// Standard server-side pagination envelope mirroring backend `PagedResult<T>`.
class PagedResponse<T> {
  final List<T> items;
  final int totalCount;

  /// 1-based page index returned by the backend API.
  final int page;
  final int pageSize;
  final int totalPages;

  const PagedResponse({
    required this.items,
    required this.totalCount,
    required this.page,
    required this.pageSize,
    required this.totalPages,
  });

  factory PagedResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> json) itemFromJson,
  ) {
    final rawItems = (json['items'] as List<dynamic>? ?? const []);
    return PagedResponse<T>(
      items: rawItems
          .map((e) => itemFromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      totalCount: (json['totalCount'] as num?)?.toInt() ?? rawItems.length,
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 20,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
    );
  }
}
