import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/formatters.dart';
import '../models/watch_history_item.dart';
import '../providers/app_providers.dart';
import '../widgets/cached_poster_image.dart';
import 'movie_detail_screen.dart';
import 'watch_screen.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        title: const Text('Xóa lịch sử xem?'),
        content: const Text(
          'Toàn bộ tiến độ các phim đang xem dở sẽ bị xóa khỏi thiết bị.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentRose,
              foregroundColor: Colors.white,
            ),
            child: const Text('Xóa tất cả'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(watchHistoryProvider.notifier).clearAll();
    }
  }

  void _resumeWatch(BuildContext context, WatchHistoryItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WatchScreen(
          slug: item.slug,
          initialSourceId: item.sourceId,
          initialServerId: item.serverId,
          initialEpisodeSlug: item.episodeSlug,
          resumePositionSeconds: item.positionSeconds,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(watchHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch Sử Xem'),
        actions: [
          if (history.isNotEmpty)
            TextButton.icon(
              onPressed: () => _confirmClearAll(context, ref),
              icon: const Icon(
                Icons.delete_sweep_rounded,
                color: AppColors.accentRose,
                size: 19,
              ),
              label: const Text(
                'Xóa hết',
                style: TextStyle(color: AppColors.accentRose),
              ),
            ),
        ],
      ),
      body: history.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.history_toggle_off_rounded,
                      size: 54,
                      color: AppColors.textMuted,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Chưa có lịch sử xem phim',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Phim, tập và vị trí giây đang xem sẽ tự động được lưu để bạn xem tiếp nhanh chóng.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: history.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = history[index];
                return InkWell(
                  onTap: () => _resumeWatch(context, item),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 78,
                          height: 112,
                          child: CachedPosterImage(
                            imageUrl: item.posterUrl,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (item.originalTitle.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  item.originalTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 7),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentRose
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      item.episodeName.isNotEmpty
                                          ? item.episodeName
                                          : 'Tập 1',
                                      style: const TextStyle(
                                        color: AppColors.accentRose,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      item.isNativeMode
                                          ? 'Native HLS'
                                          : 'VSMOV Embed',
                                      style: TextStyle(
                                        color: item.isNativeMode
                                            ? AppColors.accentEmerald
                                            : AppColors.accentAmber,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (item.positionSeconds > 0) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: item.progressRatio > 0
                                        ? item.progressRatio
                                        : 0.15,
                                    minHeight: 3.5,
                                    backgroundColor: AppColors.surfaceElevated,
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      AppColors.accentRose,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                              ],
                              Row(
                                children: [
                                  Text(
                                    item.positionSeconds > 0
                                        ? 'Dừng ở ${Formatters.formatSeconds(item.positionSeconds)}'
                                        : Formatters.formatRelativeTime(
                                            item.updatedAt,
                                          ),
                                    style: const TextStyle(
                                      color: AppColors.accentCyan,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Chi tiết phim',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              MovieDetailScreen(slug: item.slug),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.info_outline_rounded,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Xóa',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    onPressed: () => ref
                                        .read(watchHistoryProvider.notifier)
                                        .removeItem(item.slug),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
