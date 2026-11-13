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

  group('PlatformDetector Platform Recognition', () {
    test('detects YouTube urls', () {
      expect(PlatformDetector.detectPlatform('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), PlatformType.youtube);
      expect(PlatformDetector.detectPlatform('https://youtu.be/dQw4w9WgXcQ'), PlatformType.youtube);
      expect(PlatformDetector.detectPlatform('https://youtube.com/shorts/abcdefgh'), PlatformType.youtube);
    });

    test('detects Instagram urls', () {
      expect(PlatformDetector.detectPlatform('https://www.instagram.com/reel/C34xyz/'), PlatformType.instagram);
      expect(PlatformDetector.detectPlatform('https://instagram.com/p/B123/'), PlatformType.instagram);
    });

    test('detects TikTok urls', () {
      expect(PlatformDetector.detectPlatform('https://www.tiktok.com/@creator/video/1234567890'), PlatformType.tiktok);
      expect(PlatformDetector.detectPlatform('https://vm.tiktok.com/ZM8ABC/'), PlatformType.tiktok);
    });

    test('detects X / Twitter urls', () {
      expect(PlatformDetector.detectPlatform('https://twitter.com/user/status/12345'), PlatformType.twitter);
      expect(PlatformDetector.detectPlatform('https://x.com/user/status/67890'), PlatformType.twitter);
    });

    test('detects Reddit urls', () {
      expect(PlatformDetector.detectPlatform('https://www.reddit.com/r/videos/comments/xyz123/awesome_video/'), PlatformType.reddit);
      expect(PlatformDetector.detectPlatform('https://v.redd.it/abc123xyz'), PlatformType.reddit);
    });

    test('detects Vimeo urls', () {
      expect(PlatformDetector.detectPlatform('https://vimeo.com/123456789'), PlatformType.vimeo);
    });

    test('detects Dailymotion urls', () {
      expect(PlatformDetector.detectPlatform('https://www.dailymotion.com/video/x8abcdef'), PlatformType.dailymotion);
      expect(PlatformDetector.detectPlatform('https://dai.ly/x8abcdef'), PlatformType.dailymotion);
    });

    test('detects Pinterest urls', () {
      expect(PlatformDetector.detectPlatform('https://www.pinterest.com/pin/123456789/'), PlatformType.pinterest);
      expect(PlatformDetector.detectPlatform('https://pin.it/abc1234'), PlatformType.pinterest);
    });

    test('detects Direct media urls', () {
      expect(PlatformDetector.detectPlatform('https://cdn.example.org/videos/sample.mp4'), PlatformType.direct);
      expect(PlatformDetector.detectPlatform('https://files.test.net/audio/song.mp3'), PlatformType.direct);
    });

    test('falls back to Generic for unknown websites', () {
      expect(PlatformDetector.detectPlatform('https://example.com/article/read-me'), PlatformType.generic);
    });
  });
}
