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

      String? contentLengthHeader;
      String? contentDisposition;

      // 1. Probe using HEAD request
      try {
        final headResponse = await _dio.head(
          urlStr,
          options: Options(
            headers: {'User-Agent': 'Mozilla/5.0 (Android; Mobile; rv:120.0)'},
            sendTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 10),
            validateStatus: (status) => status != null && status < 400,
          ),
        );
        contentLengthHeader = headResponse.headers.value('content-length');
        if (contentLengthHeader != null) {
          contentLength = int.tryParse(contentLengthHeader);
        }
        contentType = headResponse.headers.value('content-type');
        contentDisposition = headResponse.headers.value('content-disposition');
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
              sendTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
              validateStatus: (status) => status != null && (status == 200 || status == 206),
            ),
          );
          final contentRange = getResponse.headers.value('content-range');
          if (contentRange != null && contentRange.contains('/')) {
            final totalPart = contentRange.split('/').last.trim();
            contentLength = int.tryParse(totalPart);
          }
          contentType ??= getResponse.headers.value('content-type');
          contentDisposition ??= getResponse.headers.value('content-disposition');
        } catch (_) {}
      }

      // Determine filename and extension
      String? dispositionFilename;
      if (contentDisposition != null) {
        final match = RegExp(r'filename="?([^";]+)"?', caseSensitive: false)
            .firstMatch(contentDisposition);
        dispositionFilename = match?.group(1)?.trim();
      }

      final filename = (dispositionFilename != null && dispositionFilename.isNotEmpty)
          ? dispositionFilename
          : (uri.pathSegments.isNotEmpty
              ? Uri.decodeComponent(uri.pathSegments.last)
              : 'media_${DateTime.now().millisecondsSinceEpoch}');
      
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
