import 'package:dio/dio.dart';
import '../../core/errors/app_exceptions.dart';
import '../../models/media_format.dart';
import '../../models/media_metadata.dart';
import '../../models/platform_type.dart';

class BackendApiClient {
  final Dio _dio;

  BackendApiClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                sendTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
              ),
            );

  /// Checks if the remote extraction backend is online and operational.
  Future<Map<String, dynamic>?> checkHealth(String baseUrl) async {
    try {
      final sanitizedBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
      final response = await _dio.get(
        '$sanitizedBase/health',
        options: Options(
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
        ),
      );
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Requests the backend to extract structured media metadata using yt-dlp.
  Future<MediaMetadata> extract(String baseUrl, String url) async {
    final sanitizedBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    try {
      final response = await _dio.post(
        '$sanitizedBase/api/v1/extract',
        data: {'url': url},
        options: Options(
          headers: {'Content-Type': 'application/json'},
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );

      final data = response.data as Map<String, dynamic>;
      if (data['success'] != true || data['metadata'] == null) {
        throw const NetworkExtractionException('Backend returned invalid extraction response.');
      }

      final metaJson = data['metadata'] as Map<String, dynamic>;
      return _parseMetadata(metaJson, url);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw const NetworkExtractionException(
          'Unable to reach the download service. Please check your connection and try again.',
        );
      }

      final statusCode = e.response?.statusCode;
      final detail = e.response?.data is Map
          ? (e.response?.data['detail']?.toString() ?? e.message)
          : e.message;

      if (statusCode == 400) {
        throw UnsupportedUrlException(detail ?? 'Invalid or unsupported link.');
      } else if (statusCode == 403) {
        throw const PrivateContentException('This content is private or requires login to access.');
      } else if (statusCode == 404) {
        throw const ContentUnavailableException('This media is unavailable or has been removed.');
      } else if (statusCode == 429) {
        throw const ContentUnavailableException('Too many requests. Please wait a moment and try again.');
      } else if (statusCode == 422) {
        throw ContentUnavailableException(detail ?? 'Could not extract media from this link.');
      } else {
        throw const NetworkExtractionException(
          'Unable to process this link right now. Please try again later.',
        );
      }
    } catch (e) {
      if (e is AppException) rethrow;
      throw const NetworkExtractionException(
        'Unable to reach the download service. Please check your connection and try again.',
      );
    }
  }

  /// Creates a backend download/mux job for streams requiring server-side assembly.
  Future<String> createJob(
    String baseUrl,
    String url, {
    String? formatId,
    bool isAudioOnly = false,
    bool requiresMuxing = false,
  }) async {
    final sanitizedBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    try {
      final response = await _dio.post(
        '$sanitizedBase/api/v1/jobs',
        data: {
          'url': url,
          'format_id': formatId,
          'is_audio_only': isAudioOnly,
          'requires_muxing': requiresMuxing,
        },
        options: Options(sendTimeout: const Duration(seconds: 10)),
      );
      final data = response.data as Map<String, dynamic>;
      return data['job_id'] as String;
    } catch (e) {
      throw NetworkExtractionException('Failed to create backend download job: $e');
    }
  }

  /// Polls status of an active job.
  Future<Map<String, dynamic>> pollJob(String baseUrl, String jobId) async {
    final sanitizedBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    try {
      final response = await _dio.get(
        '$sanitizedBase/api/v1/jobs/$jobId',
        options: Options(sendTimeout: const Duration(seconds: 5)),
      );
      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw NetworkExtractionException('Failed to poll backend job status: $e');
    }
  }

  /// Cancels an active backend job.
  Future<void> cancelJob(String baseUrl, String jobId) async {
    final sanitizedBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    try {
      await _dio.post(
        '$sanitizedBase/api/v1/jobs/$jobId/cancel',
        options: Options(sendTimeout: const Duration(seconds: 5)),
      );
    } catch (_) {}
  }

  MediaMetadata _parseMetadata(Map<String, dynamic> json, String originalUrl) {
    final platformStr = (json['platform'] as String? ?? 'direct').toLowerCase();
    final platform = PlatformType.values.firstWhere(
      (p) => p.name.toLowerCase() == platformStr,
      orElse: () => PlatformType.direct,
    );

    final rawVideoFormats = (json['video_formats'] as List<dynamic>?) ?? [];
    final rawAudioFormats = (json['audio_formats'] as List<dynamic>?) ?? [];

    final videoFormats = rawVideoFormats
        .map((f) => _parseFormat(f as Map<String, dynamic>))
        .toList();
    final audioFormats = rawAudioFormats
        .map((f) => _parseFormat(f as Map<String, dynamic>))
        .toList();

    final durationSec = json['duration_seconds'] as int?;

    return MediaMetadata(
      id: json['id']?.toString() ?? 'media_${DateTime.now().millisecondsSinceEpoch}',
      originalUrl: originalUrl,
      title: json['title'] as String? ?? 'Downloaded Media',
      platform: platform,
      thumbnailUrl: json['thumbnail_url'] as String?,
      author: json['author'] as String?,
      duration: durationSec != null ? Duration(seconds: durationSec) : null,
      videoFormats: videoFormats,
      audioFormats: audioFormats,
      extractedAt: DateTime.now(),
    );
  }

  MediaFormat _parseFormat(Map<String, dynamic> json) {
    final rawHeaders = json['headers'];
    Map<String, String>? parsedHeaders;
    if (rawHeaders is Map) {
      parsedHeaders = rawHeaders.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    }

    return MediaFormat(
      formatId: json['format_id']?.toString() ?? 'default',
      qualityLabel: json['quality_label'] as String? ?? 'Standard',
      extension: json['extension'] as String? ?? 'mp4',
      filesize: json['filesize'] as int?,
      width: json['width'] as int?,
      height: json['height'] as int?,
      bitrate: json['bitrate'] as int?,
      hasAudio: json['has_audio'] as bool? ?? true,
      hasVideo: json['has_video'] as bool? ?? true,
      isAudioOnly: json['is_audio_only'] as bool? ?? false,
      videoCodec: json['video_codec'] as String?,
      audioCodec: json['audio_codec'] as String?,
      url: json['url'] as String? ?? '',
      requiresMuxing: json['requires_muxing'] as bool? ?? false,
      companionAudioUrl: json['companion_audio_url'] as String?,
      headers: parsedHeaders,
      requiresBackendJob: json['requires_backend_job'] as bool? ?? false,
    );
  }
}
