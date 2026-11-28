import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/formatters.dart';
import '../core/utils/playback_classifier.dart';
import '../models/episode.dart';
import '../models/movie.dart';
import '../models/watch_history_item.dart';
import '../players/isolated_embed_player.dart';
import '../players/native_hls_player.dart';
import '../providers/app_providers.dart';
import '../widgets/server_episode_sheet.dart';

class WatchScreen extends ConsumerStatefulWidget {
  const WatchScreen({
    super.key,
    required this.slug,
    this.preloadedMovie,
    this.initialSourceId,
    this.initialServerId,
    this.initialEpisodeSlug,
    this.resumePositionSeconds = 0,
  });

  final String slug;
  final Movie? preloadedMovie;
  final String? initialSourceId;
  final String? initialServerId;
  final String? initialEpisodeSlug;
  final int resumePositionSeconds;

  @override
  ConsumerState<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends ConsumerState<WatchScreen> {
  Movie? _movie;
  bool _isLoadingMovie = true;
  String? _loadError;

  int _selectedServerIdx = 0;
  int _selectedEpisodeIdx = 0;
  int _resumeSeconds = 0;
  bool _isFullscreen = false;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _resumeSeconds = widget.resumePositionSeconds;
    if (widget.preloadedMovie != null &&
        widget.preloadedMovie!.servers.isNotEmpty) {
      _applyLoadedMovie(widget.preloadedMovie!);
    } else {
      _fetchMovie();
    }
  }

  Future<void> _fetchMovie() async {
    setState(() {
      _isLoadingMovie = true;
      _loadError = null;
    });
    try {
      final repo = ref.read(movieRepositoryProvider);
      final preferred =
          widget.initialSourceId ?? ref.read(activeSourceProvider);
      final movie = await repo.getMovieDetail(
        widget.slug,
        preferredSource: preferred,
      );
      if (!mounted) return;
      _applyLoadedMovie(movie);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingMovie = false;
        _loadError = e.toString();
      });
    }
  }

  void _applyLoadedMovie(Movie movie) {
    var srvIdx = 0;
    var epIdx = 0;

    if (movie.servers.isNotEmpty) {
      if (widget.initialServerId != null && widget.initialServerId!.isNotEmpty) {
        final matchedSrv = movie.servers.indexWhere(
          (s) => s.serverId == widget.initialServerId,
        );
        if (matchedSrv >= 0) srvIdx = matchedSrv;
      }

      final eps = movie.servers[srvIdx].episodes;
      if (widget.initialEpisodeSlug != null &&
          widget.initialEpisodeSlug!.isNotEmpty &&
          eps.isNotEmpty) {
        epIdx = _findMatchingEpisodeIndex(eps, widget.initialEpisodeSlug!);
      }

      if (_resumeSeconds == 0 && eps.isNotEmpty) {
        _resumeSeconds = ref.read(localStorageProvider).getEpisodePosition(
              movie.slug,
              eps[epIdx].slug,
            );
      }
    }

    setState(() {
      _movie = movie;
      _selectedServerIdx = srvIdx;
      _selectedEpisodeIdx = epIdx;
      _isLoadingMovie = false;
    });

    _recordHistoryEntry(positionSeconds: _resumeSeconds, durationSeconds: 0);
  }

  int _findMatchingEpisodeIndex(
    List<Episode> episodes,
    String targetSlugOrName,
  ) {
    final exactIdx = episodes.indexWhere((e) => e.slug == targetSlugOrName);
    if (exactIdx >= 0) return exactIdx;

    final targetNum = Formatters.extractEpisodeNumber(targetSlugOrName);
    if (targetNum != null) {
      final numIdx = episodes.indexWhere((e) {
        final epNum = Formatters.extractEpisodeNumber(e.slug) ??
            Formatters.extractEpisodeNumber(e.name);
        return epNum == targetNum;
      });
      if (numIdx >= 0) return numIdx;
    }
    return 0;
  }

  void _switchServer(int newServerIdx) {
    final movie = _movie;
    if (movie == null || movie.servers.isEmpty) return;
    final safeSrv = newServerIdx.clamp(0, movie.servers.length - 1);
    if (safeSrv == _selectedServerIdx) return;

    final oldEp = _currentEpisode;
    final nextEps = movie.servers[safeSrv].episodes;
    var nextEpIdx = 0;
    if (oldEp != null && nextEps.isNotEmpty) {
      nextEpIdx = _findMatchingEpisodeIndex(nextEps, oldEp.slug);
      if (nextEpIdx == 0 &&
          _selectedEpisodeIdx < nextEps.length &&
          Formatters.extractEpisodeNumber(oldEp.slug) == null) {
        nextEpIdx = _selectedEpisodeIdx;
      }
    }

    final savedSec = nextEps.isNotEmpty
        ? ref
            .read(localStorageProvider)
            .getEpisodePosition(movie.slug, nextEps[nextEpIdx].slug)
        : 0;

    setState(() {
      _selectedServerIdx = safeSrv;
      _selectedEpisodeIdx = nextEpIdx;
      _resumeSeconds = savedSec;
    });
    _recordHistoryEntry(positionSeconds: savedSec, durationSeconds: 0);
  }

  void _selectEpisode(int epIdx) {
    final server = _currentServer;
    final movie = _movie;
    if (server == null || movie == null || server.episodes.isEmpty) return;

    final safeIdx = epIdx.clamp(0, server.episodes.length - 1);
    final ep = server.episodes[safeIdx];
    final savedSec =
        ref.read(localStorageProvider).getEpisodePosition(movie.slug, ep.slug);

    setState(() {
      _selectedEpisodeIdx = safeIdx;
      _resumeSeconds = savedSec;
    });
    _recordHistoryEntry(positionSeconds: savedSec, durationSeconds: 0);
  }

  ServerGroup? get _currentServer {
    final movie = _movie;
    if (movie == null || movie.servers.isEmpty) return null;
    return movie.servers[_selectedServerIdx.clamp(0, movie.servers.length - 1)];
  }

  Episode? get _currentEpisode {
    final srv = _currentServer;
    if (srv == null || srv.episodes.isEmpty) return null;
    return srv.episodes[_selectedEpisodeIdx.clamp(0, srv.episodes.length - 1)];
  }

  void _recordHistoryEntry({
    required int positionSeconds,
    required int durationSeconds,
  }) {
    final movie = _movie;
    final srv = _currentServer;
    final ep = _currentEpisode;
    if (movie == null || srv == null || ep == null) return;

    final target = PlaybackClassifier.classify(ep, sourceId: srv.sourceId);
    ref.read(watchHistoryProvider.notifier).saveProgress(
          WatchHistoryItem(
            slug: movie.slug,
            title: movie.title,
            originalTitle: movie.originalTitle,
            posterUrl: movie.posterUrl,
            backdropUrl: movie.backdropUrl,
            year: movie.year,
            quality: movie.quality,
            sourceId: srv.sourceId,
            serverId: srv.serverId,
            serverName: srv.fullDisplayName,
            episodeSlug: ep.slug,
            episodeName: ep.name,
            positionSeconds: positionSeconds,
            durationSeconds: durationSeconds,
            isNativeMode: target.isNative,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> _toggleFullscreen() async {
    final next = !_isFullscreen;
    setState(() => _isFullscreen = next);
    if (next) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  Future<void> _openServerSwitcherModal() async {
    final movie = _movie;
    if (movie == null || movie.servers.isEmpty) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chọn Nguồn Phát / Server',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Chuyển đổi trực tiếp giữa Native HLS Player và VSMOV WebView Cô Lập.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: movie.servers.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final srv = movie.servers[idx];
                    final isSelected = idx == _selectedServerIdx;
                    final isNative = srv.prefersNativePlayer;
                    return ListTile(
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _switchServer(idx);
                      },
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.accentRose
                              : AppColors.border,
                        ),
                      ),
                      tileColor: isSelected
                          ? AppColors.accentRose.withValues(alpha: 0.14)
                          : AppColors.surfaceElevated,
                      leading: Icon(
                        isNative ? Icons.bolt_rounded : Icons.language_rounded,
                        color: isNative
                            ? AppColors.accentEmerald
                            : AppColors.accentAmber,
                      ),
                      title: Text(
                        srv.fullDisplayName,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${srv.displayTag} • ${srv.episodes.length} tập',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.accentRose,
                            )
                          : null,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final movie = _movie;
    final server = _currentServer;
    final episode = _currentEpisode;
    final customHeaders = ref.watch(customHeadersProvider).toHeadersMap();

    return PopScope(
      canPop: !_isFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isFullscreen) {
          _toggleFullscreen();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _isLoadingMovie
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppColors.accentRose),
                    SizedBox(height: 14),
                    Text(
                      'Đang chuẩn bị trình phát phim...',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              )
            : _loadError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.accentRose,
                            size: 46,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _loadError!,
                            textAlign: TextAlign.center,
                            style:
                                const TextStyle(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text('Quay lại'),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton(
                                onPressed: _fetchMovie,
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
                  )
                : Column(
                    children: [
                      if (!_isFullscreen)
                        SizedBox(height: MediaQuery.of(context).padding.top),
                      _buildPlayerViewport(
                        movie: movie!,
                        server: server,
                        episode: episode,
                        customHeaders: customHeaders,
                      ),
                      if (!_isFullscreen)
                        Expanded(
                          child: Container(
                            color: AppColors.background,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildEpisodeControlsBar(server, episode),
                                  const SizedBox(height: 14),
                                  Text(
                                    movie.title,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 18.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  if (movie.originalTitle.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      '${movie.originalTitle} (${movie.year}) • ${movie.quality}',
                                      style: const TextStyle(
                                        color: AppColors.accentRose,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  ServerAndEpisodeSelector(
                                    servers: movie.servers,
                                    selectedServerIndex: _selectedServerIdx,
                                    selectedEpisodeSlug: episode?.slug,
                                    onServerSelected: _switchServer,
                                    onEpisodeSelected: (selectedEp) {
                                      if (server == null) return;
                                      final idx = server.episodes.indexWhere(
                                        (e) => e.slug == selectedEp.slug,
                                      );
                                      if (idx >= 0) _selectEpisode(idx);
                                    },
                                  ),
                                  const SizedBox(height: 18),
                                  Text(
                                    movie.description,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildPlayerViewport({
    required Movie movie,
    required ServerGroup? server,
    required Episode? episode,
    required Map<String, String> customHeaders,
  }) {
    final Widget inner;
    if (server == null || episode == null) {
      inner = Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: const Text(
          'Phim chưa có tập phát khả dụng.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    } else {
      final target = PlaybackClassifier.classify(
        episode,
        sourceId: server.sourceId,
        customHeaders: {
          ...server.customHeaders,
          ...customHeaders,
        },
      );

      final hasPrev = _selectedEpisodeIdx > 0;
      final hasNext = _selectedEpisodeIdx < server.episodes.length - 1;

      if (target.mode == PlaybackMode.nativeStream) {
        inner = NativeHlsPlayer(
          key: ValueKey('native_${server.serverId}_${episode.slug}'),
          streamUrl: target.url,
          title: movie.title,
          episodeLabel: episode.name,
          serverLabel: server.fullDisplayName,
          httpHeaders: target.httpHeaders,
          isFullscreen: _isFullscreen,
          onToggleFullscreen: _toggleFullscreen,
          onBack: () => Navigator.of(context).pop(),
          onOpenServerSwitcher: _openServerSwitcherModal,
          initialPositionSeconds: _resumeSeconds,
          hasPreviousEpisode: hasPrev,
          hasNextEpisode: hasNext,
          onPreviousEpisode:
              hasPrev ? () => _selectEpisode(_selectedEpisodeIdx - 1) : null,
          onNextEpisode:
              hasNext ? () => _selectEpisode(_selectedEpisodeIdx + 1) : null,
          onProgressChanged: (pos, dur) {
            _recordHistoryEntry(
              positionSeconds: pos,
              durationSeconds: dur,
            );
          },
        );
      } else if (target.mode == PlaybackMode.isolatedEmbed) {
        inner = IsolatedEmbedPlayer(
          key: ValueKey('embed_${server.serverId}_${episode.slug}'),
          embedUrl: target.url,
          allowedRoots: target.allowedEmbedHosts,
          title: movie.title,
          episodeLabel: episode.name,
          serverLabel: server.fullDisplayName,
          isFullscreen: _isFullscreen,
          onToggleFullscreen: _toggleFullscreen,
          onBack: () => Navigator.of(context).pop(),
          onOpenServerSwitcher: _openServerSwitcherModal,
        );
      } else {
        inner = Container(
          color: Colors.black,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_rounded,
                  color: AppColors.accentRose, size: 36),
              const SizedBox(height: 8),
              const Text(
                'Nguồn phát tập này chưa sẵn sàng.',
                style: TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _openServerSwitcherModal,
                child: const Text('Đổi Server khác'),
              ),
            ],
          ),
        );
      }
    }

    if (_isFullscreen) {
      return Expanded(child: inner);
    }
    return AspectRatio(aspectRatio: 16 / 9, child: inner);
  }

  Widget _buildEpisodeControlsBar(ServerGroup? server, Episode? episode) {
    final total = server?.episodes.length ?? 0;
    final hasPrev = _selectedEpisodeIdx > 0;
    final hasNext = server != null && _selectedEpisodeIdx < total - 1;

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed:
                hasPrev ? () => _selectEpisode(_selectedEpisodeIdx - 1) : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            icon: const Icon(Icons.skip_previous_rounded, size: 18),
            label: const Text('Tập trước', style: TextStyle(fontSize: 12.5)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton.icon(
            onPressed:
                hasNext ? () => _selectEpisode(_selectedEpisodeIdx + 1) : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentRose,
              disabledBackgroundColor: AppColors.surfaceElevated,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              elevation: 0,
            ),
            icon: const Icon(Icons.skip_next_rounded, size: 18),
            label: const Text(
              'Tập tiếp',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}
