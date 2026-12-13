import 'package:flutter_test/flutter_test.dart';
import 'package:downloader_app/models/platform_type.dart';
import 'package:downloader_app/services/extraction/platform_detector.dart';

void main() {
  group('PlatformDetector URL Validation', () {
    test('validates http and https urls', () {
      expect(PlatformDetector.isValidUrl('https://youtube.com/watch?v=dQw4w9WgXcQ'), isTrue);
      expect(PlatformDetector.isValidUrl('http://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4'), isTrue);
      expect(PlatformDetector.isValidUrl('not_a_url'), isFalse);
      expect(PlatformDetector.isValidUrl('ftp://example.com/file.mp4'), isFalse);
      expect(PlatformDetector.isValidUrl(''), isFalse);
    });

    test('detects direct media files', () {
      expect(PlatformDetector.isDirectMediaUrl('https://example.com/video.mp4'), isTrue);
      expect(PlatformDetector.isDirectMediaUrl('https://example.com/audio.mp3?query=1'), isTrue);
      expect(PlatformDetector.isDirectMediaUrl('https://example.com/track.m4a'), isTrue);
      expect(PlatformDetector.isDirectMediaUrl('https://example.com/movie.mkv'), isTrue);
      expect(PlatformDetector.isDirectMediaUrl('https://youtube.com/watch?v=123'), isFalse);
    });
  });

  group('PlatformDetector Platform Recognition (Strict Scope)', () {
    test('detects YouTube urls', () {
      expect(PlatformDetector.detectPlatform('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), PlatformType.youtube);
      expect(PlatformDetector.detectPlatform('https://youtu.be/dQw4w9WgXcQ'), PlatformType.youtube);
      expect(PlatformDetector.detectPlatform('https://youtube.com/shorts/abcdefgh'), PlatformType.youtube);
    });

    test('detects Facebook urls', () {
      expect(PlatformDetector.detectPlatform('https://www.facebook.com/watch/?v=123456'), PlatformType.facebook);
      expect(PlatformDetector.detectPlatform('https://fb.watch/abc123/'), PlatformType.facebook);
      expect(PlatformDetector.detectPlatform('https://m.facebook.com/reel/123456'), PlatformType.facebook);
    });

    test('detects Instagram urls', () {
      expect(PlatformDetector.detectPlatform('https://www.instagram.com/reel/C34xyz/'), PlatformType.instagram);
      expect(PlatformDetector.detectPlatform('https://instagram.com/p/B123/'), PlatformType.instagram);
    });

    test('detects Direct media urls', () {
      expect(PlatformDetector.detectPlatform('https://cdn.example.org/videos/sample.mp4'), PlatformType.direct);
      expect(PlatformDetector.detectPlatform('https://files.test.net/audio/song.mp3'), PlatformType.direct);
    });

    test('rejects unsupported social platforms and generic web pages', () {
      final unsupported = [
        'https://www.tiktok.com/@creator/video/1234567890',
        'https://x.com/user/status/67890',
        'https://twitter.com/user/status/12345',
        'https://www.reddit.com/r/videos/comments/xyz123/awesome_video/',
        'https://vimeo.com/123456789',
        'https://www.dailymotion.com/video/x8abcdef',
        'https://www.pinterest.com/pin/123456789/',
        'https://example.com/article/read-me',
      ];
      for (final url in unsupported) {
        expect(PlatformDetector.detectPlatform(url), isNull, reason: url);
        expect(PlatformDetector.isSupportedUrl(url), isFalse, reason: url);
      }
    });
  });
}
