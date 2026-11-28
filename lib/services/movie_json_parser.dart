import '../core/constants/api_config.dart';
import '../core/utils/url_utils.dart';
import '../models/episode.dart';
import '../models/movie.dart';

class MovieJsonParser {
  MovieJsonParser._();

  static Movie? parseMovie(
    dynamic rawData, {
    required String sourceId,
    String? cdnDomain,
    List<dynamic>? rawEpisodes,
  }) {
    if (rawData is! Map<String, dynamic>) return null;

    final slug = rawData['slug']?.toString().trim() ?? '';
    if (slug.isEmpty) return null;

    String? poster;
    String? backdrop;
    if (sourceId == ApiConfig.kkphimSourceId) {
      poster = UrlUtils.normalizeKkphimImage(
            rawData['poster_url'],
            cdnDomain: cdnDomain,
          ) ??
          UrlUtils.normalizeKkphimImage(
            rawData['thumb_url'],
            cdnDomain: cdnDomain,
          );
      backdrop = UrlUtils.normalizeKkphimImage(
            rawData['thumb_url'],
            cdnDomain: cdnDomain,
          ) ??
          poster;
    } else {
      poster = UrlUtils.normalizeVsmovImage(rawData['poster_url']) ??
          UrlUtils.normalizeVsmovImage(rawData['thumb_url']);
      backdrop = UrlUtils.normalizeVsmovImage(rawData['thumb_url']) ?? poster;
    }

    final rating = _parseRating(rawData);
    final year = int.tryParse(
          (rawData['year'] ?? rawData['publish_year'] ?? '').toString(),
        ) ??
        DateTime.now().year;

    final categories = _parseTaxonomies(rawData['category'] ?? rawData['genres']);
    final countries = _parseTaxonomies(rawData['country'] ?? rawData['countries']);
    final casts = _parseStringList(rawData['actor'] ?? rawData['casts']);
    final directors = _parseStringList(rawData['director']);

    final rawType = rawData['type']?.toString().toLowerCase() ?? 'single';
    final epTotalRaw = rawData['episode_total']?.toString() ?? '';
    final epTotalNum = int.tryParse(epTotalRaw) ?? 0;

    String normalizedType = rawType;
    if (rawType == 'hoathinh' ||
        categories.any(
          (c) =>
              c.name.toLowerCase().contains('hoạt hình') ||
              c.name.toLowerCase().contains('anime'),
        )) {
      normalizedType = 'anime';
    } else if (rawType == 'series' || epTotalNum > 1) {
      normalizedType = 'series';
    }

    final servers = parseServers(
      rawEpisodes ?? (rawData['episodes'] as List<dynamic>?),
      sourceId: sourceId,
    );

    final title = (rawData['name'] ?? rawData['title'] ?? rawData['origin_name'])
            ?.toString()
            .trim() ??
        'Phim Mới';
    final originalTitle =
        (rawData['origin_name'] ?? rawData['original_name'] ?? title)
            .toString()
            .trim();

    return Movie(
      id: '${sourceId}_${rawData['_id'] ?? rawData['id'] ?? slug}',
      slug: slug,
      title: title,
      originalTitle: originalTitle,
      posterUrl: poster ?? ApiConfig.fallbackPoster,
      backdropUrl: backdrop ?? ApiConfig.fallbackBackdrop,
      description: UrlUtils.stripHtml(
        rawData['content'] ?? rawData['description'],
        fallback: 'Nội dung bộ phim đang được cập nhật...',
      ),
      type: normalizedType,
      year: year,
      quality: _nonEmptyString(rawData['quality'], fallback: 'FHD'),
      lang: _nonEmptyString(rawData['lang'], fallback: 'Vietsub'),
      duration: _nonEmptyString(
        rawData['time'] ?? rawData['duration'],
        fallback: 'Đang cập nhật',
      ),
      rating: rating,
      episodeCurrent: _nonEmptyString(
        rawData['episode_current'],
        fallback: epTotalNum > 1 ? '$epTotalNum Tập' : 'Full HD',
      ),
      episodeTotal: epTotalRaw.isNotEmpty ? '$epTotalRaw Tập' : '1 Tập',
      categories: categories,
      countries: countries,
      director: directors.isNotEmpty ? directors.join(', ') : 'Đang cập nhật',
      casts: casts,
      trailerUrl: rawData['trailer_url']?.toString().trim() ?? '',
      servers: servers,
      sourceId: sourceId,
    );
  }

  static List<ServerGroup> parseServers(
    List<dynamic>? rawEpisodes, {
    required String sourceId,
  }) {
    if (rawEpisodes == null || rawEpisodes.isEmpty) return const [];

    final result = <ServerGroup>[];
    for (var sIdx = 0; sIdx < rawEpisodes.length; sIdx++) {
      final server = rawEpisodes[sIdx];
      if (server is! Map<String, dynamic>) continue;

      final rawServerName =
          (server['server_name'] ?? server['name'] ?? 'Server #${sIdx + 1}')
              .toString()
              .replaceAll(RegExp(r'[\r\n]+'), ' ')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();

      final rawDataList =
          server['server_data'] ?? server['items'] ?? server['episodes'];
      if (rawDataList is! List) continue;

      final episodes = <Episode>[];
      for (var eIdx = 0; eIdx < rawDataList.length; eIdx++) {
        final epRaw = rawDataList[eIdx];
        if (epRaw is Map<String, dynamic>) {
          final ep = Episode.fromJson(epRaw, eIdx);
          if (ep.linkM3u8.isNotEmpty || ep.linkEmbed.isNotEmpty) {
            episodes.add(ep);
          }
        }
      }

      if (episodes.isNotEmpty) {
        result.add(
          ServerGroup(
            serverId: '${sourceId}_srv_${sIdx + 1}',
            serverName:
                rawServerName.isEmpty ? 'Server #${sIdx + 1}' : rawServerName,
            sourceId: sourceId,
            episodes: episodes,
          ),
        );
      }
    }
    return result;
  }

  static double _parseRating(Map<String, dynamic> rawData) {
    final tmdb = rawData['tmdb'];
    if (tmdb is Map<String, dynamic>) {
      final v = double.tryParse(tmdb['vote_average']?.toString() ?? '');
      if (v != null && v > 0) return double.parse(v.toStringAsFixed(1));
    }
    final imdb = rawData['imdb'];
    if (imdb is Map<String, dynamic>) {
      final v = double.tryParse(imdb['vote_average']?.toString() ?? '');
      if (v != null && v > 0) return double.parse(v.toStringAsFixed(1));
    }
    final direct = double.tryParse(
      (rawData['vote_average'] ?? rawData['rating'] ?? '').toString(),
    );
    if (direct != null && direct > 0) {
      return double.parse(direct.toStringAsFixed(1));
    }
    return 0.0;
  }

  static List<CategoryItem> _parseTaxonomies(dynamic raw) {
    if (raw is! List) return const [];
    final items = <CategoryItem>[];
    for (final entry in raw) {
      if (entry is Map<String, dynamic>) {
        final name = (entry['name'] ?? entry['title'] ?? '').toString().trim();
        final slug = (entry['slug'] ?? '').toString().trim();
        if (name.isNotEmpty) {
          items.add(CategoryItem(
            slug: slug.isNotEmpty ? slug : _slugify(name),
            name: name,
          ));
        }
      } else if (entry is String && entry.trim().isNotEmpty) {
        final name = entry.trim();
        items.add(CategoryItem(slug: _slugify(name), name: name));
      }
    }
    return items;
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return raw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

  static String _nonEmptyString(dynamic val, {required String fallback}) {
    final s = val?.toString().trim() ?? '';
    return s.isEmpty ? fallback : s;
  }

  static String _slugify(String text) {
    return text.toLowerCase().trim().replaceAll(RegExp(r'\s+'), '-');
  }

  static List<Movie> extractMovieList(
    Map<String, dynamic> data, {
    required String sourceId,
    String? fallbackCdn,
  }) {
    final nested = data['data'];
    final cdn = (nested is Map<String, dynamic>
            ? nested['APP_DOMAIN_CDN_IMAGE']
            : null) ??
        data['APP_DOMAIN_CDN_IMAGE'] ??
        fallbackCdn;

    final rawItems = (data['items'] is List)
        ? data['items'] as List<dynamic>
        : (nested is Map<String, dynamic> && nested['items'] is List)
            ? nested['items'] as List<dynamic>
            : const <dynamic>[];

    return rawItems
        .map((item) => parseMovie(
              item,
              sourceId: sourceId,
              cdnDomain: cdn?.toString(),
            ))
        .whereType<Movie>()
        .toList();
  }

  static CatalogPageResult extractCatalogResult(
    Map<String, dynamic> data, {
    required String sourceId,
    required int requestedPage,
    String? fallbackCdn,
  }) {
    final items = extractMovieList(
      data,
      sourceId: sourceId,
      fallbackCdn: fallbackCdn,
    );
    final nested = data['data'];
    final nestedParams = nested is Map<String, dynamic> ? nested['params'] : null;
    final paginationRaw = data['pagination'] ??
        (nestedParams is Map<String, dynamic>
            ? nestedParams['pagination']
            : null);

    int currentPage = requestedPage;
    int totalPages = 1;
    int totalItems = items.length;

    if (paginationRaw is Map<String, dynamic>) {
      currentPage =
          int.tryParse(paginationRaw['currentPage']?.toString() ?? '') ??
              requestedPage;
      totalItems =
          int.tryParse(paginationRaw['totalItems']?.toString() ?? '') ??
              items.length;
      totalPages =
          int.tryParse(paginationRaw['totalPages']?.toString() ?? '') ??
              ((totalItems / 24).ceil().clamp(1, 9999));
    }

    return CatalogPageResult(
      items: items,
      currentPage: currentPage,
      totalPages: totalPages,
      totalItems: totalItems,
    );
  }
}
