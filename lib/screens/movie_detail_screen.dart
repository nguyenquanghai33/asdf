import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/formatters.dart';
import '../models/catalog_filter.dart';
import '../models/episode.dart';
import '../models/movie.dart';
import '../models/watch_history_item.dart';
import '../providers/app_providers.dart';
import '../widgets/cached_poster_image.dart';
import '../widgets/server_episode_sheet.dart';
import 'watch_screen.dart';

class MovieDetailScreen extends ConsumerStatefulWidget {
  const MovieDetailScreen({
    super.key,
    required this.slug,
    this.initialMovie,
  });

  final String slug;
  final Movie? initialMovie;

  @override
  ConsumerState<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends ConsumerState<MovieDetailScreen> {
  int _selectedServerIdx = 0;
  bool _descriptionExpanded = false;
  bool _initializedFromHistory = false;

  void _syncServerWithHistory(Movie movie, WatchHistoryItem? historyItem) {
    if (_initializedFromHistory || historyItem == null || movie.servers.isEmpty) {
      return;
    }
    _initializedFromHistory = true;
    final idx = movie.servers.indexWhere((s) => s.serverId == historyItem.serverId);
    if (idx >= 0) {
      _selectedServerIdx = idx;
    }
  }

  void _openPlayer(
    Movie movie, {
    required int serverIndex,
    required Episode episode,
    int resumeSeconds = 0,
  }) {
    final safeIdx = serverIndex.clamp(0, movie.servers.length - 1);
    final server = movie.servers[safeIdx];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WatchScreen(
          slug: movie.slug,
          preloadedMovie: movie,
          initialServerId: server.serverId,
          initialEpisodeSlug: episode.slug,
          resumePositionSeconds: resumeSeconds,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(
      movieDetailProvider((
        slug: widget.slug,
        source: widget.initialMovie?.sourceId,
      )),
    );
    final favorites = ref.watch(favoritesProvider);
    final history = ref.watch(watchHistoryProvider);
    final historyItem = history.cast<WatchHistoryItem?>().firstWhere(
          (e) => e?.slug == widget.slug,
          orElse: () => null,
        );

    final preview = widget.initialMovie;

    return Scaffold(
      body: detailAsync.when(
        loading: () => _buildLoadingOrPreview(preview),
        error: (err, _) => _buildError(err),
        data: (movie) {
          _syncServerWithHistory(movie, historyItem);
          final isFav = favorites.any((m) => m.slug == movie.slug);
          final safeServerIdx = movie.servers.isEmpty
              ? 0
              : _selectedServerIdx.clamp(0, movie.servers.length - 1);
          final activeServer =
              movie.servers.isNotEmpty ? movie.servers[safeServerIdx] : null;
          final defaultEp =
              activeServer != null && activeServer.episodes.isNotEmpty
                  ? (historyItem != null
                      ? activeServer.episodes.firstWhere(
                          (e) => e.slug == historyItem.episodeSlug,
                          orElse: () => activeServer.episodes.first,
                        )
                      : activeServer.episodes.first)
                  : null;

          final resumeSec = (defaultEp != null &&
                  historyItem != null &&
                  defaultEp.slug == historyItem.episodeSlug)
              ? historyItem.positionSeconds
              : 0;

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 330,
                pinned: true,
                backgroundColor: AppColors.background,
                leading: Padding(
                  padding: const EdgeInsets.all(8),
                  child: CircleAvatar(
                    backgroundColor: Colors.black.withValues(alpha: 0.55),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: CircleAvatar(
                      backgroundColor: Colors.black.withValues(alpha: 0.55),
                      child: IconButton(
                        icon: Icon(
                          isFav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isFav ? AppColors.accentRose : Colors.white,
                          size: 20,
                        ),
                        onPressed: () async {
                          final added = await ref
                              .read(favoritesProvider.notifier)
                              .toggle(movie);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                added
                                    ? 'Đã lưu "${movie.title}" vào Yêu thích'
                                    : 'Đã xóa "${movie.title}" khỏi Yêu thích',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      CachedPosterImage(
                        imageUrl: movie.backdropUrl,
                        fit: BoxFit.cover,
                      ),
                      BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(
                          color: AppColors.background.withValues(alpha: 0.45),
                        ),
                      ),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              AppColors.background,
                            ],
                            stops: [0.3, 1.0],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 14,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            SizedBox(
                              width: 112,
                              height: 164,
                              child: CachedPosterImage(
                                imageUrl: movie.posterUrl,
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    movie.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      height: 1.15,
                                    ),
                                  ),
                                  if (movie.originalTitle.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      '${movie.originalTitle} (${movie.year})',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.accentRose,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      if (movie.rating > 0)
                                        _MetaTag(
                                          text: '★ ${movie.rating}',
                                          bg: AppColors.accentAmber
                                              .withValues(alpha: 0.2),
                                          fg: AppColors.accentAmber,
                                        ),
                                      _MetaTag(
                                        text: movie.quality,
                                        bg: AppColors.accentRose,
                                        fg: Colors.white,
                                      ),
                                      _MetaTag(
                                        text: movie.lang,
                                        bg: AppColors.surfaceElevated,
                                        fg: AppColors.textPrimary,
                                      ),
                                      _MetaTag(
                                        text: movie.episodeCurrent,
                                        bg: AppColors.surfaceElevated,
                                        fg: AppColors.accentCyan,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (defaultEp != null)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _openPlayer(
                              movie,
                              serverIndex: safeServerIdx,
                              episode: defaultEp,
                              resumeSeconds: resumeSec,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accentRose,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.play_arrow_rounded, size: 24),
                            label: Text(
                              historyItem != null
                                  ? (resumeSec > 5
                                      ? 'Xem Tiếp ${defaultEp.name} (${Formatters.formatSeconds(resumeSec)})'
                                      : 'Xem Tiếp ${defaultEp.name}')
                                  : 'Xem Phim Ngay (${defaultEp.name})',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      if (movie.categories.isNotEmpty ||
                          movie.countries.isNotEmpty) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ...movie.categories.map(
                              (c) => ActionChip(
                                label: Text(c.name),
                                onPressed: () {
                                  ref
                                      .read(catalogControllerProvider.notifier)
                                      .applyFilter(
                                        CatalogFilter(categorySlug: c.slug),
                                      );
                                  Navigator.of(context).pop();
                                  ref
                                      .read(mainTabIndexProvider.notifier)
                                      .setTab(1);
                                },
                              ),
                            ),
                            ...movie.countries.map(
                              (c) => ActionChip(
                                label: Text(c.name),
                                onPressed: () {
                                  ref
                                      .read(catalogControllerProvider.notifier)
                                      .applyFilter(
                                        CatalogFilter(countrySlug: c.slug),
                                      );
                                  Navigator.of(context).pop();
                                  ref
                                      .read(mainTabIndexProvider.notifier)
                                      .setTab(1);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                      ],
                      ServerAndEpisodeSelector(
                        servers: movie.servers,
                        selectedServerIndex: safeServerIdx,
                        selectedEpisodeSlug: historyItem?.episodeSlug,
                        onServerSelected: (idx) {
                          setState(() => _selectedServerIdx = idx);
                        },
                        onEpisodeSelected: (ep) {
                          final savedPos = ref
                              .read(localStorageProvider)
                              .getEpisodePosition(movie.slug, ep.slug);
                          _openPlayer(
                            movie,
                            serverIndex: safeServerIdx,
                            episode: ep,
                            resumeSeconds: savedPos,
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Nội Dung Phim',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        movie.description,
                        maxLines: _descriptionExpanded ? null : 4,
                        overflow: _descriptionExpanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13.5,
                          height: 1.55,
                        ),
                      ),
                      if (movie.description.length > 150)
                        TextButton(
                          onPressed: () => setState(
                            () => _descriptionExpanded = !_descriptionExpanded,
                          ),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 30),
                          ),
                          child: Text(
                            _descriptionExpanded ? 'Thu gọn' : 'Xem thêm',
                            style: const TextStyle(
                              color: AppColors.accentRose,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: [
                            _InfoRow(label: 'Thời lượng', value: movie.duration),
                            const Divider(color: AppColors.border, height: 18),
                            _InfoRow(label: 'Đạo diễn', value: movie.director),
                            const Divider(color: AppColors.border, height: 18),
                            _InfoRow(
                              label: 'Diễn viên',
                              value: movie.casts.isNotEmpty
                                  ? movie.casts.take(10).join(', ')
                                  : 'Đang cập nhật',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLoadingOrPreview(Movie? preview) {
    return Stack(
      children: [
        if (preview != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 320,
            child: Opacity(
              opacity: 0.35,
              child: CachedPosterImage(imageUrl: preview.backdropUrl),
            ),
          ),
        SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppColors.accentRose),
                      SizedBox(height: 14),
                      Text(
                        'Đang tải chi tiết phim & nguồn phát...',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildError(Object err) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: AppColors.accentRose,
              ),
              const SizedBox(height: 12),
              Text(
                err.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Quay lại'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: () => ref.invalidate(
                      movieDetailProvider((
                        slug: widget.slug,
                        source: widget.initialMovie?.sourceId,
                      )),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentRose,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaTag extends StatelessWidget {
  const _MetaTag({
    required this.text,
    required this.bg,
    required this.fg,
  });

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 86,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
