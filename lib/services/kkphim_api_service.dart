import '../core/constants/api_config.dart';
import '../models/catalog_filter.dart';
import '../models/movie.dart';
import 'http_client_service.dart';
import 'movie_json_parser.dart';

class KkphimApiService {
  KkphimApiService(this._http);

  final HttpClientService _http;
  static const String _base = ApiConfig.kkphimBaseUrl;

  Future<HomeFeedData> getHomeData() async {
    final results = await Future.wait([
      _safeGet('$_base/danh-sach/phim-moi-cap-nhat?page=1'),
      _safeGet('$_base/v1/api/danh-sach/phim-le?page=1&limit=16'),
      _safeGet('$_base/v1/api/danh-sach/phim-bo?page=1&limit=16'),
      _safeGet('$_base/v1/api/danh-sach/hoat-hinh?page=1&limit=16'),
    ]);

    final latest = _parseOrEmpty(results[0]);
    final single = _parseOrEmpty(results[1]);
    final series = _parseOrEmpty(results[2]);
    final anime = _parseOrEmpty(results[3]);

    if (latest.isEmpty && single.isEmpty && series.isEmpty && anime.isEmpty) {
      throw Exception('Không thể tải dữ liệu trang chủ từ KKPhim');
    }

    final heroPool = [...latest, ...single, ...series];
    final heroBanners = heroPool
        .where((m) => m.backdropUrl.startsWith('http') && m.backdropUrl != ApiConfig.fallbackBackdrop)
        .take(6)
        .toList();

    return HomeFeedData(
      heroBanners: heroBanners.isNotEmpty ? heroBanners : latest.take(5).toList(),
      latest: latest,
      single: single.isNotEmpty
          ? single
          : latest.where((m) => m.type == 'single').toList(),
      series: series.isNotEmpty
          ? series
          : latest.where((m) => m.type == 'series').toList(),
      anime: anime.isNotEmpty
          ? anime
          : latest.where((m) => m.type == 'anime').toList(),
      sourceId: ApiConfig.kkphimSourceId,
    );
  }

  Future<CatalogPageResult> getCatalog(CatalogFilter filter) async {
    final queryParams = <String, String>{
      'page': filter.page.toString(),
      'limit': '24',
    };

    String path;
    if (filter.keyword.trim().isNotEmpty) {
      path = '/v1/api/tim-kiem';
      queryParams['keyword'] = filter.keyword.trim();
      if (filter.categorySlug != 'all') {
        queryParams['category'] = filter.categorySlug;
      }
      if (filter.countrySlug != 'all') {
        queryParams['country'] = filter.countrySlug;
      }
      if (filter.year != null) {
        queryParams['year'] = filter.year.toString();
      }
    } else if (filter.type == 'single') {
      path = '/v1/api/danh-sach/phim-le';
      _appendV1Filters(queryParams, filter);
    } else if (filter.type == 'series') {
      path = '/v1/api/danh-sach/phim-bo';
      _appendV1Filters(queryParams, filter);
    } else if (filter.type == 'anime') {
      path = '/v1/api/danh-sach/hoat-hinh';
      _appendV1Filters(queryParams, filter);
    } else if (filter.categorySlug != 'all') {
      path = '/v1/api/the-loai/${filter.categorySlug}';
      if (filter.countrySlug != 'all') {
        queryParams['country'] = filter.countrySlug;
      }
      if (filter.year != null) {
        queryParams['year'] = filter.year.toString();
      }
    } else if (filter.countrySlug != 'all') {
      path = '/v1/api/quoc-gia/${filter.countrySlug}';
      if (filter.year != null) {
        queryParams['year'] = filter.year.toString();
      }
    } else if (filter.year != null) {
      path = '/v1/api/nam/${filter.year}';
    } else {
      path = '/danh-sach/phim-moi-cap-nhat';
    }

    final uri = Uri.parse('$_base$path').replace(queryParameters: queryParams);
    final data = await _http.getJson(uri.toString());
    return MovieJsonParser.extractCatalogResult(
      data,
      sourceId: ApiConfig.kkphimSourceId,
      requestedPage: filter.page,
      fallbackCdn: ApiConfig.kkphimImageCdn,
    );
  }

  Future<Movie?> getMovieDetail(String slug) async {
    final data = await _http.getJson('$_base/phim/$slug');
    if (data['status'] == false && data['movie'] == null) {
      return null;
    }
    final nested = data['data'];
    final cdn = (nested is Map<String, dynamic>
                ? nested['APP_DOMAIN_CDN_IMAGE']
                : null)
            ?.toString() ??
        data['APP_DOMAIN_CDN_IMAGE']?.toString() ??
        ApiConfig.kkphimImageCdn;

    final rawMovie = data['movie'] ??
        data['item'] ??
        (nested is Map<String, dynamic> ? nested['item'] : null) ??
        data;
    final rawEpisodes = data['episodes'] as List<dynamic>?;

    return MovieJsonParser.parseMovie(
      rawMovie,
      sourceId: ApiConfig.kkphimSourceId,
      cdnDomain: cdn,
      rawEpisodes: rawEpisodes,
    );
  }

  Future<List<CategoryItem>> getGenres() async {
    try {
      final data = await _http.getJson('$_base/the-loai');
      final items = _extractTaxonomyList(data);
      if (items.isNotEmpty) return items;
    } catch (_) {}
    return ApiConfig.defaultGenres
        .map((e) => CategoryItem(slug: e['slug']!, name: e['name']!))
        .toList();
  }

  Future<List<CategoryItem>> getCountries() async {
    try {
      final data = await _http.getJson('$_base/quoc-gia');
      final items = _extractTaxonomyList(data);
      if (items.isNotEmpty) return items;
    } catch (_) {}
    return ApiConfig.defaultCountries
        .map((e) => CategoryItem(slug: e['slug']!, name: e['name']!))
        .toList();
  }

  List<CategoryItem> _extractTaxonomyList(Map<String, dynamic> data) {
    final nested = data['data'];
    final rawList = (nested is Map<String, dynamic> ? nested['items'] : null) ??
        data['items'];
    if (rawList is! List) return const [];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map((e) => CategoryItem(
              slug: e['slug']?.toString().trim() ?? '',
              name: e['name']?.toString().trim() ?? '',
            ))
        .where((e) => e.slug.isNotEmpty && e.name.isNotEmpty)
        .toList();
  }

  void _appendV1Filters(Map<String, String> queryParams, CatalogFilter filter) {
    if (filter.categorySlug != 'all') {
      queryParams['category'] = filter.categorySlug;
    }
    if (filter.countrySlug != 'all') {
      queryParams['country'] = filter.countrySlug;
    }
    if (filter.year != null) {
      queryParams['year'] = filter.year.toString();
    }
  }

  Future<Map<String, dynamic>?> _safeGet(String url) async {
    try {
      return await _http.getJson(url);
    } catch (_) {
      return null;
    }
  }

  List<Movie> _parseOrEmpty(Map<String, dynamic>? data) {
    if (data == null) return const [];
    return MovieJsonParser.extractMovieList(
      data,
      sourceId: ApiConfig.kkphimSourceId,
      fallbackCdn: ApiConfig.kkphimImageCdn,
    );
  }
}
