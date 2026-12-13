import 'package:flutter_test/flutter_test.dart';
import 'package:downloader_app/core/errors/app_exceptions.dart';
import 'package:downloader_app/models/platform_type.dart';
import 'package:downloader_app/services/extraction/extractor_registry.dart';
import 'package:downloader_app/services/extraction/extractors/direct_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/facebook_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/instagram_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/youtube_extractor.dart';

void main() {
  group('Extractor Registry & Handler Tests (Strict Scope)', () {
    late ExtractorRegistry registry;

    setUp(() {
      registry = ExtractorRegistry();
    });

    test('routes YouTube URL to YouTubeExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://www.youtube.com/watch?v=dQw4w9WgXcQ'));
      expect(extractor, isA<YouTubeExtractor>());
      expect(extractor.platformType, PlatformType.youtube);
    });

    test('routes Instagram URL to InstagramExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://www.instagram.com/reel/C123456789/'));
      expect(extractor, isA<InstagramExtractor>());
      expect(extractor.platformType, PlatformType.instagram);
    });

    test('routes Facebook URL to FacebookExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://www.facebook.com/watch/?v=123456789'));
      expect(extractor, isA<FacebookExtractor>());
      expect(extractor.platformType, PlatformType.facebook);
    });

    test('routes Direct MP4 and MP3 URLs to DirectExtractor', () {
      final mp4 = registry.findExtractor(Uri.parse('https://example.com/assets/sample.mp4'));
      expect(mp4, isA<DirectExtractor>());
      expect(mp4.platformType, PlatformType.direct);

      final mp3 = registry.findExtractor(Uri.parse('https://example.com/music/song.mp3'));
      expect(mp3, isA<DirectExtractor>());
      expect(mp3.platformType, PlatformType.direct);
    });

    test('throws UnsupportedUrlException for unsupported platforms and invalid URLs', () async {
      for (final url in [
        'not_a_valid_url',
        'https://www.tiktok.com/@creator/video/123456789',
        'https://x.com/user/status/123456789',
        'https://www.reddit.com/r/videos/comments/123/funny_video/',
        'https://vimeo.com/76979871',
        'https://www.dailymotion.com/video/x7tgad0',
        'https://www.pinterest.com/pin/123456789/',
        'https://news.ycombinator.com/item?id=12345',
      ]) {
        expect(
          () => registry.extract(url),
          throwsA(isA<UnsupportedUrlException>()),
          reason: url,
        );
      }
    });
  });
}
