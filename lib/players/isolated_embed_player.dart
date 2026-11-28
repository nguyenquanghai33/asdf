import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../core/constants/api_config.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/playback_classifier.dart';

/// Isolated Embed Player strictly loading ONLY the episode's embed URL
/// (e.g., VSMOV), blocking popups/new windows (`onCreateWindow` / JS `window.open`)
/// and unauthorized external redirects (`NavigationDelegate.onNavigationRequest`)
/// across both Android WebView and iOS WKWebView.
class IsolatedEmbedPlayer extends StatefulWidget {
  const IsolatedEmbedPlayer({
    super.key,
    required this.embedUrl,
    required this.allowedRoots,
    required this.title,
    required this.episodeLabel,
    required this.serverLabel,
    required this.isFullscreen,
    required this.onToggleFullscreen,
    required this.onBack,
    required this.onOpenServerSwitcher,
  });

  final String embedUrl;
  final Set<String> allowedRoots;
  final String title;
  final String episodeLabel;
  final String serverLabel;
  final bool isFullscreen;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onBack;
  final VoidCallback onOpenServerSwitcher;

  @override
  State<IsolatedEmbedPlayer> createState() => _IsolatedEmbedPlayerState();
}

class _IsolatedEmbedPlayerState extends State<IsolatedEmbedPlayer> {
  late final WebViewController _controller;
  bool _isLoading = true;
  int _progress = 0;
  int _blockedCount = 0;
  bool _overlayVisible = true;
  Widget? _nativeFullscreenWidget;
  VoidCallback? _hideCustomWidgetCallback;

  static const String _antiPopupJs = '''
    (function() {
      try {
        window.open = function() { return null; };
        if (window.HTMLAnchorElement) {
          document.addEventListener('click', function(e) {
            var a = e.target && e.target.closest ? e.target.closest('a') : null;
            if (a && (a.target === '_blank' || a.hasAttribute('download'))) {
              var href = a.getAttribute('href') || '';
              if (href && !href.startsWith('#') && !href.startsWith('javascript:')) {
                e.preventDefault();
                e.stopPropagation();
              }
            }
          }, true);
        }
      } catch (_) {}
    })();
  ''';

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    late final PlatformWebViewControllerCreationParams params;
    if (Platform.isAndroid) {
      params = AndroidWebViewControllerCreationParams();
    } else if (Platform.isIOS) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
        javaScriptCanOpenWindowsAutomatically: false,
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final controller = WebViewController.fromPlatformCreationParams(params);
    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (!mounted) return;
            setState(() {
              _progress = progress;
              if (progress >= 95) _isLoading = false;
            });
          },
          onPageStarted: (url) {
            if (!mounted) return;
            setState(() => _isLoading = true);
            controller.runJavaScript(_antiPopupJs);
          },
          onPageFinished: (url) {
            if (!mounted) return;
            setState(() => _isLoading = false);
            controller.runJavaScript(_antiPopupJs);
          },
          onNavigationRequest: (NavigationRequest request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null) {
              _recordBlockedNavigation();
              return NavigationDecision.prevent;
            }
            final allowed = PlaybackClassifier.isNavigationAllowed(
              uri,
              widget.allowedRoots,
            );
            if (!allowed) {
              _recordBlockedNavigation();
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );

    if (controller.platform is AndroidWebViewController) {
      final android = controller.platform as AndroidWebViewController;
      android.setMediaPlaybackRequiresUserGesture(false);
      android.setMixedContentMode(MixedContentMode.compatibilityMode);
      android.setOnPlatformPermissionRequest((request) => request.deny());
      android.setCustomWidgetCallbacks(
        onShowCustomWidget: (customWidget, onHidden) {
          if (!mounted) {
            onHidden();
            return;
          }
          setState(() {
            _nativeFullscreenWidget = customWidget;
            _hideCustomWidgetCallback = onHidden;
          });
          if (!widget.isFullscreen) {
            widget.onToggleFullscreen();
          }
        },
        onHideCustomWidget: () {
          if (!mounted) return;
          setState(() {
            _nativeFullscreenWidget = null;
            _hideCustomWidgetCallback = null;
          });
          if (widget.isFullscreen) {
            widget.onToggleFullscreen();
          }
        },
      );
    } else if (controller.platform is WebKitWebViewController) {
      final webkit = controller.platform as WebKitWebViewController;
      webkit.setAllowsBackForwardNavigationGestures(false);
      webkit.setAllowsLinkPreview(false);
      webkit.setOnPlatformPermissionRequest((request) => request.deny());
    }

    _controller = controller;
    _loadCurrentEmbed();
  }

  void _recordBlockedNavigation() {
    if (!mounted) return;
    setState(() => _blockedCount++);
  }

  void _loadCurrentEmbed() {
    setState(() {
      _isLoading = true;
      _progress = 0;
    });
    _controller.loadRequest(
      Uri.parse(widget.embedUrl),
      headers: const {
        'Referer': ApiConfig.defaultReferer,
        'User-Agent': ApiConfig.defaultUserAgent,
      },
    );
  }

  @override
  void didUpdateWidget(covariant IsolatedEmbedPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.embedUrl != widget.embedUrl) {
      _loadCurrentEmbed();
    }
  }

  Future<void> _teardownWebView() async {
    try {
      _hideCustomWidgetCallback?.call();
      await _controller.runJavaScript(
        "document.querySelectorAll('video,audio').forEach(function(m){try{m.pause();m.muted=true;m.src='';m.load();}catch(_){}});",
      );
      await _controller.loadRequest(Uri.parse('about:blank'));
      await _controller.clearCache();
      await _controller.clearLocalStorage();
    } catch (_) {}
  }

  @override
  void dispose() {
    _teardownWebView();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_nativeFullscreenWidget != null) {
      return Container(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _nativeFullscreenWidget!,
            Positioned(
              top: 12,
              right: 12,
              child: SafeArea(
                child: IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.65),
                  ),
                  onPressed: () {
                    _hideCustomWidgetCallback?.call();
                    setState(() {
                      _nativeFullscreenWidget = null;
                      _hideCustomWidgetCallback = null;
                    });
                    if (widget.isFullscreen) {
                      widget.onToggleFullscreen();
                    }
                  },
                  icon: const Icon(
                    Icons.fullscreen_exit_rounded,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      color: Colors.black,
      child: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                value: _progress > 0 ? _progress / 100 : null,
                minHeight: 2.5,
                backgroundColor: Colors.black,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.accentAmber,
                ),
              ),
            ),
          if (_overlayVisible)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.82),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  top: widget.isFullscreen,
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
                          size: 20,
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
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              _blockedCount > 0
                                  ? 'Embed Cô Lập • Đã chặn $_blockedCount quảng cáo/redirect'
                                  : 'Embed Cô Lập (Chặn Pop-up & Redirect)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.accentAmber,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: widget.onOpenServerSwitcher,
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(
                          Icons.dns_rounded,
                          size: 13,
                          color: AppColors.accentAmber,
                        ),
                        label: Text(
                          widget.serverLabel,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tải lại player',
                        onPressed: _loadCurrentEmbed,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                      IconButton(
                        tooltip: widget.isFullscreen
                            ? 'Thu nhỏ'
                            : 'Xoay ngang toàn màn hình',
                        onPressed: widget.onToggleFullscreen,
                        icon: Icon(
                          widget.isFullscreen
                              ? Icons.fullscreen_exit_rounded
                              : Icons.fullscreen_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Ẩn thanh công cụ',
                        onPressed: () =>
                            setState(() => _overlayVisible = false),
                        icon: const Icon(
                          Icons.visibility_off_outlined,
                          color: Colors.white70,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.55),
                      ),
                      onPressed: () => setState(() => _overlayVisible = true),
                      icon: const Icon(
                        Icons.tune_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.55),
                      ),
                      onPressed: widget.onToggleFullscreen,
                      icon: Icon(
                        widget.isFullscreen
                            ? Icons.fullscreen_exit_rounded
                            : Icons.fullscreen_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
