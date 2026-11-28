class Formatters {
  Formatters._();

  static String formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds.clamp(0, 86400 * 10);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$mm:$ss';
    }
    return '$mm:$ss';
  }

  static String formatSeconds(int seconds) {
    return formatDuration(Duration(seconds: seconds));
  }

  static String normalizeEpisodeName(String? rawName, int fallbackIndex) {
    final trimmed = (rawName ?? '').trim();
    if (trimmed.isEmpty) return 'Tập ${fallbackIndex + 1}';
    final lower = trimmed.toLowerCase();
    if (lower.contains('tập') || lower.contains('full') || lower.contains('tap')) {
      return trimmed;
    }
    return 'Tập $trimmed';
  }

  static String shortEpisodeLabel(String episodeName) {
    final cleaned = episodeName
        .replaceAll(RegExp(r'^Tập\s*', caseSensitive: false), '')
        .trim();
    return cleaned.isEmpty ? episodeName : cleaned;
  }

  static int? extractEpisodeNumber(String value) {
    final match = RegExp(r'(\d+)').firstMatch(value);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  static String formatRelativeTime(int epochMillis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMillis);
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Vừa xem xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    if (diff.inDays < 7) return '${diff.inDays} ngày trước';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }
}
