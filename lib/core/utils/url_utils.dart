import '../constants/api_config.dart';

class UrlUtils {
  UrlUtils._();

  static String? normalizeKkphimImage(dynamic rawUrl, {String? cdnDomain}) {
    final clean = _cleanRawUrl(rawUrl);
    if (clean == null) return null;

    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }
    if (clean.startsWith('//')) {
      return 'https:$clean';
    }

    final cdn = (cdnDomain != null && cdnDomain.trim().isNotEmpty
            ? cdnDomain.trim()
            : ApiConfig.kkphimImageCdn)
        .replaceAll(RegExp(r'/+$'), '');
    final path = clean.replaceAll(RegExp(r'^/+'), '');
    if (path.startsWith('uploads/') || path.startsWith('upload/')) {
      return '$cdn/$path';
    }
    return '$cdn/uploads/movies/$path';
  }

  static String? normalizeVsmovImage(dynamic rawUrl) {
    final clean = _cleanRawUrl(rawUrl);
    if (clean == null) return null;

    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }
    if (clean.startsWith('//')) {
      return 'https:$clean';
    }

    final path = clean.replaceAll(RegExp(r'^/+'), '');
    if (path.startsWith('storage/images/')) {
      return 'https://vsmov.com/$path';
    }
    return '${ApiConfig.vsmovImageCdn}$path';
  }

  static String? _cleanRawUrl(dynamic rawUrl) {
    if (rawUrl is! String) return null;
    final clean = rawUrl.trim();
    if (clean.isEmpty || clean.contains('[object')) return null;
    return clean;
  }

  static String stripHtml(dynamic rawText, {String fallback = ''}) {
    if (rawText is! String) return fallback;
    final stripped = rawText
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return stripped.isEmpty ? fallback : stripped;
  }
}
