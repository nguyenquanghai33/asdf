import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/api_config.dart';
import '../models/movie.dart';
import '../models/watch_history_item.dart';

class LocalStorageService {
  LocalStorageService(this._prefs);

  final SharedPreferences _prefs;

  static const String _historyKey = 'azuraphim_watch_history_v1';
  static const String _episodeProgressKey = 'azuraphim_ep_progress_v1';
  static const String _favoritesKey = 'azuraphim_favorites_v1';
  static const String _preferredSourceKey = 'azuraphim_preferred_source_v1';
  static const String _customUserAgentKey = 'azuraphim_custom_ua_v1';
  static const String _customRefererKey = 'azuraphim_custom_referer_v1';

  static const int maxHistoryItems = 50;

  // --- Preferred API Source ---
  String getPreferredSource() {
    return _prefs.getString(_preferredSourceKey) ?? ApiConfig.kkphimSourceId;
  }

  Future<void> setPreferredSource(String sourceId) async {
    await _prefs.setString(_preferredSourceKey, sourceId);
  }

  // --- Custom HTTP Headers for Native HLS Player ---
  Map<String, String> getCustomHttpHeaders() {
    final headers = <String, String>{};
    final ua = _prefs.getString(_customUserAgentKey)?.trim();
    final ref = _prefs.getString(_customRefererKey)?.trim();
    if (ua != null && ua.isNotEmpty) {
      headers['User-Agent'] = ua;
    }
    if (ref != null && ref.isNotEmpty) {
      headers['Referer'] = ref;
    }
    return headers;
  }

  String getCustomUserAgent() => _prefs.getString(_customUserAgentKey) ?? '';

  String getCustomReferer() => _prefs.getString(_customRefererKey) ?? '';

  Future<void> saveCustomHttpHeaders({
    required String userAgent,
    required String referer,
  }) async {
    await _prefs.setString(_customUserAgentKey, userAgent.trim());
    await _prefs.setString(_customRefererKey, referer.trim());
  }

  // --- Watch History & Per-Episode Position ---
  List<WatchHistoryItem> getHistory() {
    final raw = _prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(WatchHistoryItem.fromJson)
          .where((item) => item.slug.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<WatchHistoryItem>> saveWatchProgress(WatchHistoryItem item) async {
    final list = getHistory().where((e) => e.slug != item.slug).toList();
    list.insert(0, item);
    if (list.length > maxHistoryItems) {
      list.removeRange(maxHistoryItems, list.length);
    }
    await _prefs.setString(
      _historyKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );

    if (item.episodeSlug.isNotEmpty) {
      await _saveEpisodePosition(item.slug, item.episodeSlug, item.positionSeconds);
    }
    return list;
  }

  int getEpisodePosition(String movieSlug, String episodeSlug) {
    final map = _getEpisodePositionsMap();
    final key = '$movieSlug::$episodeSlug';
    return map[key] ?? 0;
  }

  Future<void> _saveEpisodePosition(
    String movieSlug,
    String episodeSlug,
    int positionSeconds,
  ) async {
    final map = _getEpisodePositionsMap();
    map['$movieSlug::$episodeSlug'] = positionSeconds;
    if (map.length > 300) {
      final keysToRemove = map.keys.take(map.length - 300).toList();
      for (final k in keysToRemove) {
        map.remove(k);
      }
    }
    await _prefs.setString(_episodeProgressKey, jsonEncode(map));
  }

  Map<String, int> _getEpisodePositionsMap() {
    final raw = _prefs.getString(_episodeProgressKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
      );
    } catch (_) {
      return {};
    }
  }

  Future<List<WatchHistoryItem>> removeHistoryItem(String slug) async {
    final list = getHistory().where((e) => e.slug != slug).toList();
    await _prefs.setString(
      _historyKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
    return list;
  }

  Future<void> clearHistory() async {
    await _prefs.remove(_historyKey);
    await _prefs.remove(_episodeProgressKey);
  }

  // --- Favorites ---
  List<Movie> getFavorites() {
    final raw = _prefs.getString(_favoritesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded.whereType<Map<String, dynamic>>().map((m) {
        return Movie(
          id: m['id']?.toString() ?? m['slug']?.toString() ?? '',
          slug: m['slug']?.toString() ?? '',
          title: m['title']?.toString() ?? '',
          originalTitle: m['originalTitle']?.toString() ?? '',
          posterUrl: m['posterUrl']?.toString() ?? ApiConfig.fallbackPoster,
          backdropUrl: m['backdropUrl']?.toString() ?? ApiConfig.fallbackBackdrop,
          description: '',
          type: m['type']?.toString() ?? 'single',
          year: (m['year'] as num?)?.toInt() ?? 2026,
          quality: m['quality']?.toString() ?? 'FHD',
          lang: m['lang']?.toString() ?? 'Vietsub',
          duration: '',
          rating: (m['rating'] as num?)?.toDouble() ?? 0.0,
          episodeCurrent: m['episodeCurrent']?.toString() ?? 'Full',
          episodeTotal: '',
          categories: const [],
          countries: const [],
          director: '',
          casts: const [],
          trailerUrl: '',
          servers: const [],
          sourceId: m['sourceId']?.toString() ?? ApiConfig.kkphimSourceId,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Movie>> toggleFavorite(Movie movie) async {
    final list = getFavorites().toList();
    final idx = list.indexWhere((e) => e.slug == movie.slug);
    if (idx >= 0) {
      list.removeAt(idx);
    } else {
      list.insert(0, movie);
    }
    final serialized = list
        .map((m) => {
              'id': m.id,
              'slug': m.slug,
              'title': m.title,
              'originalTitle': m.originalTitle,
              'posterUrl': m.posterUrl,
              'backdropUrl': m.backdropUrl,
              'type': m.type,
              'year': m.year,
              'quality': m.quality,
              'lang': m.lang,
              'rating': m.rating,
              'episodeCurrent': m.episodeCurrent,
              'sourceId': m.sourceId,
            })
        .toList();
    await _prefs.setString(_favoritesKey, jsonEncode(serialized));
    return list;
  }
}
