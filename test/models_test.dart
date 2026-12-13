import 'package:flutter_test/flutter_test.dart';
import 'package:downloader_app/models/platform_type.dart';
import 'package:downloader_app/models/media_format.dart';
import 'package:downloader_app/models/media_metadata.dart';
import 'package:downloader_app/models/download_task.dart';

void main() {
  group('PlatformType Tests', () {
    test('all platforms have display names and icons', () {
      for (final platform in PlatformType.values) {
        expect(platform.displayName, isNotEmpty);
        expect(platform.icon, isNotNull);
        expect(platform.brandColor, isNotNull);
      }
    });

    test('specific platform display names', () {
      expect(PlatformType.values.length, 4);
      expect(PlatformType.youtube.displayName, 'YouTube');
      expect(PlatformType.facebook.displayName, 'Facebook');
      expect(PlatformType.instagram.displayName, 'Instagram');
      expect(PlatformType.direct.displayName, 'Direct Media');
    });
  });

  group('MediaFormat Tests', () {
    test('formattedSize calculates MB and GB properly', () {
      const formatMb = MediaFormat(
        formatId: '720p',
        qualityLabel: '720p',
        extension: 'mp4',
        filesize: 50 * 1024 * 1024,
        url: 'https://example.com/video.mp4',
      );
      expect(formatMb.formattedSize, '50.0 MB');

      const formatGb = MediaFormat(
        formatId: '1080p',
        qualityLabel: '1080p',
        extension: 'mp4',
        filesize: 2 * 1024 * 1024 * 1024,
        url: 'https://example.com/video.mp4',
      );
      expect(formatGb.formattedSize, '2.00 GB');

      const formatUnknown = MediaFormat(
        formatId: 'direct',
        qualityLabel: 'Original',
        extension: 'mp4',
        url: 'https://example.com/video.mp4',
      );
      expect(formatUnknown.formattedSize, 'Size unknown');
    });

    test('toJson and fromJson roundtrip preserves values', () {
      const original = MediaFormat(
        formatId: '1080p_60',
        qualityLabel: '1080p 60fps',
        extension: 'mp4',
        filesize: 125000000,
        width: 1920,
        height: 1080,
        bitrate: 4500000,
        hasAudio: false,
        hasVideo: true,
        requiresMuxing: true,
        companionAudioUrl: 'https://example.com/audio.m4a',
        url: 'https://example.com/video.mp4',
      );

      final json = original.toJson();
      final reconstructed = MediaFormat.fromJson(json);

      expect(reconstructed.formatId, original.formatId);
      expect(reconstructed.qualityLabel, original.qualityLabel);
      expect(reconstructed.extension, original.extension);
      expect(reconstructed.filesize, original.filesize);
      expect(reconstructed.requiresMuxing, isTrue);
      expect(reconstructed.companionAudioUrl, original.companionAudioUrl);
    });

    test('toJson and fromJson roundtrip preserves headers and requiresBackendJob', () {
      const original = MediaFormat(
        formatId: 'hls_720',
        qualityLabel: '720p',
        extension: 'mp4',
        url: 'https://cdn.example.com/playlist.m3u8',
        headers: {'Referer': 'https://www.facebook.com/'},
        requiresBackendJob: true,
        companionAudioExtension: 'm4a',
      );

      final reconstructed = MediaFormat.fromJson(original.toJson());
      expect(reconstructed.headers, {'Referer': 'https://www.facebook.com/'});
      expect(reconstructed.requiresBackendJob, isTrue);
      expect(reconstructed.companionAudioExtension, 'm4a');
    });
  });

  group('MediaMetadata Tests', () {
    test('formattedDuration handles minutes and hours', () {
      final metaMinutes = MediaMetadata(
        id: '1',
        originalUrl: 'https://youtube.com/watch?v=123',
        title: 'Short Video',
        platform: PlatformType.youtube,
        duration: const Duration(minutes: 5, seconds: 32),
        videoFormats: [],
        audioFormats: [],
        extractedAt: DateTime.now(),
      );
      expect(metaMinutes.formattedDuration, '05:32');

      final metaHours = MediaMetadata(
        id: '2',
        originalUrl: 'https://youtube.com/watch?v=456',
        title: 'Long Video',
        platform: PlatformType.youtube,
        duration: const Duration(hours: 1, minutes: 23, seconds: 45),
        videoFormats: [],
        audioFormats: [],
        extractedAt: DateTime.now(),
      );
      expect(metaHours.formattedDuration, '1:23:45');
    });
  });

  group('DownloadTask Tests', () {
    test('formats speed, size progress, and ETA correctly', () {
      final task = DownloadTask(
        id: 'task_1',
        url: 'https://example.com/video.mp4',
        title: 'Test Video',
        platform: PlatformType.direct,
        format: const MediaFormat(
          formatId: 'direct',
          qualityLabel: 'Original',
          extension: 'mp4',
          url: 'https://example.com/video.mp4',
        ),
        filePath: '/tmp/test.mp4',
        tempPath: '/tmp/test.mp4.tmp',
        status: DownloadStatus.downloading,
        progress: 0.5,
        downloadedBytes: 50 * 1024 * 1024,
        totalBytes: 100 * 1024 * 1024,
        speedBytesPerSec: 2.5 * 1024 * 1024,
        etaSeconds: 20,
        createdAt: DateTime.now(),
      );

      expect(task.formattedSpeed, '2.5 MB/s');
      expect(task.formattedProgress, '50.0%');
      expect(task.formattedSizeProgress, '50.0 / 100.0 MB');
      expect(task.formattedEta, '20 sec left');
      expect(task.status.isActive, isTrue);
      expect(task.status.isDone, isFalse);
    });
  });
}
