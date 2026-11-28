class WatchHistoryItem {
  const WatchHistoryItem({
    required this.slug,
    required this.title,
    required this.originalTitle,
    required this.posterUrl,
    required this.backdropUrl,
    required this.year,
    required this.quality,
    required this.sourceId,
    required this.serverId,
    required this.serverName,
    required this.episodeSlug,
    required this.episodeName,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.isNativeMode,
    required this.updatedAt,
  });

  final String slug;
  final String title;
  final String originalTitle;
  final String posterUrl;
  final String backdropUrl;
  final int year;
  final String quality;
  final String sourceId;
  final String serverId;
  final String serverName;
  final String episodeSlug;
  final String episodeName;
  final int positionSeconds;
  final int durationSeconds;
  final bool isNativeMode;
  final int updatedAt;

  double get progressRatio {
    if (durationSeconds <= 0) return 0.0;
    return (positionSeconds / durationSeconds).clamp(0.0, 1.0);
  }

  factory WatchHistoryItem.fromJson(Map<String, dynamic> json) {
    return WatchHistoryItem(
      slug: json['slug']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      originalTitle: json['originalTitle']?.toString() ?? '',
      posterUrl: json['posterUrl']?.toString() ?? '',
      backdropUrl: json['backdropUrl']?.toString() ?? '',
      year: (json['year'] as num?)?.toInt() ?? 2026,
      quality: json['quality']?.toString() ?? 'FHD',
      sourceId: json['sourceId']?.toString() ?? 'kkphim',
      serverId: json['serverId']?.toString() ?? '',
      serverName: json['serverName']?.toString() ?? '',
      episodeSlug: json['episodeSlug']?.toString() ?? '',
      episodeName: json['episodeName']?.toString() ?? '',
      positionSeconds: (json['positionSeconds'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      isNativeMode: json['isNativeMode'] as bool? ?? true,
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'slug': slug,
        'title': title,
        'originalTitle': originalTitle,
        'posterUrl': posterUrl,
        'backdropUrl': backdropUrl,
        'year': year,
        'quality': quality,
        'sourceId': sourceId,
        'serverId': serverId,
        'serverName': serverName,
        'episodeSlug': episodeSlug,
        'episodeName': episodeName,
        'positionSeconds': positionSeconds,
        'durationSeconds': durationSeconds,
        'isNativeMode': isNativeMode,
        'updatedAt': updatedAt,
      };
}
