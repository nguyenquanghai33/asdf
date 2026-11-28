import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/api_config.dart';
import '../core/constants/app_colors.dart';
import '../models/catalog_filter.dart';
import '../models/movie.dart';
import '../models/watch_history_item.dart';
import '../providers/app_providers.dart';
import '../widgets/continue_watching_rail.dart';
import '../widgets/hero_carousel.dart';
import '../widgets/movie_horizontal_list.dart';
import '../widgets/shimmer_skeletons.dart';
import 'movie_detail_screen.dart';
import 'watch_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _openDetail(BuildContext context, Movie movie) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MovieDetailScreen(
          slug: movie.slug,
          initialMovie: movie,
        ),
      ),
    );
  }

  void _openWatchDirect(BuildContext context, Movie movie) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WatchScreen(
          slug: movie.slug,
          initialSourceId: movie.sourceId,
        ),
      ),
    );
  }

  void _resumeHistory(BuildContext context, WatchHistoryItem item) {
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

  void _openCatalogFilter(WidgetRef ref, String type) {
    ref.read(catalogControllerProvider.notifier).applyFilter(
          CatalogFilter(type: type),
        );
    ref.read(mainTabIndexProvider.notifier).setTab(1);
  }

  Future<void> _showHeaderSettingsDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final current = ref.read(customHeadersProvider);
    final uaController = TextEditingController(text: current.userAgent);
    final refController = TextEditingController(text: current.referer);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.border),
        ),
        title: const Text(
          'HTTP Headers (Native Player)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Tuỳ chỉnh User-Agent và Referer gửi kèm khi phát luồng .m3u8/.mp4 (để trống nếu dùng mặc định).',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: uaController,
              decoration: const InputDecoration(
                labelText: 'User-Agent',
                hintText: 'Mozilla/5.0 ...',
              ),
              style: const TextStyle(fontSize: 12.5),
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: refController,
              decoration: const InputDecoration(
                labelText: 'Referer',
                hintText: 'https://film.quanghai31.io.vn/',
              ),
              style: const TextStyle(fontSize: 12.5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(customHeadersProvider.notifier).updateHeaders(
                    userAgent: uaController.text,
                    referer: refController.text,
                  );
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Đã lưu cấu hình HTTP Headers')),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentRose,
              foregroundColor: Colors.white,
            ),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    uaController.dispose();
    refController.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(homeFeedProvider);
    final activeSource = ref.watch(activeSourceProvider);
    final history = ref.watch(watchHistoryProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: AppColors.background.withValues(alpha: 0.72),
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.accentRose],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 9),
            const Text(
              'AZURAPHIM',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            initialValue: activeSource,
            color: AppColors.surfaceElevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.border),
            ),
            onSelected: (src) {
              ref.read(activeSourceProvider.notifier).setSource(src);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: ApiConfig.kkphimSourceId,
                child: Row(
                  children: [
                    Icon(Icons.bolt_rounded, color: AppColors.accentEmerald, size: 18),
                    SizedBox(width: 8),
                    Text('Nguồn KKPhim (HLS)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: ApiConfig.vsmovSourceId,
                child: Row(
                  children: [
                    Icon(Icons.language_rounded, color: AppColors.accentAmber, size: 18),
                    SizedBox(width: 8),
                    Text('Nguồn VSMOV (Embed)'),
                  ],
                ),
              ),
            ],
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: activeSource == ApiConfig.kkphimSourceId
                          ? AppColors.accentEmerald
                          : AppColors.accentAmber,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    activeSource == ApiConfig.kkphimSourceId
                        ? 'KKPhim'
                        : 'VSMOV',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down_rounded, size: 16),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Cấu hình HTTP Headers',
            onPressed: () => _showHeaderSettingsDialog(context, ref),
            icon: const Icon(Icons.tune_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'Tìm kiếm phim',
            onPressed: () =>
                ref.read(mainTabIndexProvider.notifier).setTab(1),
            icon: const Icon(Icons.search_rounded, size: 22),
          ),
        ],
      ),
      body: homeAsync.when(
        loading: () => const HomeShimmerSkeleton(),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 52,
                  color: AppColors.accentRose,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Không thể tải danh sách phim',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  err.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(homeFeedProvider),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentRose,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Thử Lại'),
                ),
              ],
            ),
          ),
        ),
        data: (feed) {
          return RefreshIndicator(
            color: AppColors.accentRose,
            backgroundColor: AppColors.surface,
            onRefresh: () async {
              ref.invalidate(homeFeedProvider);
              await ref.read(homeFeedProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                HeroCarousel(
                  movies: feed.heroBanners,
                  onWatchTap: (m) => _openWatchDirect(context, m),
                  onDetailTap: (m) => _openDetail(context, m),
                ),
                const SizedBox(height: 18),
                if (history.isNotEmpty) ...[
                  ContinueWatchingRail(
                    items: history,
                    onResumeTap: (item) => _resumeHistory(context, item),
                    onSeeAllTap: () =>
                        ref.read(mainTabIndexProvider.notifier).setTab(2),
                  ),
                  const SizedBox(height: 22),
                ],
                MovieHorizontalList(
                  title: 'Phim Mới Cập Nhật',
                  icon: Icons.auto_awesome_rounded,
                  accentColor: AppColors.accentRose,
                  movies: feed.latest,
                  onMovieTap: (m) => _openDetail(context, m),
                  onSeeAll: () => _openCatalogFilter(ref, 'all'),
                ),
                const SizedBox(height: 22),
                MovieHorizontalList(
                  title: 'Phim Lẻ Tuyển Chọn',
                  icon: Icons.local_movies_rounded,
                  accentColor: AppColors.accentAmber,
                  movies: feed.single,
                  onMovieTap: (m) => _openDetail(context, m),
                  onSeeAll: () => _openCatalogFilter(ref, 'single'),
                ),
                const SizedBox(height: 22),
                MovieHorizontalList(
                  title: 'Phim Bộ Đang Hot',
                  icon: Icons.live_tv_rounded,
                  accentColor: AppColors.accentCyan,
                  movies: feed.series,
                  onMovieTap: (m) => _openDetail(context, m),
                  onSeeAll: () => _openCatalogFilter(ref, 'series'),
                ),
                const SizedBox(height: 22),
                MovieHorizontalList(
                  title: 'Hoạt Hình & Anime',
                  icon: Icons.animation_rounded,
                  accentColor: AppColors.accentEmerald,
                  movies: feed.anime,
                  onMovieTap: (m) => _openDetail(context, m),
                  onSeeAll: () => _openCatalogFilter(ref, 'anime'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
