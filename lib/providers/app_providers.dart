import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/catalog_filter.dart';
import '../models/movie.dart';
import '../models/watch_history_item.dart';
import '../services/http_client_service.dart';
import '../services/kkphim_api_service.dart';
import '../services/local_storage_service.dart';
import '../services/movie_repository.dart';
import '../services/vsmov_api_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden in main()');
});

final localStorageProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService(ref.watch(sharedPreferencesProvider));
});

final httpClientProvider = Provider<HttpClientService>((ref) {
  final client = HttpClientService();
  ref.onDispose(client.dispose);
  return client;
});

final movieRepositoryProvider = Provider<MovieRepository>((ref) {
  final http = ref.watch(httpClientProvider);
  return MovieRepository(
    kkphimService: KkphimApiService(http),
    vsmovService: VsmovApiService(http),
  );
});

class ActiveSourceNotifier extends Notifier<String> {
  @override
  String build() {
    return ref.read(localStorageProvider).getPreferredSource();
  }

  Future<void> setSource(String sourceId) async {
    state = sourceId;
    await ref.read(localStorageProvider).setPreferredSource(sourceId);
  }
}

final activeSourceProvider = NotifierProvider<ActiveSourceNotifier, String>(
  ActiveSourceNotifier.new,
);

class CustomHeadersState {
  const CustomHeadersState({
    this.userAgent = '',
    this.referer = '',
  });

  final String userAgent;
  final String referer;

  Map<String, String> toHeadersMap() {
    final map = <String, String>{};
    if (userAgent.trim().isNotEmpty) map['User-Agent'] = userAgent.trim();
    if (referer.trim().isNotEmpty) map['Referer'] = referer.trim();
    return map;
  }
}

class CustomHeadersNotifier extends Notifier<CustomHeadersState> {
  @override
  CustomHeadersState build() {
    final storage = ref.read(localStorageProvider);
    return CustomHeadersState(
      userAgent: storage.getCustomUserAgent(),
      referer: storage.getCustomReferer(),
    );
  }

  Future<void> updateHeaders({
    required String userAgent,
    required String referer,
  }) async {
    state = CustomHeadersState(userAgent: userAgent.trim(), referer: referer.trim());
    await ref.read(localStorageProvider).saveCustomHttpHeaders(
          userAgent: userAgent,
          referer: referer,
        );
  }
}

final customHeadersProvider =
    NotifierProvider<CustomHeadersNotifier, CustomHeadersState>(
  CustomHeadersNotifier.new,
);

class TabIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setTab(int index) => state = index;
}

final mainTabIndexProvider = NotifierProvider<TabIndexNotifier, int>(
  TabIndexNotifier.new,
);

final homeFeedProvider = FutureProvider<HomeFeedData>((ref) async {
  final repo = ref.watch(movieRepositoryProvider);
  final source = ref.watch(activeSourceProvider);
  return repo.getHomeData(source);
});

final genresProvider = FutureProvider<List<CategoryItem>>((ref) async {
  return ref.watch(movieRepositoryProvider).getGenres();
});

final countriesProvider = FutureProvider<List<CategoryItem>>((ref) async {
  return ref.watch(movieRepositoryProvider).getCountries();
});

final movieDetailProvider = FutureProvider.autoDispose
    .family<Movie, ({String slug, String? source})>((ref, args) async {
  final repo = ref.watch(movieRepositoryProvider);
  final activeSource = ref.watch(activeSourceProvider);
  return repo.getMovieDetail(
    args.slug,
    preferredSource: args.source ?? activeSource,
  );
});

class WatchHistoryNotifier extends Notifier<List<WatchHistoryItem>> {
  @override
  List<WatchHistoryItem> build() {
    return ref.read(localStorageProvider).getHistory();
  }

  Future<void> saveProgress(WatchHistoryItem item) async {
    state = await ref.read(localStorageProvider).saveWatchProgress(item);
  }

  Future<void> removeItem(String slug) async {
    state = await ref.read(localStorageProvider).removeHistoryItem(slug);
  }

  Future<void> clearAll() async {
    await ref.read(localStorageProvider).clearHistory();
    state = const [];
  }
}

final watchHistoryProvider =
    NotifierProvider<WatchHistoryNotifier, List<WatchHistoryItem>>(
  WatchHistoryNotifier.new,
);

class FavoritesNotifier extends Notifier<List<Movie>> {
  @override
  List<Movie> build() {
    return ref.read(localStorageProvider).getFavorites();
  }

  Future<bool> toggle(Movie movie) async {
    final next = await ref.read(localStorageProvider).toggleFavorite(movie);
    state = next;
    return next.any((m) => m.slug == movie.slug);
  }

  bool isFavorite(String slug) => state.any((m) => m.slug == slug);
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, List<Movie>>(
  FavoritesNotifier.new,
);

class CatalogState {
  const CatalogState({
    this.filter = const CatalogFilter(),
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.errorMessage,
  });

  final CatalogFilter filter;
  final List<Movie> items;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;

  CatalogState copyWith({
    CatalogFilter? filter,
    List<Movie>? items,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CatalogState(
      filter: filter ?? this.filter,
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CatalogController extends Notifier<CatalogState> {
  int _requestToken = 0;

  @override
  CatalogState build() {
    Future.microtask(() => loadInitial());
    return const CatalogState(isLoading: true);
  }

  Future<void> applyFilter(CatalogFilter newFilter) async {
    final normalized = newFilter.copyWith(page: 1);
    state = state.copyWith(
      filter: normalized,
      isLoading: true,
      clearError: true,
    );
    await _fetchPage(normalized, append: false);
  }

  Future<void> loadInitial() async {
    final firstPage = state.filter.copyWith(page: 1);
    state = state.copyWith(filter: firstPage, isLoading: true, clearError: true);
    await _fetchPage(firstPage, append: false);
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final nextFilter = state.filter.copyWith(page: state.filter.page + 1);
    state = state.copyWith(isLoadingMore: true, clearError: true);
    await _fetchPage(nextFilter, append: true);
  }

  Future<void> _fetchPage(CatalogFilter filter, {required bool append}) async {
    final token = ++_requestToken;
    try {
      final repo = ref.read(movieRepositoryProvider);
      final source = ref.read(activeSourceProvider);
      final result = await repo.getCatalog(filter, preferredSource: source);
      if (token != _requestToken) return;

      final mergedItems =
          append ? [...state.items, ...result.items] : result.items;
      state = state.copyWith(
        filter: filter,
        items: mergedItems,
        isLoading: false,
        isLoadingMore: false,
        hasMore: result.hasMore && result.items.isNotEmpty,
        clearError: true,
      );
    } catch (e) {
      if (token != _requestToken) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: 'Không thể tải danh sách phim: $e',
      );
    }
  }
}

final catalogControllerProvider =
    NotifierProvider<CatalogController, CatalogState>(CatalogController.new);
