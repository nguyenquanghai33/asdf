import 'package:azuraphim/core/constants/api_config.dart';
import 'package:azuraphim/main.dart';
import 'package:azuraphim/models/catalog_filter.dart';
import 'package:azuraphim/models/movie.dart';
import 'package:azuraphim/providers/app_providers.dart';
import 'package:azuraphim/services/http_client_service.dart';
import 'package:azuraphim/services/kkphim_api_service.dart';
import 'package:azuraphim/services/movie_repository.dart';
import 'package:azuraphim/services/vsmov_api_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMovieRepository extends MovieRepository {
  _FakeMovieRepository()
      : super(
          kkphimService: KkphimApiService(HttpClientService()),
          vsmovService: VsmovApiService(HttpClientService()),
        );

  static const _sampleMovie = Movie(
    id: 'kk_1',
    slug: 'test-movie',
    title: 'Phim Thử Nghiệm',
    originalTitle: 'Test Movie',
    posterUrl: ApiConfig.fallbackPoster,
    backdropUrl: ApiConfig.fallbackBackdrop,
    description: 'Mô tả phim',
    type: 'single',
    year: 2026,
    quality: 'FHD',
    lang: 'Vietsub',
    duration: '120 phút',
    rating: 8.5,
    episodeCurrent: 'Full',
    episodeTotal: '1 Tập',
    categories: [],
    countries: [],
    director: 'Test',
    casts: [],
    trailerUrl: '',
    servers: [],
    sourceId: ApiConfig.kkphimSourceId,
  );

  @override
  Future<HomeFeedData> getHomeData(String preferredSource) async {
    return const HomeFeedData(
      heroBanners: [_sampleMovie],
      latest: [_sampleMovie],
      single: [_sampleMovie],
      series: [_sampleMovie],
      anime: [_sampleMovie],
      sourceId: ApiConfig.kkphimSourceId,
    );
  }

  @override
  Future<CatalogPageResult> getCatalog(
    CatalogFilter filter, {
    required String preferredSource,
  }) async {
    return const CatalogPageResult(
      items: [_sampleMovie],
      currentPage: 1,
      totalPages: 1,
      totalItems: 1,
    );
  }

  @override
  Future<List<CategoryItem>> getGenres() async => const [];

  @override
  Future<List<CategoryItem>> getCountries() async => const [];
}

void main() {
  testWidgets('AzuraPhim renders dark bottom navigation tabs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final fakeRepo = _FakeMovieRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          movieRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: const AzuraPhimApp(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('AZURAPHIM'), findsOneWidget);
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(find.text('Tìm kiếm'), findsOneWidget);
    expect(find.text('Lịch sử'), findsOneWidget);
    expect(find.text('Yêu thích'), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsOneWidget);
  });
}
