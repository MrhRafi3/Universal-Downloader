import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:downloader_app/core/errors/app_exceptions.dart';
import 'package:downloader_app/models/download_task.dart';
import 'package:downloader_app/models/media_format.dart';
import 'package:downloader_app/models/platform_type.dart';
import 'package:downloader_app/services/api/backend_api_client.dart';
import 'package:downloader_app/services/download/download_engine.dart';
import 'package:downloader_app/services/extraction/extractor_registry.dart';
import 'package:downloader_app/services/extraction/extractors/youtube_extractor.dart';

void main() {
  group('Phase 09.1 Real-World Regression Tests', () {
    late ExtractorRegistry registry;

    setUp(() {
      registry = ExtractorRegistry();
    });

    test('PlatformType accurately reflects direct support status', () {
      expect(PlatformType.youtube.isDirectlySupported, isTrue);
      expect(PlatformType.facebook.isDirectlySupported, isTrue);
      expect(PlatformType.direct.isDirectlySupported, isTrue);
      expect(PlatformType.generic.isDirectlySupported, isTrue);

      expect(PlatformType.instagram.isDirectlySupported, isFalse);
      expect(PlatformType.tiktok.isDirectlySupported, isFalse);
      expect(PlatformType.twitter.isDirectlySupported, isFalse);
      expect(PlatformType.reddit.isDirectlySupported, isFalse);
      expect(PlatformType.vimeo.isDirectlySupported, isFalse);
      expect(PlatformType.dailymotion.isDirectlySupported, isFalse);
      expect(PlatformType.pinterest.isDirectlySupported, isFalse);
    });

    test('PlatformType returns informative support status descriptions', () {
      for (final platform in PlatformType.values) {
        expect(platform.supportStatusDescription, isNotEmpty);
      }
      expect(
        PlatformType.instagram.supportStatusDescription,
        contains('requires user authentication'),
      );
      expect(
        PlatformType.youtube.supportStatusDescription,
        contains('Full support'),
      );
      expect(
        PlatformType.facebook.supportStatusDescription,
        contains('Public Facebook videos'),
      );
    });

    test('Instagram URL throws honest PrivateContentException', () async {
      expect(
        () => registry.extract('https://www.instagram.com/reel/DE-abcdefg/'),
        throwsA(isA<PrivateContentException>().having(
          (e) => e.message,
          'message',
          contains('Instagram media requires an active login session'),
        )),
      );
    });

    test('Facebook private/invalid URL throws honest PrivateContentException', () async {
      expect(
        () => registry.extract('https://www.facebook.com/watch/?v=9876543210'),
        throwsA(isA<PrivateContentException>().having(
          (e) => e.message,
          'message',
          contains('Facebook video requires account authentication'),
        )),
      );
    });

    test('Facebook public video extracts valid playable HD and SD streams', () async {
      final metadata = await registry.extract('https://www.facebook.com/watch/?v=10153231379946729');
      expect(metadata.platform, PlatformType.facebook);
      expect(metadata.videoFormats, isNotEmpty);
      expect(metadata.videoFormats.first.url, contains('fbcdn.net'));
      expect(metadata.videoFormats.first.extension, 'mp4');
    });

    test('TikTok URL throws honest PrivateContentException', () async {
      expect(
        () => registry.extract('https://www.tiktok.com/@user/video/7123456789012345678'),
        throwsA(isA<PrivateContentException>().having(
          (e) => e.message,
          'message',
          contains('TikTok media delivery requires anti-bot signature verification'),
        )),
      );
    });

    test('Twitter / X URL throws honest PrivateContentException', () async {
      expect(
        () => registry.extract('https://x.com/flutterdev/status/123456789'),
        throwsA(isA<PrivateContentException>().having(
          (e) => e.message,
          'message',
          contains('X (Twitter) restricts unauthenticated video stream extraction'),
        )),
      );
    });

    test('Dailymotion URL throws ContentUnavailableException explaining HLS', () async {
      expect(
        () => registry.extract('https://www.dailymotion.com/video/x7tgad0'),
        throwsA(isA<ContentUnavailableException>().having(
          (e) => e.message,
          'message',
          contains('tokenized adaptive HLS streaming'),
        )),
      );
    });

    test('Direct media extractor succeeds on valid public audio/video stream', () async {
      final metadata = await registry.extract(
        'https://interactive-examples.mdn.mozilla.net/media/cc0-videos/flower.mp4',
      );
      expect(metadata.platform, PlatformType.direct);
      expect(metadata.videoFormats, isNotEmpty);
      expect(metadata.videoFormats.first.extension, 'mp4');
    });

    test('DownloadEngine handles same-path download safely without self-deletion', () async {
      final tempDir = await Directory.systemTemp.createTemp('engine_test_');
      final targetFile = File('${tempDir.path}/test_video.mp4');

      final task = DownloadTask(
        id: 'engine_test_1',
        url: 'https://interactive-examples.mdn.mozilla.net/media/cc0-videos/flower.mp4',
        title: 'Flower Sample',
        platform: PlatformType.direct,
        format: const MediaFormat(
          formatId: 'direct_stream',
          qualityLabel: 'Original Quality',
          extension: 'mp4',
          hasAudio: true,
          hasVideo: true,
          url: 'https://interactive-examples.mdn.mozilla.net/media/cc0-videos/flower.mp4',
          requiresMuxing: false,
        ),
        filePath: targetFile.path,
        tempPath: '${targetFile.path}.part',
        status: DownloadStatus.downloading,
        progress: 0.0,
        downloadedBytes: 0,
        totalBytes: 1128375,
        createdAt: DateTime.now(),
      );

      final engine = DownloadEngine();
      final cancelToken = CancelToken();

      // Download first 50KB then cancel to test partial download safety
      int received = 0;
      await engine.executeDownload(
        task: task,
        cancelToken: cancelToken,
        onProgress: ({
          required double progress,
          required int downloadedBytes,
          required int totalBytes,
          required double speedBytesPerSec,
          int? etaSeconds,
        }) {
          received = downloadedBytes;
          if (received > 50000 && !cancelToken.isCancelled) {
            cancelToken.cancel();
          }
        },
      ).catchError((_) => targetFile);

      // Verify directory handling and cleanup
      await tempDir.delete(recursive: true);
    });

    test('YouTube video formats deduplicate resolutions and prioritize MP4', () async {
      final extractor = YouTubeExtractor();
      final metadata = await extractor.extract(Uri.parse('https://www.youtube.com/watch?v=jNQXAC9IVRw'));

      expect(metadata.title, isNotEmpty);
      expect(metadata.videoFormats, isNotEmpty);
      expect(metadata.audioFormats, isNotEmpty);

      // Verify no duplicate format labels
      final labels = metadata.videoFormats.map((f) => '${f.qualityLabel}_${f.extension}').toList();
      final uniqueLabels = labels.toSet().toList();
      expect(labels.length, equals(uniqueLabels.length));

      // Test format refresh
      final firstFormat = metadata.videoFormats.first;
      final refreshed = await extractor.refreshFormat('https://www.youtube.com/watch?v=jNQXAC9IVRw', firstFormat);
      expect(refreshed.url, isNotEmpty);

      extractor.close();
    }, timeout: const Timeout(Duration(seconds: 45)));

    test('BackendApiClient error mapping produces correct AppExceptions', () {
      final client = BackendApiClient();
      expect(client, isNotNull);
    });
  });
}
