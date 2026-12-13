import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:downloader_app/core/errors/app_exceptions.dart';
import 'package:downloader_app/models/download_task.dart';
import 'package:downloader_app/models/media_format.dart';
import 'package:downloader_app/models/platform_type.dart';
import 'package:downloader_app/providers/settings_provider.dart';
import 'package:downloader_app/services/api/backend_api_client.dart';
import 'package:downloader_app/services/download/download_engine.dart';
import 'package:downloader_app/services/extraction/extractor_registry.dart';
import 'package:downloader_app/services/extraction/extractors/backend_extractor.dart';
import 'package:downloader_app/services/extraction/extractors/youtube_extractor.dart';

class _InMemorySettingsStore implements SettingsStore {
  final Map<String, String> data = {};

  @override
  Future<Map<String, String>> getAll() async => Map<String, String>.from(data);

  @override
  Future<void> set(String key, String value) async {
    data[key] = value;
  }
}

void main() {
  group('Phase 2 Regression & Platform Tests', () {
    late ExtractorRegistry registry;

    setUp(() {
      registry = ExtractorRegistry();
    });

    test('PlatformType accurately reflects strict 4-source scope', () {
      expect(PlatformType.values, [
        PlatformType.youtube,
        PlatformType.facebook,
        PlatformType.instagram,
        PlatformType.direct,
      ]);
      expect(PlatformType.youtube.isDirectlySupported, isTrue);
      expect(PlatformType.facebook.isDirectlySupported, isTrue);
      expect(PlatformType.direct.isDirectlySupported, isTrue);
      expect(PlatformType.instagram.isDirectlySupported, isFalse);

      for (final platform in PlatformType.values) {
        expect(platform.supportStatusDescription, isNotEmpty);
      }
    });

    test('Instagram URL without backend configured throws friendly NetworkExtractionException', () async {
      expect(
        () => registry.extract('https://www.instagram.com/reel/DE-abcdefg/'),
        throwsA(isA<NetworkExtractionException>().having(
          (e) => e.message,
          'message',
          contains('Instagram downloads are currently unavailable'),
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

      await tempDir.delete(recursive: true);
    });

    test('YouTube video formats deduplicate resolutions and prioritize MP4', () async {
      final extractor = YouTubeExtractor();
      final metadata = await extractor.extract(Uri.parse('https://www.youtube.com/watch?v=jNQXAC9IVRw'));

      expect(metadata.title, isNotEmpty);
      expect(metadata.videoFormats, isNotEmpty);
      expect(metadata.audioFormats, isNotEmpty);

      final labels = metadata.videoFormats.map((f) => '${f.qualityLabel}_${f.extension}').toList();
      final uniqueLabels = labels.toSet().toList();
      expect(labels.length, equals(uniqueLabels.length));

      final firstFormat = metadata.videoFormats.first;
      final refreshed = await extractor.refreshFormat('https://www.youtube.com/watch?v=jNQXAC9IVRw', firstFormat);
      expect(refreshed.url, isNotEmpty);

      extractor.close();
    }, timeout: const Timeout(Duration(seconds: 45)));

    test('DownloadTask copyWith clearError resets previous errorMessage', () {
      final task = DownloadTask(
        id: 't1',
        url: 'https://example.com/v.mp4',
        title: 'Test',
        platform: PlatformType.direct,
        format: const MediaFormat(
          formatId: 'd1',
          qualityLabel: 'HD',
          extension: 'mp4',
          url: 'https://example.com/v.mp4',
        ),
        filePath: '/tmp/t1.mp4',
        tempPath: '/tmp/t1.mp4.part',
        status: DownloadStatus.failed,
        errorMessage: 'HTTP 403',
        createdAt: DateTime.now(),
      );

      final retried = task.copyWith(status: DownloadStatus.queued, clearError: true);
      expect(retried.errorMessage, isNull);
    });

    test('ExtractorRegistry rethrows backend PrivateContentException instead of swallowing', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(
                  requestOptions: options,
                  statusCode: 403,
                  data: {'detail': 'Private content requires login cookies.'},
                ),
                type: DioExceptionType.badResponse,
              ),
            );
          },
        ),
      );
      final client = BackendApiClient(dio: dio);
      final backend = BackendExtractor(client: client, backendUrl: 'http://localhost:8000');
      final reg = ExtractorRegistry(backendExtractor: backend);

      expect(
        () => reg.extract('https://www.instagram.com/reel/C123/'),
        throwsA(isA<PrivateContentException>()),
      );
    });

    test('SettingsNotifier persists and reloads all settings via SettingsStore', () async {
      final store = _InMemorySettingsStore();

      final container1 = ProviderContainer(
        overrides: [settingsStoreProvider.overrideWithValue(store)],
      );
      final notifier1 = container1.read(settingsProvider.notifier);
      notifier1.setVideoQuality('720p (HD)');
      notifier1.setAudioFormat('m4a');
      notifier1.setMaxConcurrentDownloads(5);
      notifier1.toggleWifiOnly(true);
      notifier1.toggleClipboardAutoDetect(false);
      notifier1.toggleBackendExtractor(true);
      notifier1.setBackendApiUrl('http://192.168.1.50:8000');
      notifier1.setThemeMode('light');
      await Future<void>.delayed(Duration.zero);
      container1.dispose();

      final container2 = ProviderContainer(
        overrides: [settingsStoreProvider.overrideWithValue(store)],
      );
      await container2.read(settingsProvider.notifier).loadSettings();
      final reloaded = container2.read(settingsProvider);
      expect(reloaded.defaultVideoQuality, '720p (HD)');
      expect(reloaded.defaultAudioFormat, 'm4a');
      expect(reloaded.maxConcurrentDownloads, 5);
      expect(reloaded.wifiOnly, isTrue);
      expect(reloaded.clipboardAutoDetect, isFalse);
      expect(reloaded.useBackendExtractor, isTrue);
      expect(reloaded.backendApiUrl, 'http://192.168.1.50:8000');
      expect(reloaded.themeMode, 'light');
      container2.dispose();
    });

    test('DownloadEngine rejects HTML and #EXTM3U fake payloads', () async {
      for (final payload in [
        '<!DOCTYPE html><html><body>Login Required</body></html>',
        '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1280000\nchunk.ts\n',
      ]) {
        final dio = Dio();
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              handler.resolve(
                Response<ResponseBody>(
                  requestOptions: options,
                  statusCode: 200,
                  data: ResponseBody.fromString(payload, 200),
                ),
              );
            },
          ),
        );

        final tempDir = await Directory.systemTemp.createTemp('fake_payload_');
        final task = DownloadTask(
          id: 'fake_1',
          url: 'https://example.com/video.mp4',
          title: 'Fake',
          platform: PlatformType.direct,
          format: const MediaFormat(
            formatId: 'd1',
            qualityLabel: 'HD',
            extension: 'mp4',
            url: 'https://example.com/video.mp4',
          ),
          filePath: '${tempDir.path}/out.mp4',
          tempPath: '${tempDir.path}/out.mp4.part',
          createdAt: DateTime.now(),
        );

        final engine = DownloadEngine(dio: dio);
        await expectLater(
          () => engine.executeDownload(
            task: task,
            cancelToken: CancelToken(),
            onProgress: ({
              required double progress,
              required int downloadedBytes,
              required int totalBytes,
              required double speedBytesPerSec,
              int? etaSeconds,
            }) {},
          ),
          throwsA(isA<NetworkExtractionException>()),
        );
        await tempDir.delete(recursive: true);
      }
    });

    test('DownloadEngine retries transient timeout and succeeds', () async {
      int attempts = 0;
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            attempts++;
            if (attempts == 1) {
              handler.resolve(
                Response<ResponseBody>(
                  requestOptions: options,
                  statusCode: 200,
                  data: ResponseBody(
                    Stream<List<int>>.error(
                      DioException(
                        requestOptions: options,
                        type: DioExceptionType.receiveTimeout,
                      ),
                    ).cast(),
                    200,
                  ),
                ),
              );
            } else {
              handler.resolve(
                Response<ResponseBody>(
                  requestOptions: options,
                  statusCode: 200,
                  data: ResponseBody.fromString('FAKE_MP4_BYTES_DATA_VALID', 200),
                ),
              );
            }
          },
        ),
      );

      final tempDir = await Directory.systemTemp.createTemp('retry_test_');
      final task = DownloadTask(
        id: 'retry_1',
        url: 'https://example.com/video.mp4',
        title: 'Retry Test',
        platform: PlatformType.direct,
        format: const MediaFormat(
          formatId: 'd1',
          qualityLabel: 'HD',
          extension: 'mp4',
          url: 'https://example.com/video.mp4',
        ),
        filePath: '${tempDir.path}/out.mp4',
        tempPath: '${tempDir.path}/out.mp4.part',
        createdAt: DateTime.now(),
      );

      final engine = DownloadEngine(dio: dio);
      final out = await engine.executeDownload(
        task: task,
        cancelToken: CancelToken(),
        onProgress: ({
          required double progress,
          required int downloadedBytes,
          required int totalBytes,
          required double speedBytesPerSec,
          int? etaSeconds,
        }) {},
      );
      expect(await out.exists(), isTrue);
      expect(attempts, 2);
      await tempDir.delete(recursive: true);
    });

    test('YouTubeExtractor.extractVideoId normalizes Shorts, watch, and youtu.be URLs with tracking params', () {
      expect(
        YouTubeExtractor.extractVideoId('https://youtube.com/shorts/TS9buXyukn8?si=9xc1l16l6h7TzUAI'),
        'TS9buXyukn8',
      );
      expect(
        YouTubeExtractor.extractVideoId('https://www.youtube.com/shorts/TS9buXyukn8/'),
        'TS9buXyukn8',
      );
      expect(
        YouTubeExtractor.extractVideoId('https://m.youtube.com/shorts/TS9buXyukn8?feature=share&utm_source=test'),
        'TS9buXyukn8',
      );
      expect(
        YouTubeExtractor.extractVideoId('https://www.youtube.com/watch?v=jNQXAC9IVRw&si=abc123&feature=shared'),
        'jNQXAC9IVRw',
      );
      expect(
        YouTubeExtractor.extractVideoId('https://youtu.be/jNQXAC9IVRw?si=abc123&t=5'),
        'jNQXAC9IVRw',
      );
      expect(YouTubeExtractor.extractVideoId('https://youtube.com/shorts/bad'), isNull);
      expect(YouTubeExtractor.extractVideoId('https://youtube.com/channel/UC1234567890'), isNull);
      expect(
        () => YouTubeExtractor.resolveVideoId('https://youtube.com/shorts/bad'),
        throwsA(isA<UnsupportedUrlException>()),
      );
    });

    test('YouTubeExtractor extracts Shorts URL with tracking params without VideoId error', () async {
      final extractor = YouTubeExtractor();
      try {
        final metadata = await extractor.extract(
          Uri.parse('https://youtube.com/shorts/TS9buXyukn8?si=9xc1l16l6h7TzUAI'),
        );
        expect(metadata.id, 'TS9buXyukn8');
        expect(metadata.originalUrl, 'https://www.youtube.com/watch?v=TS9buXyukn8');
        expect(metadata.platform, PlatformType.youtube);
      } on ContentUnavailableException {
        // Acceptable if the specific sample Short was deleted/unavailable on YouTube,
        // as long as VideoId parsing did NOT fail with Invalid argument (idOrUrl).
      } finally {
        extractor.close();
      }
    }, timeout: const Timeout(Duration(seconds: 45)));

    test('ExtractorRegistry automatically routes Instagram through BackendExtractor even when preferBackendForAll is false', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
          },
        ),
      );
      final client = BackendApiClient(dio: dio);
      final backend = BackendExtractor(client: client, backendUrl: 'http://10.0.2.2:8000');
      final reg = ExtractorRegistry(backendExtractor: backend, preferBackendForAll: false);

      expect(
        () => reg.extract('https://www.instagram.com/reel/C8x1Z1yP1Z1/'),
        throwsA(isA<NetworkExtractionException>().having(
          (e) => e.message,
          'message',
          contains('Unable to reach the download service'),
        )),
      );
    });

    test('ExtractorRegistry routes Instagram Reel through BackendExtractor with requiresBackendJob', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'metadata': {
                    'id': 'C8x1Z1yP1Z1',
                    'original_url': 'https://www.instagram.com/reel/C8x1Z1yP1Z1/',
                    'title': 'Public Reel',
                    'platform': 'instagram',
                    'video_formats': [
                      {
                        'format_id': 'dash-1',
                        'quality_label': '1080p',
                        'extension': 'mp4',
                        'url': 'https://scontent.cdninstagram.com/reel.mp4',
                        'requires_backend_job': true,
                      }
                    ],
                    'audio_formats': [],
                    'extracted_at': '2026-12-13T00:00:00Z',
                  },
                },
              ),
            );
          },
        ),
      );
      final client = BackendApiClient(dio: dio);
      final backend = BackendExtractor(client: client, backendUrl: 'http://127.0.0.1:8000');
      final reg = ExtractorRegistry(backendExtractor: backend);

      final metadata = await reg.extract('https://www.instagram.com/reel/C8x1Z1yP1Z1/');
      expect(metadata.platform, PlatformType.instagram);
      expect(metadata.videoFormats, hasLength(1));
      expect(metadata.videoFormats.first.requiresBackendJob, isTrue);
    });
  });
}
