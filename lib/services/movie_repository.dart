import '../core/constants/api_config.dart';
import '../models/catalog_filter.dart';
import '../models/episode.dart';
import '../models/movie.dart';
import 'kkphim_api_service.dart';
import 'vsmov_api_service.dart';

class MovieRepository {
  MovieRepository({
    required KkphimApiService kkphimService,
    required VsmovApiService vsmovService,
  })  : _kkphim = kkphimService,
        _vsmov = vsmovService;

  final KkphimApiService _kkphim;
  final VsmovApiService _vsmov;

  Future<HomeFeedData> getHomeData(String preferredSource) async {
    if (preferredSource == ApiConfig.vsmovSourceId) {
      try {
        return await _vsmov.getHomeData();
      } catch (_) {
        return await _kkphim.getHomeData();
      }
    }
    try {
      return await _kkphim.getHomeData();
    } catch (_) {
      return await _vsmov.getHomeData();
    }
  }

  Future<CatalogPageResult> getCatalog(
    CatalogFilter filter, {
    required String preferredSource,
  }) async {
    if (preferredSource == ApiConfig.vsmovSourceId) {
      try {
        final primary = await _vsmov.getCatalog(filter);
        if (primary.items.isNotEmpty) return primary;
      } catch (_) {}
      return await _kkphim.getCatalog(filter);
    }
    try {
      final primary = await _kkphim.getCatalog(filter);
      if (primary.items.isNotEmpty) return primary;
    } catch (_) {}
    return await _vsmov.getCatalog(filter);
  }

  /// Fetches movie detail from BOTH KKPhim and VSMOV concurrently and merges
  /// their servers so Native HLS (KKPhim) and Isolated Embed (VSMOV) servers
  /// are both available when present.
  Future<Movie> getMovieDetail(
    String slug, {
    String? preferredSource,
  }) async {
    final results = await Future.wait([
      _safeDetail(() => _kkphim.getMovieDetail(slug)),
      _safeDetail(() => _vsmov.getMovieDetail(slug)),
    ]);

    final kkMovie = results[0];
    final vsMovie = results[1];

    if (kkMovie == null && vsMovie == null) {
      throw Exception('Không tìm thấy thông tin phim "$slug" từ các nguồn API.');
    }

    final primary = (preferredSource == ApiConfig.vsmovSourceId)
        ? (vsMovie ?? kkMovie!)
        : (kkMovie ?? vsMovie!);
    final secondary = identical(primary, kkMovie) ? vsMovie : kkMovie;

    final mergedServers = <ServerGroup>[
      if (kkMovie != null) ...kkMovie.servers,
      if (vsMovie != null) ...vsMovie.servers,
    ];

    if (secondary == null) {
      return primary.copyWith(servers: mergedServers);
    }

    return primary.copyWith(
      posterUrl: primary.posterUrl == ApiConfig.fallbackPoster
          ? secondary.posterUrl
          : primary.posterUrl,
      backdropUrl: primary.backdropUrl == ApiConfig.fallbackBackdrop
          ? secondary.backdropUrl
          : primary.backdropUrl,
      description: primary.description.startsWith('Nội dung')
          ? secondary.description
          : primary.description,
      rating: primary.rating > 0 ? primary.rating : secondary.rating,
      casts: primary.casts.isNotEmpty ? primary.casts : secondary.casts,
      director: primary.director == 'Đang cập nhật'
          ? secondary.director
          : primary.director,
      categories: primary.categories.isNotEmpty
          ? primary.categories
          : secondary.categories,
      countries: primary.countries.isNotEmpty
          ? primary.countries
          : secondary.countries,
      servers: mergedServers,
    );
  }

  Future<List<CategoryItem>> getGenres() => _kkphim.getGenres();

  Future<List<CategoryItem>> getCountries() => _kkphim.getCountries();

  Future<Movie?> _safeDetail(Future<Movie?> Function() loader) async {
    try {
      return await loader();
    } catch (_) {
      return null;
    }
  }
}
