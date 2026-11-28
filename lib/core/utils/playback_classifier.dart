import '../constants/api_config.dart';
import '../../models/episode.dart';

class PlaybackClassifier {
  PlaybackClassifier._();

  static final RegExp _directMediaExtRegex = RegExp(
    r'\.(m3u8|mp4|mkv|webm|mov|ts)$',
    caseSensitive: false,
  );

  static bool isDirectStreamUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) return false;
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    final path = uri.path.toLowerCase();
    return _directMediaExtRegex.hasMatch(path);
  }

  /// Extracts a direct stream URL from a wrapper embed like
  /// `https://player.phimapi.com/player/?url=https://.../index.m3u8`.
  static String? extractEmbeddedDirectStream(String embedUrl) {
    final uri = Uri.tryParse(embedUrl.trim());
    if (uri == null) return null;
    final nestedUrl = uri.queryParameters['url'];
    if (nestedUrl != null && isDirectStreamUrl(nestedUrl)) {
      return nestedUrl.trim();
    }
    return null;
  }

  static PlaybackTarget classify(
    Episode episode, {
    String sourceId = '',
    Map<String, String>? customHeaders,
  }) {
    final m3u8 = episode.linkM3u8.trim();
    final embed = episode.linkEmbed.trim();

    final mergedHeaders = <String, String>{
      'User-Agent': ApiConfig.defaultUserAgent,
      ...?customHeaders,
    };

    // Case 1: Direct stream link (.m3u8 / .mp4) -> Native HLS Player (media_kit)
    if (m3u8.isNotEmpty) {
      final m3u8Uri = Uri.tryParse(m3u8);
      if (m3u8Uri != null &&
          (m3u8Uri.scheme == 'http' || m3u8Uri.scheme == 'https')) {
        return PlaybackTarget(
          mode: PlaybackMode.nativeStream,
          url: m3u8,
          httpHeaders: mergedHeaders,
          allowedEmbedHosts: const {},
          label: 'Native HLS',
        );
      }
    }

    final extracted = extractEmbeddedDirectStream(embed);
    if (extracted != null) {
      return PlaybackTarget(
        mode: PlaybackMode.nativeStream,
        url: extracted,
        httpHeaders: mergedHeaders,
        allowedEmbedHosts: const {},
        label: 'Native HLS',
      );
    }

    if (isDirectStreamUrl(embed)) {
      return PlaybackTarget(
        mode: PlaybackMode.nativeStream,
        url: embed,
        httpHeaders: mergedHeaders,
        allowedEmbedHosts: const {},
        label: 'Native Stream',
      );
    }

    // Case 2: Embed-only URL (e.g. VSMOV) -> Isolated WebView Player
    final embedUri = Uri.tryParse(embed);
    if (embed.isNotEmpty &&
        embedUri != null &&
        (embedUri.scheme == 'http' || embedUri.scheme == 'https') &&
        embedUri.host.isNotEmpty) {
      final hosts = buildAllowedEmbedRoots(embedUri.host);
      return PlaybackTarget(
        mode: PlaybackMode.isolatedEmbed,
        url: embed,
        httpHeaders: mergedHeaders,
        allowedEmbedHosts: hosts,
        label: sourceId == ApiConfig.vsmovSourceId
            ? 'VSMOV Embed'
            : 'Embed WebView',
      );
    }

    return const PlaybackTarget(
      mode: PlaybackMode.unavailable,
      url: '',
      httpHeaders: {},
      allowedEmbedHosts: {},
      label: 'Không khả dụng',
    );
  }

  static String extractRootDomain(String host) {
    final lower = host.toLowerCase().trim();
    final parts = lower.split('.').where((p) => p.isNotEmpty).toList();
    if (parts.length <= 2) return lower;
    return '${parts[parts.length - 2]}.${parts.last}';
  }

  static Set<String> buildAllowedEmbedRoots(String embedHost) {
    final lower = embedHost.toLowerCase().trim();
    final root = extractRootDomain(lower);
    final allowed = <String>{lower, root};
    if (root == 'streamvsmov.com') {
      allowed.add('vsmov.com');
      allowed.add('vsphim.com');
    } else if (root == 'phimapi.com') {
      allowed.add('kkphim.com');
    }
    return allowed;
  }

  static bool isNavigationAllowed(Uri targetUri, Set<String> allowedRoots) {
    final scheme = targetUri.scheme.toLowerCase();
    if (targetUri.toString() == 'about:blank' ||
        scheme == 'about' ||
        scheme == 'blob' ||
        scheme == 'data') {
      return true;
    }

    if (scheme != 'http' && scheme != 'https') {
      return false;
    }

    final host = targetUri.host.toLowerCase();
    if (host.isEmpty) return false;

    for (final root in allowedRoots) {
      if (host == root || host.endsWith('.$root')) {
        return true;
      }
    }
    return false;
  }
}
