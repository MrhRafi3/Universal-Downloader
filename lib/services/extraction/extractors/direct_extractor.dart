import 'package:dio/dio.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_format.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import '../platform_detector.dart';
import 'base_extractor.dart';

class DirectExtractor implements BaseExtractor {
  final Dio _dio;

  DirectExtractor({Dio? dio}) : _dio = dio ?? Dio();

  @override
  PlatformType get platformType => PlatformType.direct;

  @override
  bool canHandle(Uri uri) {
    return PlatformDetector.isDirectMediaUrl(uri.toString());
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    try {
      final urlStr = uri.toString();
      int? contentLength;
      String? contentType;

      // 1. Probe using HEAD request
      try {
        final headResponse = await _dio.head(
          urlStr,
          options: Options(
            headers: {'User-Agent': 'Mozilla/5.0 (Android; Mobile; rv:120.0)'},
            validateStatus: (status) => status != null && status < 400,
          ),
        );
        final lengthHeader = headResponse.headers.value('content-length');
        if (lengthHeader != null) {
          contentLength = int.tryParse(lengthHeader);
        }
        contentType = headResponse.headers.value('content-type');
      } catch (_) {
        // Fallback: If HEAD is forbidden or unsupported, try GET with range bytes=0-0
        try {
          final getResponse = await _dio.get(
            urlStr,
            options: Options(
              headers: {
                'Range': 'bytes=0-0',
                'User-Agent': 'Mozilla/5.0 (Android; Mobile; rv:120.0)'
              },
              validateStatus: (status) => status != null && (status == 200 || status == 206),
            ),
          );
          final contentRange = getResponse.headers.value('content-range');
          if (contentRange != null && contentRange.contains('/')) {
            final totalPart = contentRange.split('/').last.trim();
            contentLength = int.tryParse(totalPart);
          }
          contentType ??= getResponse.headers.value('content-type');
        } catch (_) {}
      }

      // Determine filename and extension
      final filename = uri.pathSegments.isNotEmpty
          ? Uri.decodeComponent(uri.pathSegments.last)
          : 'media_${DateTime.now().millisecondsSinceEpoch}';
      
      final ext = filename.contains('.')
          ? filename.split('.').last.toLowerCase()
          : (contentType?.contains('audio') == true ? 'mp3' : 'mp4');

      final isAudioOnly = contentType?.startsWith('audio') == true ||
          ['mp3', 'm4a', 'aac', 'wav', 'flac', 'opus'].contains(ext);

      final format = MediaFormat(
        formatId: 'direct_stream',
        qualityLabel: isAudioOnly ? 'Audio Stream' : 'Direct Media',
        extension: ext,
        filesize: contentLength,
        hasAudio: true,
        hasVideo: !isAudioOnly,
        isAudioOnly: isAudioOnly,
        url: urlStr,
        requiresMuxing: false,
      );

      return MediaMetadata(
        id: uri.pathSegments.isNotEmpty ? uri.pathSegments.last : 'direct_media',
        originalUrl: urlStr,
        title: filename,
        platform: PlatformType.direct,
        duration: null,
        videoFormats: isAudioOnly ? [] : [format],
        audioFormats: isAudioOnly ? [format] : [],
        extractedAt: DateTime.now(),
      );
    } catch (e) {
      throw NetworkExtractionException('Failed to probe direct media link: $e');
    }
  }
}
