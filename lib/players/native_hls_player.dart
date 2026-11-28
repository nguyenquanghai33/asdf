import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/formatters.dart';

class NativeHlsPlayer extends StatefulWidget {
  const NativeHlsPlayer({
    super.key,
    required this.streamUrl,
    required this.title,
    required this.episodeLabel,
    required this.serverLabel,
    required this.httpHeaders,
    required this.isFullscreen,
    required this.onToggleFullscreen,
    required this.onBack,
    required this.onOpenServerSwitcher,
    required this.onProgressChanged,
    this.initialPositionSeconds = 0,
    this.hasPreviousEpisode = false,
    this.hasNextEpisode = false,
    this.onPreviousEpisode,
    this.onNextEpisode,
  });

  final String streamUrl;
  final String title;
  final String episodeLabel;
  final String serverLabel;
  final Map<String, String> httpHeaders;
  final bool isFullscreen;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onBack;
  final VoidCallback onOpenServerSwitcher;
  final void Function(int positionSeconds, int durationSeconds) onProgressChanged;
  final int initialPositionSeconds;
  final bool hasPreviousEpisode;
  final bool hasNextEpisode;
  final VoidCallback? onPreviousEpisode;
  final VoidCallback? onNextEpisode;

  @override
  State<NativeHlsPlayer> createState() => _NativeHlsPlayerState();
}

class _NativeHlsPlayerState extends State<NativeHlsPlayer> {
  late final Player _player;
  late final VideoController _videoController;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _hideControlsTimer;
  Timer? _seekFeedbackTimer;
  DateTime _lastSavedTime = DateTime.fromMillisecondsSinceEpoch(0);

  bool _controlsVisible = true;
  bool _isLocked = false;
  bool _isPlaying = false;
  bool _isBuffering = true;
  bool _hasCompletedTriggered = false;
  bool _didSeekInitial = false;
  String? _errorMessage;
  String? _seekOverlayText;
  BoxFit _videoFit = BoxFit.contain;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _buffer = Duration.zero;
  double _playbackRate = 1.0;

  double? _draggingSliderSeconds;

  static const List<double> _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    _player = Player(
      configuration: const PlayerConfiguration(
        bufferSize: 32 * 1024 * 1024,
      ),
    );
    _videoController = VideoController(_player);
    _bindStreams();
    _openCurrentMedia();
    _scheduleHideControls();
  }

  void _bindStreams() {
    _subs.addAll([
      _player.stream.playing.listen((playing) {
        if (!mounted) return;
        setState(() => _isPlaying = playing);
        if (!playing) {
          _reportProgress(force: true);
        } else {
          _scheduleHideControls();
        }
      }),
      _player.stream.buffering.listen((buffering) {
        if (!mounted) return;
        setState(() => _isBuffering = buffering);
      }),
      _player.stream.position.listen((pos) {
        if (!mounted) return;
        setState(() => _position = pos);
        _reportProgress();
      }),
      _player.stream.duration.listen((dur) {
        if (!mounted) return;
        setState(() => _duration = dur);
        if (!_didSeekInitial &&
            dur > Duration.zero &&
            widget.initialPositionSeconds > 5 &&
            widget.initialPositionSeconds < dur.inSeconds - 10) {
          _didSeekInitial = true;
          _player.seek(Duration(seconds: widget.initialPositionSeconds));
          _showSeekOverlay(
            'Tiếp tục từ ${Formatters.formatSeconds(widget.initialPositionSeconds)}',
          );
        }
      }),
      _player.stream.buffer.listen((buf) {
        if (!mounted) return;
        setState(() => _buffer = buf);
      }),
      _player.stream.rate.listen((rate) {
        if (!mounted) return;
        setState(() => _playbackRate = rate);
      }),
      _player.stream.completed.listen((completed) {
        if (!mounted || !completed || _hasCompletedTriggered) return;
        _hasCompletedTriggered = true;
        _reportProgress(force: true);
        if (widget.hasNextEpisode && widget.onNextEpisode != null) {
          _showSeekOverlay('Đang chuyển tập tiếp theo...');
          Future.delayed(const Duration(milliseconds: 900), () {
            if (mounted) widget.onNextEpisode?.call();
          });
        }
      }),
      _player.stream.error.listen((err) {
        if (!mounted || err.trim().isEmpty) return;
        setState(() {
          _errorMessage = err;
          _isBuffering = false;
        });
      }),
    ]);
  }

  Future<void> _openCurrentMedia() async {
    _didSeekInitial = false;
    _hasCompletedTriggered = false;
    setState(() {
      _errorMessage = null;
      _isBuffering = true;
      _position = Duration.zero;
      _duration = Duration.zero;
      _buffer = Duration.zero;
    });

    await _player.open(
      Media(
        widget.streamUrl,
        httpHeaders: widget.httpHeaders.isEmpty ? null : widget.httpHeaders,
      ),
      play: true,
    );
  }

  @override
  void didUpdateWidget(covariant NativeHlsPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.streamUrl != widget.streamUrl ||
        oldWidget.httpHeaders.toString() != widget.httpHeaders.toString()) {
      _openCurrentMedia();
    }
  }

  void _reportProgress({bool force = false}) {
    final now = DateTime.now();
    if (!force && now.difference(_lastSavedTime).inSeconds < 5) return;
    if (_position.inSeconds < 2 && !force) return;
    _lastSavedTime = now;
    widget.onProgressChanged(_position.inSeconds, _duration.inSeconds);
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    if (!_controlsVisible) return;
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _isPlaying) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) {
      _scheduleHideControls();
    } else {
      _hideControlsTimer?.cancel();
    }
  }

  void _seekBy(int deltaSeconds) {
    if (_isLocked) return;
    final target = _position.inSeconds + deltaSeconds;
    final maxSec = _duration.inSeconds > 0 ? _duration.inSeconds : target;
    final clamped = target.clamp(0, maxSec);
    _player.seek(Duration(seconds: clamped));
    _showSeekOverlay(deltaSeconds > 0 ? '+${deltaSeconds}s' : '${deltaSeconds}s');
    _scheduleHideControls();
  }

  void _showSeekOverlay(String text) {
    _seekFeedbackTimer?.cancel();
    setState(() => _seekOverlayText = text);
    _seekFeedbackTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _seekOverlayText = null);
    });
  }

  Future<void> _showSpeedPicker() async {
    _hideControlsTimer?.cancel();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Tốc Độ Phát',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: _speedOptions.map((speed) {
                  final active = (_playbackRate - speed).abs() < 0.05;
                  return ChoiceChip(
                    label: Text('${speed}x'),
                    selected: active,
                    selectedColor: AppColors.accentRose,
                    labelStyle: TextStyle(
                      color: active ? Colors.white : AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) {
                      _player.setRate(speed);
                      Navigator.of(ctx).pop();
                    },
                    showCheckmark: false,
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
    _scheduleHideControls();
  }

  @override
  void dispose() {
    _reportProgress(force: true);
    _hideControlsTimer?.cancel();
    _seekFeedbackTimer?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalSec = _duration.inSeconds > 0 ? _duration.inSeconds.toDouble() : 1.0;
    final currentSec =
        (_draggingSliderSeconds ?? _position.inSeconds.toDouble())
            .clamp(0.0, totalSec);
    final bufferedRatio = _duration.inSeconds > 0
        ? (_buffer.inSeconds / _duration.inSeconds).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Video(
            controller: _videoController,
            fit: _videoFit,
            controls: NoVideoControls,
            wakelock: true,
            pauseUponEnteringBackgroundMode: true,
          ),

          // Gesture layer (Tap to toggle controls, double-tap left/right to seek 10s)
          Positioned.fill(
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggleControls,
                    onDoubleTap: _isLocked ? null : () => _seekBy(-10),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggleControls,
                    onDoubleTap: _isLocked ? null : () => _seekBy(10),
                  ),
                ),
              ],
            ),
          ),

          // Buffering spinner
          if (_isBuffering && _errorMessage == null)
            const Center(
              child: CircularProgressIndicator(
                color: AppColors.accentRose,
                strokeWidth: 3,
              ),
            ),

          // Seek feedback pill
          if (_seekOverlayText != null)
            Center(
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text(
                    _seekOverlayText!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),

          // Error overlay
          if (_errorMessage != null)
            Container(
              color: Colors.black.withValues(alpha: 0.85),
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.accentAmber,
                      size: 36,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Không thể phát luồng video này',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _errorMessage!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _openCurrentMedia,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentRose,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: const Text('Thử lại'),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: widget.onOpenServerSwitcher,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.dns_rounded, size: 16),
                          label: const Text('Đổi Server'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          // Locked state unlock button
          if (_isLocked && _controlsVisible)
            Positioned(
              left: 16,
              bottom: 16,
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() => _isLocked = false);
                  _scheduleHideControls();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.78),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                ),
                icon: const Icon(Icons.lock_open_rounded, size: 17),
                label: const Text(
                  'Mở khóa',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),

          // Full player controls overlay
          if (!_isLocked && _controlsVisible && _errorMessage == null)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.76),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.85),
                    ],
                    stops: const [0.0, 0.28, 0.65, 1.0],
                  ),
                ),
                child: SafeArea(
                  bottom: widget.isFullscreen,
                  top: widget.isFullscreen,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // TOP BAR
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: widget.isFullscreen
                                  ? widget.onToggleFullscreen
                                  : widget.onBack,
                              icon: Icon(
                                widget.isFullscreen
                                    ? Icons.keyboard_arrow_down_rounded
                                    : Icons.arrow_back_rounded,
                                color: Colors.white,
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${widget.title} • ${widget.episodeLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const Text(
                                    'Native HLS Player',
                                    style: TextStyle(
                                      color: AppColors.accentEmerald,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton.icon(
                              onPressed: widget.onOpenServerSwitcher,
                              style: TextButton.styleFrom(
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.12),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                minimumSize: Size.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              icon: const Icon(
                                Icons.dns_rounded,
                                size: 14,
                                color: AppColors.accentRose,
                              ),
                              label: Text(
                                widget.serverLabel,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Khóa màn hình',
                              onPressed: () =>
                                  setState(() => _isLocked = true),
                              icon: const Icon(
                                Icons.lock_outline_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // CENTER CONTROLS
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.hasPreviousEpisode)
                            IconButton(
                              onPressed: widget.onPreviousEpisode,
                              iconSize: 28,
                              color: Colors.white,
                              icon: const Icon(Icons.skip_previous_rounded),
                            ),
                          IconButton(
                            onPressed: () => _seekBy(-10),
                            iconSize: 32,
                            color: Colors.white,
                            icon: const Icon(Icons.replay_10_rounded),
                          ),
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: () {
                              _player.playOrPause();
                              _scheduleHideControls();
                            },
                            child: Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: AppColors.accentRose.withValues(alpha: 0.92),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 34,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          IconButton(
                            onPressed: () => _seekBy(10),
                            iconSize: 32,
                            color: Colors.white,
                            icon: const Icon(Icons.forward_10_rounded),
                          ),
                          if (widget.hasNextEpisode)
                            IconButton(
                              onPressed: widget.onNextEpisode,
                              iconSize: 28,
                              color: Colors.white,
                              icon: const Icon(Icons.skip_next_rounded),
                            ),
                        ],
                      ),

                      // BOTTOM SCRUBBER & OPTIONS
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 8, 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(2),
                                    child: LinearProgressIndicator(
                                      value: bufferedRatio,
                                      minHeight: 3,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.2),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white.withValues(alpha: 0.45),
                                      ),
                                    ),
                                  ),
                                ),
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 3,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 6.5,
                                    ),
                                    overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 14,
                                    ),
                                    activeTrackColor: AppColors.accentRose,
                                    inactiveTrackColor: Colors.transparent,
                                    thumbColor: AppColors.accentRose,
                                  ),
                                  child: Slider(
                                    min: 0,
                                    max: totalSec,
                                    value: currentSec,
                                    onChangeStart: (v) {
                                      _hideControlsTimer?.cancel();
                                      setState(
                                        () => _draggingSliderSeconds = v,
                                      );
                                    },
                                    onChanged: (v) {
                                      setState(
                                        () => _draggingSliderSeconds = v,
                                      );
                                    },
                                    onChangeEnd: (v) {
                                      _player.seek(Duration(seconds: v.toInt()));
                                      setState(
                                        () => _draggingSliderSeconds = null,
                                      );
                                      _scheduleHideControls();
                                    },
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Text(
                                  '${Formatters.formatDuration(Duration(seconds: currentSec.toInt()))} / ${Formatters.formatDuration(_duration)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: _showSpeedPicker,
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    minimumSize: Size.zero,
                                  ),
                                  child: Text(
                                    '${_playbackRate}x',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Tỉ lệ khung hình',
                                  onPressed: () {
                                    setState(() {
                                      _videoFit = _videoFit == BoxFit.contain
                                          ? BoxFit.cover
                                          : BoxFit.contain;
                                    });
                                    _showSeekOverlay(
                                      _videoFit == BoxFit.cover
                                          ? 'Lấp đầy màn hình'
                                          : 'Vừa khung hình',
                                    );
                                  },
                                  icon: Icon(
                                    _videoFit == BoxFit.cover
                                        ? Icons.fit_screen_rounded
                                        : Icons.aspect_ratio_rounded,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                ),
                                IconButton(
                                  tooltip: widget.isFullscreen
                                      ? 'Thu nhỏ'
                                      : 'Toàn màn hình',
                                  onPressed: widget.onToggleFullscreen,
                                  icon: Icon(
                                    widget.isFullscreen
                                        ? Icons.fullscreen_exit_rounded
                                        : Icons.fullscreen_rounded,
                                    color: Colors.white,
                                    size: 24,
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
              ),
            ),
        ],
      ),
    );
  }
}
