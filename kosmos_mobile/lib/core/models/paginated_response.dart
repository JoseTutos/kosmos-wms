/// Respuesta paginada estándar de Laravel (`data`, `meta`, `links`).
class PaginatedResponse<T> {
  const PaginatedResponse({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  factory PaginatedResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> item) fromItem,
  ) {
    final rawData = (json['data'] as List?) ?? const [];
    final meta = (json['meta'] as Map<String, dynamic>?) ?? const {};

    return PaginatedResponse<T>(
      items: rawData
          .whereType<Map>()
          .map((e) => fromItem(Map<String, dynamic>.from(e)))
          .toList(),
      currentPage: (meta['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
      perPage: (meta['per_page'] as num?)?.toInt() ?? 30,
      total: (meta['total'] as num?)?.toInt() ?? rawData.length,
    );
  }
}
