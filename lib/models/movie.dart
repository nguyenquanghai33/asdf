import 'episode.dart';

class CategoryItem {
  const CategoryItem({required this.slug, required this.name});

  final String slug;
  final String name;
}

class Movie {
  const Movie({
    required this.id,
    required this.slug,
    required this.title,
    required this.originalTitle,
    required this.posterUrl,
    required this.backdropUrl,
    required this.description,
    required this.type,
    required this.year,
    required this.quality,
    required this.lang,
    required this.duration,
    required this.rating,
    required this.episodeCurrent,
    required this.episodeTotal,
    required this.categories,
    required this.countries,
    required this.director,
    required this.casts,
    required this.trailerUrl,
    required this.servers,
    required this.sourceId,
  });

  final String id;
  final String slug;
  final String title;
  final String originalTitle;
  final String posterUrl;
  final String backdropUrl;
  final String description;
  final String type; // 'single' | 'series' | 'anime' | 'tvshows'
  final int year;
  final String quality;
  final String lang;
  final String duration;
  final double rating;
  final String episodeCurrent;
  final String episodeTotal;
  final List<CategoryItem> categories;
  final List<CategoryItem> countries;
  final String director;
  final List<String> casts;
  final String trailerUrl;
  final List<ServerGroup> servers;
  final String sourceId;

  bool get hasPlayableServers =>
      servers.isNotEmpty && servers.any((s) => s.episodes.isNotEmpty);

  Movie copyWith({
    String? id,
    String? slug,
    String? title,
    String? originalTitle,
    String? posterUrl,
    String? backdropUrl,
    String? description,
    String? type,
    int? year,
    String? quality,
    String? lang,
    String? duration,
    double? rating,
    String? episodeCurrent,
    String? episodeTotal,
    List<CategoryItem>? categories,
    List<CategoryItem>? countries,
    String? director,
    List<String>? casts,
    String? trailerUrl,
    List<ServerGroup>? servers,
    String? sourceId,
  }) {
    return Movie(
      id: id ?? this.id,
      slug: slug ?? this.slug,
      title: title ?? this.title,
      originalTitle: originalTitle ?? this.originalTitle,
      posterUrl: posterUrl ?? this.posterUrl,
      backdropUrl: backdropUrl ?? this.backdropUrl,
      description: description ?? this.description,
      type: type ?? this.type,
      year: year ?? this.year,
      quality: quality ?? this.quality,
      lang: lang ?? this.lang,
      duration: duration ?? this.duration,
      rating: rating ?? this.rating,
      episodeCurrent: episodeCurrent ?? this.episodeCurrent,
      episodeTotal: episodeTotal ?? this.episodeTotal,
      categories: categories ?? this.categories,
      countries: countries ?? this.countries,
      director: director ?? this.director,
      casts: casts ?? this.casts,
      trailerUrl: trailerUrl ?? this.trailerUrl,
      servers: servers ?? this.servers,
      sourceId: sourceId ?? this.sourceId,
    );
  }
}

class HomeFeedData {
  const HomeFeedData({
    required this.heroBanners,
    required this.latest,
    required this.single,
    required this.series,
    required this.anime,
    required this.sourceId,
  });

  final List<Movie> heroBanners;
  final List<Movie> latest;
  final List<Movie> single;
  final List<Movie> series;
  final List<Movie> anime;
  final String sourceId;
}

class CatalogPageResult {
  const CatalogPageResult({
    required this.items,
    required this.currentPage,
    required this.totalPages,
    required this.totalItems,
  });

  final List<Movie> items;
  final int currentPage;
  final int totalPages;
  final int totalItems;

  bool get hasMore => currentPage < totalPages;
}
