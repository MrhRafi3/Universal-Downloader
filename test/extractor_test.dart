import 'package:flutter_test/flutter_test.dart';
import 'package:downloader_app/core/errors/app_exceptions.dart';
import 'package:downloader_app/models/platform_type.dart';
import 'package:downloader_app/services/extraction/extractor_registry.dart';
import 'package:downloader_app/services/extraction/extractors/direct_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/generic_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/reddit_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/vimeo_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/youtube_extractor.dart';

void main() {
  group('Extractor Registry & Handler Tests', () {
    late ExtractorRegistry registry;

    setUp(() {
      registry = ExtractorRegistry();
    });

    test('routes YouTube URL to YouTubeExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://www.youtube.com/watch?v=dQw4w9WgXcQ'));
      expect(extractor, isA<YouTubeExtractor>());
      expect(extractor.platformType, PlatformType.youtube);
    });

    test('routes Reddit URL to RedditExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://www.reddit.com/r/videos/comments/123/funny_video/'));
      expect(extractor, isA<RedditExtractor>());
      expect(extractor.platformType, PlatformType.reddit);
    });

    test('routes Vimeo URL to VimeoExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://vimeo.com/76979871'));
      expect(extractor, isA<VimeoExtractor>());
      expect(extractor.platformType, PlatformType.vimeo);
    });

    test('routes Direct MP4 URL to DirectExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://example.com/assets/sample.mp4'));
      expect(extractor, isA<DirectExtractor>());
      expect(extractor.platformType, PlatformType.direct);
    });

    test('routes Direct MP3 URL to DirectExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://example.com/music/song.mp3'));
      expect(extractor, isA<DirectExtractor>());
      expect(extractor.platformType, PlatformType.direct);
    });

    test('falls back to GenericExtractor for general web pages', () {
      final extractor = registry.findExtractor(Uri.parse('https://news.ycombinator.com/item?id=12345'));
      expect(extractor, isA<GenericExtractor>());
      expect(extractor.platformType, PlatformType.generic);
    });

    test('throws UnsupportedUrlException on invalid URL strings', () async {
      expect(
        () => registry.extract('not_a_valid_url'),
        throwsA(isA<UnsupportedUrlException>()),
      );
    });
  });
}
