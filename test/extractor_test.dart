import 'package:flutter_test/flutter_test.dart';
import 'package:downloader_app/core/errors/app_exceptions.dart';
import 'package:downloader_app/models/platform_type.dart';
import 'package:downloader_app/services/extraction/extractor_registry.dart';
import 'package:downloader_app/services/extraction/extractors/dailymotion_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/direct_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/facebook_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/generic_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/instagram_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/pinterest_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/reddit_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/tiktok_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/twitter_extractor.dart';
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

    test('routes TikTok URL to TikTokExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://www.tiktok.com/@creator/video/123456789'));
      expect(extractor, isA<TikTokExtractor>());
      expect(extractor.platformType, PlatformType.tiktok);
    });

    test('routes Twitter / X URL to TwitterExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://x.com/user/status/123456789'));
      expect(extractor, isA<TwitterExtractor>());
      expect(extractor.platformType, PlatformType.twitter);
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

    test('routes Dailymotion URL to DailymotionExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://www.dailymotion.com/video/x7tgad0'));
      expect(extractor, isA<DailymotionExtractor>());
      expect(extractor.platformType, PlatformType.dailymotion);
    });

    test('routes Pinterest URL to PinterestExtractor', () {
      final extractor = registry.findExtractor(Uri.parse('https://www.pinterest.com/pin/123456789/'));
      expect(extractor, isA<PinterestExtractor>());
      expect(extractor.platformType, PlatformType.pinterest);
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

    test('TwitterExtractor throws honest PrivateContentException', () async {
      final extractor = TwitterExtractor();
      expect(
        () => extractor.extract(Uri.parse('https://x.com/test/status/123')),
        throwsA(isA<PrivateContentException>()),
      );
    });
  });
}
