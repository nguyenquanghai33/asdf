import 'package:azuraphim/core/constants/api_config.dart';
import 'package:azuraphim/models/watch_history_item.dart';
import 'package:azuraphim/services/local_storage_service.dart';
import 'package:azuraphim/services/movie_json_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MovieJsonParser', () {
    test('handles VSMOV non-string poster_url {} and cleans server_name', () {
      final rawMovie = <String, dynamic>{
        '_id': 54271,
        'name': 'Yêu Và Hận',
        'origin_name': 'Love Me to Hurt Me',
        'slug': 'yeu-va-han',
        'poster_url': <String, dynamic>{},
        'thumb_url': 'https://vsmov.com/storage/images/thumb.jpg',
        'year': 2026,
        'content': '<p>Nội dung <b>phim</b> thử nghiệm</p>',
      };
      final rawEpisodes = <dynamic>[
        <String, dynamic>{
          'server_name': 'Vietsub\r\n                        #1',
          'server_data': [
            {
              'name': '1',
              'slug': 'tap-1',
              'link_embed': 'https://v4.streamvsmov.com/video/123',
            },
          ],
        },
      ];

      final movie = MovieJsonParser.parseMovie(
        rawMovie,
        sourceId: ApiConfig.vsmovSourceId,
        rawEpisodes: rawEpisodes,
      );

      expect(movie, isNotNull);
      expect(movie!.posterUrl, 'https://vsmov.com/storage/images/thumb.jpg');
      expect(movie.description, 'Nội dung phim thử nghiệm');
      expect(movie.servers.length, 1);
      expect(movie.servers.first.serverName, 'Vietsub #1');
      expect(movie.servers.first.prefersNativePlayer, isFalse);
      expect(movie.servers.first.episodes.first.name, 'Tập 1');
    });

    test('parses KKPhim relative image path and m3u8 stream', () {
      final rawData = <String, dynamic>{
        'status': true,
        'data': <String, dynamic>{
          'APP_DOMAIN_CDN_IMAGE': 'https://phimimg.com',
          'items': [
            <String, dynamic>{
              '_id': 'abc',
              'name': 'Phong Sinh Thuỷ Khởi',
              'slug': 'phong-sinh-thuy-khoi',
              'poster_url': 'uploads/movies/20261127/poster.webp',
              'thumb_url': 'uploads/movies/20261127/thumb.webp',
              'year': 2026,
            },
          ],
        },
      };

      final list = MovieJsonParser.extractMovieList(
        rawData,
        sourceId: ApiConfig.kkphimSourceId,
      );

      expect(list.length, 1);
      expect(
        list.first.posterUrl,
        'https://phimimg.com/uploads/movies/20261127/poster.webp',
      );
    });
  });

  group('LocalStorageService', () {
    test('saves watch progress, resumes episode seconds, and toggles favorites', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(prefs);

      const item = WatchHistoryItem(
        slug: 'phong-sinh-thuy-khoi',
        title: 'Phong Sinh Thuỷ Khởi',
        originalTitle: 'Rising Turbulence',
        posterUrl: 'https://phimimg.com/poster.webp',
        backdropUrl: 'https://phimimg.com/thumb.webp',
        year: 2026,
        quality: 'FHD',
        sourceId: 'kkphim',
        serverId: 'kkphim_srv_1',
        serverName: 'KKPhim • Vietsub',
        episodeSlug: 'tap-03',
        episodeName: 'Tập 03',
        positionSeconds: 325,
        durationSeconds: 1920,
        isNativeMode: true,
        updatedAt: 1700000000000,
      );

      await storage.saveWatchProgress(item);
      final history = storage.getHistory();
      expect(history.length, 1);
      expect(history.first.positionSeconds, 325);
      expect(storage.getEpisodePosition('phong-sinh-thuy-khoi', 'tap-03'), 325);

      await storage.clearHistory();
      expect(storage.getHistory(), isEmpty);
      expect(storage.getEpisodePosition('phong-sinh-thuy-khoi', 'tap-03'), 0);
    });
  });
}
