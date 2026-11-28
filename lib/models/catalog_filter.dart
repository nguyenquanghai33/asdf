class CatalogFilter {
  const CatalogFilter({
    this.keyword = '',
    this.type = 'all',
    this.categorySlug = 'all',
    this.countrySlug = 'all',
    this.year,
    this.page = 1,
  });

  final String keyword;
  final String type; // 'all' | 'latest' | 'single' | 'series' | 'anime'
  final String categorySlug;
  final String countrySlug;
  final int? year;
  final int page;

  bool get hasActiveFilters =>
      keyword.trim().isNotEmpty ||
      type != 'all' ||
      categorySlug != 'all' ||
      countrySlug != 'all' ||
      year != null;

  CatalogFilter copyWith({
    String? keyword,
    String? type,
    String? categorySlug,
    String? countrySlug,
    int? year,
    bool clearYear = false,
    int? page,
  }) {
    return CatalogFilter(
      keyword: keyword ?? this.keyword,
      type: type ?? this.type,
      categorySlug: categorySlug ?? this.categorySlug,
      countrySlug: countrySlug ?? this.countrySlug,
      year: clearYear ? null : (year ?? this.year),
      page: page ?? this.page,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CatalogFilter &&
            other.keyword == keyword &&
            other.type == type &&
            other.categorySlug == categorySlug &&
            other.countrySlug == countrySlug &&
            other.year == year &&
            other.page == page;
  }

  @override
  int get hashCode =>
      Object.hash(keyword, type, categorySlug, countrySlug, year, page);
}
