import '../core/constants/api_config.dart';
import '../models/catalog_filter.dart';
import '../models/movie.dart';
import 'http_client_service.dart';
import 'movie_json_parser.dart';

class VsmovApiService {
  VsmovApiService(this._http);

  final HttpClientService _http;
  static const String _base = ApiConfig.vsmovBaseUrl;

  Future<HomeFeedData> getHomeData() async {
    final results = await Future.wait([
      _safeGet('$_base/danh-sach/phim-moi-cap-nhat?page=1'),
      _safeGet('$_base/danh-sach/phim-le?page=1&limit=16'),
      _safeGet('$_base/danh-sach/phim-bo?page=1&limit=16'),
      _safeGet('$_base/danh-sach/hoat-hinh?page=1&limit=16'),
    ]);

    final latest = _parseOrEmpty(results[0]);
    final single = _parseOrEmpty(results[1]);
    final series = _parseOrEmpty(results[2]);
    final anime = _parseOrEmpty(results[3]);

    if (latest.isEmpty && single.isEmpty && series.isEmpty && anime.isEmpty) {
      throw Exception('Không thể tải dữ liệu trang chủ từ VSMOV');
    }

    final heroPool = [...latest, ...series, ...single];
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
      sourceId: ApiConfig.vsmovSourceId,
    );
  }

  Future<CatalogPageResult> getCatalog(CatalogFilter filter) async {
    final queryParams = <String, String>{
      'page': filter.page.toString(),
      'limit': '24',
    };

    String path = '/danh-sach/phim-moi-cap-nhat';
    if (filter.keyword.trim().isNotEmpty) {
      path = '/tim-kiem';
      queryParams['keyword'] = filter.keyword.trim();
    } else if (filter.categorySlug != 'all') {
      path = '/the-loai/${filter.categorySlug}';
    } else if (filter.countrySlug != 'all') {
      path = '/quoc-gia/${filter.countrySlug}';
    } else if (filter.year != null) {
      path = '/nam/${filter.year}';
    } else if (filter.type == 'single') {
      path = '/danh-sach/phim-le';
    } else if (filter.type == 'series') {
      path = '/danh-sach/phim-bo';
    } else if (filter.type == 'anime') {
      path = '/danh-sach/hoat-hinh';
    }

    if (filter.type != 'all' &&
        filter.type != 'latest' &&
        !path.contains('/danh-sach/')) {
      queryParams['type'] = filter.type;
    }

    final uri = Uri.parse('$_base$path').replace(queryParameters: queryParams);
    final data = await _http.getJson(uri.toString());
    return MovieJsonParser.extractCatalogResult(
      data,
      sourceId: ApiConfig.vsmovSourceId,
      requestedPage: filter.page,
    );
  }

  Future<Movie?> getMovieDetail(String slug) async {
    final data = await _http.getJson('$_base/phim/$slug');
    if (data['status'] == false && data['movie'] == null && data['item'] == null) {
      return null;
    }
    final nested = data['data'];
    final rawMovie = data['item'] ??
        (nested is Map<String, dynamic> ? nested['item'] : null) ??
        data['movie'] ??
        data;
    final rawEpisodes = data['episodes'] as List<dynamic>?;

    return MovieJsonParser.parseMovie(
      rawMovie,
      sourceId: ApiConfig.vsmovSourceId,
      rawEpisodes: rawEpisodes,
    );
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
      sourceId: ApiConfig.vsmovSourceId,
    );
  }
}
