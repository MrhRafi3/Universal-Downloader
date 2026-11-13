import 'package:dio/dio.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_format.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class VimeoExtractor implements BaseExtractor {
  final Dio _dio;

  VimeoExtractor({Dio? dio}) : _dio = dio ?? Dio();

  @override
  PlatformType get platformType => PlatformType.vimeo;

  @override
  bool canHandle(Uri uri) {
    return uri.host.toLowerCase().contains('vimeo.com');
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    try {
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segments.isEmpty) {
        throw const UnsupportedUrlException('Invalid Vimeo URL format.');
      }

      final videoId = segments.last;
      final configUrl = 'https://player.vimeo.com/video/$videoId/config';

      final response = await _dio.get(
        configUrl,
        options: Options(
          headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'},
        ),
      );

      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const ContentUnavailableException('Unable to retrieve Vimeo video configuration.');
      }

      final videoInfo = data['video'] as Map<String, dynamic>? ?? {};
      final title = videoInfo['title'] as String? ?? 'Vimeo Video';
      final durationSec = videoInfo['duration'] as int?;
      final thumbs = videoInfo['thumbs'] as Map<String, dynamic>? ?? {};
      final thumbnail = thumbs['base'] as String? ?? thumbs['640'] as String?;

      final owner = videoInfo['owner'] as Map<String, dynamic>? ?? {};
      final author = owner['name'] as String?;

      final requestObj = data['request'] as Map<String, dynamic>? ?? {};
      final files = requestObj['files'] as Map<String, dynamic>? ?? {};
      final progressive = files['progressive'] as List<dynamic>? ?? [];

      final List<MediaFormat> videoFormats = [];

      for (final item in progressive) {
        final f = item as Map<String, dynamic>;
        final quality = f['quality'] as String? ?? '720p';
        final width = f['width'] as int?;
        final height = f['height'] as int?;
        final url = f['url'] as String;

        videoFormats.add(
          MediaFormat(
            formatId: 'vimeo_$quality',
            qualityLabel: quality,
            extension: 'mp4',
            width: width,
            height: height,
            hasAudio: true,
            hasVideo: true,
            url: url,
            requiresMuxing: false,
          ),
        );
      }

      if (videoFormats.isEmpty) {
        final hasHls = files['hls'] != null;
        if (hasHls) {
          throw const ContentUnavailableException(
            'This Vimeo video only provides adaptive HLS streaming (progressive MP4 download is disabled by the creator).',
          );
        }
        throw const ContentUnavailableException('No downloadable progressive streams found for this Vimeo video.');
      }

      return MediaMetadata(
        id: videoId,
        originalUrl: uri.toString(),
        title: title,
        platform: PlatformType.vimeo,
        author: author,
        thumbnailUrl: thumbnail,
        duration: durationSec != null ? Duration(seconds: durationSec) : null,
        videoFormats: videoFormats,
        audioFormats: [],
        extractedAt: DateTime.now(),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 403 || e.response?.statusCode == 401) {
        throw const PrivateContentException(
          'This Vimeo video is password-protected or requires private access permissions.',
        );
      }
      if (e.response?.statusCode == 404) {
        throw const ContentUnavailableException('The requested Vimeo video does not exist or has been removed.');
      }
      throw NetworkExtractionException('Network error connecting to Vimeo: ${e.message}');
    } catch (e) {
      if (e is AppException) rethrow;
      throw NetworkExtractionException('Failed to extract Vimeo media: $e');
    }
  }
}
