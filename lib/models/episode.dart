enum PlaybackMode {
  nativeStream,
  isolatedEmbed,
  unavailable,
}

class PlaybackTarget {
  const PlaybackTarget({
    required this.mode,
    required this.url,
    required this.httpHeaders,
    required this.allowedEmbedHosts,
    required this.label,
  });

  final PlaybackMode mode;
  final String url;
  final Map<String, String> httpHeaders;
  final Set<String> allowedEmbedHosts;
  final String label;

  bool get isNative => mode == PlaybackMode.nativeStream;
  bool get isEmbed => mode == PlaybackMode.isolatedEmbed;
}

class Episode {
  const Episode({
    required this.name,
    required this.slug,
    this.filename = '',
    this.linkEmbed = '',
    this.linkM3u8 = '',
  });

  final String name;
  final String slug;
  final String filename;
  final String linkEmbed;
  final String linkM3u8;

  bool get hasDirectStream =>
      linkM3u8.trim().isNotEmpty ||
      linkEmbed.toLowerCase().contains('.m3u8') ||
      linkEmbed.toLowerCase().contains('.mp4');

  factory Episode.fromJson(Map<String, dynamic> json, int index) {
    final rawName = json['name']?.toString().trim() ?? '';
    final normalizedName = rawName.isEmpty
        ? 'Tập ${index + 1}'
        : (rawName.toLowerCase().contains('tập') ||
                rawName.toLowerCase().contains('full')
            ? rawName
            : 'Tập $rawName');
    final rawSlug = json['slug']?.toString().trim() ?? '';
    final slug = rawSlug.isNotEmpty
        ? rawSlug
        : 'tap-${rawName.isNotEmpty ? rawName : index + 1}';

    return Episode(
      name: normalizedName,
      slug: slug,
      filename: json['filename']?.toString() ?? '',
      linkEmbed: json['link_embed']?.toString().trim() ?? '',
      linkM3u8: json['link_m3u8']?.toString().trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'slug': slug,
        'filename': filename,
        'link_embed': linkEmbed,
        'link_m3u8': linkM3u8,
      };
}

class ServerGroup {
  const ServerGroup({
    required this.serverId,
    required this.serverName,
    required this.sourceId,
    required this.episodes,
    this.customHeaders = const {},
  });

  final String serverId;
  final String serverName;
  final String sourceId;
  final List<Episode> episodes;
  final Map<String, String> customHeaders;

  bool get prefersNativePlayer =>
      episodes.any((e) => e.linkM3u8.trim().isNotEmpty || e.hasDirectStream);

  String get displayTag =>
      prefersNativePlayer ? 'Native HLS' : 'VSMOV Embed';

  String get fullDisplayName {
    final prefix = sourceId == 'kkphim'
        ? 'KKPhim'
        : (sourceId == 'vsmov' ? 'VSMOV' : sourceId.toUpperCase());
    if (serverName.toLowerCase().contains(prefix.toLowerCase())) {
      return serverName;
    }
    return '$prefix • $serverName';
  }
}
