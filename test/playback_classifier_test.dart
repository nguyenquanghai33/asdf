import 'package:azuraphim/core/utils/playback_classifier.dart';
import 'package:azuraphim/models/episode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlaybackClassifier (Hybrid Mode 2)', () {
    test('classifies KKPhim episode with link_m3u8 as nativeStream with headers', () {
      const ep = Episode(
        name: 'Tập 01',
        slug: 'tap-01',
        linkEmbed: 'https://player.phimapi.com/player/?url=https://a.kvp726.com/index.m3u8',
        linkM3u8: 'https://a.kvp726.com/20261127/w5oXEXXV/index.m3u8',
      );

      final target = PlaybackClassifier.classify(
        ep,
        sourceId: 'kkphim',
        customHeaders: const {'Referer': 'https://phimapi.com/'},
      );

      expect(target.mode, PlaybackMode.nativeStream);
      expect(target.url, 'https://a.kvp726.com/20261127/w5oXEXXV/index.m3u8');
      expect(target.httpHeaders['User-Agent'], isNotEmpty);
      expect(target.httpHeaders['Referer'], 'https://phimapi.com/');
    });

    test('extracts nested m3u8 from player wrapper when link_m3u8 is empty', () {
      const ep = Episode(
        name: 'Tập 02',
        slug: 'tap-02',
        linkEmbed: 'https://player.phimapi.com/player/?url=https://cdn.example.com/v1/stream.m3u8',
        linkM3u8: '',
      );

      final target = PlaybackClassifier.classify(ep, sourceId: 'kkphim');
      expect(target.mode, PlaybackMode.nativeStream);
      expect(target.url, 'https://cdn.example.com/v1/stream.m3u8');
    });

    test('classifies direct .mp4 embed url as nativeStream', () {
      const ep = Episode(
        name: 'Full',
        slug: 'full',
        linkEmbed: 'https://cdn.example.com/movie.mp4?token=abc',
      );

      final target = PlaybackClassifier.classify(ep);
      expect(target.mode, PlaybackMode.nativeStream);
      expect(target.url, 'https://cdn.example.com/movie.mp4?token=abc');
    });

    test('classifies VSMOV embed episode as isolatedEmbed with allowed roots', () {
      const ep = Episode(
        name: 'Tập 1',
        slug: 'tap-1',
        linkEmbed: 'https://v4.streamvsmov.com/video/5c2b0c42-2f22-4267-89ee-9174f6937d40',
        linkM3u8: '',
      );

      final target = PlaybackClassifier.classify(ep, sourceId: 'vsmov');
      expect(target.mode, PlaybackMode.isolatedEmbed);
      expect(target.url, ep.linkEmbed);
      expect(target.allowedEmbedHosts, contains('streamvsmov.com'));
      expect(target.allowedEmbedHosts, contains('vsmov.com'));

      expect(
        PlaybackClassifier.isNavigationAllowed(
          Uri.parse('https://v8.streamvsmov.com/video/abc'),
          target.allowedEmbedHosts,
        ),
        isTrue,
      );
      expect(
        PlaybackClassifier.isNavigationAllowed(
          Uri.parse('about:blank'),
          target.allowedEmbedHosts,
        ),
        isTrue,
      );
      expect(
        PlaybackClassifier.isNavigationAllowed(
          Uri.parse('https://ads.eviltracker.xyz/popup'),
          target.allowedEmbedHosts,
        ),
        isFalse,
      );
      expect(
        PlaybackClassifier.isNavigationAllowed(
          Uri.parse('intent://open/#Intent;scheme=https;end'),
          target.allowedEmbedHosts,
        ),
        isFalse,
      );
    });
  });
}
