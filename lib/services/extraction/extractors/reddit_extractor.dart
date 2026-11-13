import 'package:dio/dio.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_format.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class RedditExtractor implements BaseExtractor {
  final Dio _dio;

  RedditExtractor({Dio? dio}) : _dio = dio ?? Dio();

  @override
  PlatformType get platformType => PlatformType.reddit;

  @override
  bool canHandle(Uri uri) {
    final host = uri.host.toLowerCase();
    return host.contains('reddit.com') || host.contains('redd.it');
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    try {
      // 1. If it's already a direct v.redd.it URL
      if (uri.host.contains('v.redd.it')) {
        final videoUrl = uri.toString().split('?').first;
        final base = videoUrl.endsWith('/') ? videoUrl.substring(0, videoUrl.length - 1) : videoUrl;
        final audioUrl = '$base/DASH_audio.mp4';

        final format = MediaFormat(
          formatId: 'reddit_dash',
          qualityLabel: 'HD Video',
          extension: 'mp4',
          hasAudio: false,
          hasVideo: true,
          url: '$base/DASH_720.mp4',
          requiresMuxing: true,
          companionAudioUrl: audioUrl,
        );

        return MediaMetadata(
          id: uri.pathSegments.isNotEmpty ? uri.pathSegments.last : 'reddit_video',
          originalUrl: uri.toString(),
          title: 'Reddit Video',
          platform: PlatformType.reddit,
          videoFormats: [format],
          audioFormats: [],
          extractedAt: DateTime.now(),
        );
      }

      // 2. Fetch Reddit post JSON endpoint
      var jsonUrl = uri.toString().split('?').first;
      if (jsonUrl.endsWith('/')) {
        jsonUrl = '${jsonUrl.substring(0, jsonUrl.length - 1)}.json';
      } else if (!jsonUrl.endsWith('.json')) {
        jsonUrl = '$jsonUrl.json';
      }

      final response = await _dio.get(
        jsonUrl,
        options: Options(
          headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'},
        ),
      );

      final data = response.data;
      if (data is! List || data.isEmpty) {
        throw const ContentUnavailableException('Unable to parse Reddit post data.');
      }

      final post = data[0]['data']['children'][0]['data'];
      final title = post['title'] as String? ?? 'Reddit Media';
      final author = post['author'] as String? ?? 'Reddit User';
      final thumbnail = post['thumbnail'] as String?;

      final List<MediaFormat> videoFormats = [];

      // Check secure_media or media
      final media = post['secure_media'] ?? post['media'];
      if (media != null && media['reddit_video'] != null) {
        final redditVideo = media['reddit_video'];
        final fallbackUrl = redditVideo['fallback_url'] as String;
        final height = redditVideo['height'] as int? ?? 720;
        final width = redditVideo['width'] as int? ?? 1280;
        final duration = redditVideo['duration'] as int?;

        // Determine companion audio URL
        final baseVideo = fallbackUrl.split('?').first;
        final lastSlash = baseVideo.lastIndexOf('/');
        final audioUrl = '${baseVideo.substring(0, lastSlash)}/DASH_audio.mp4';

        videoFormats.add(
          MediaFormat(
            formatId: 'reddit_${height}p',
            qualityLabel: '${height}p',
            extension: 'mp4',
            width: width,
            height: height,
            hasAudio: false,
            hasVideo: true,
            url: fallbackUrl,
            requiresMuxing: true,
            companionAudioUrl: audioUrl,
          ),
        );

        return MediaMetadata(
          id: post['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
          originalUrl: uri.toString(),
          title: title,
          platform: PlatformType.reddit,
          author: 'u/$author',
          thumbnailUrl: (thumbnail != null && thumbnail.startsWith('http')) ? thumbnail : null,
          duration: duration != null ? Duration(seconds: duration) : null,
          videoFormats: videoFormats,
          audioFormats: [],
          extractedAt: DateTime.now(),
        );
      }

      throw const ContentUnavailableException('No embedded video found in this Reddit post.');
    } on DioException catch (e) {
      if (e.response?.statusCode == 403 || e.response?.statusCode == 401) {
        throw const PrivateContentException(
          'Reddit restricts direct unauthenticated media extraction. Access requires API credentials.',
        );
      }
      if (e.response?.statusCode == 404) {
        throw const ContentUnavailableException('The requested Reddit post was not found or has been deleted.');
      }
      throw NetworkExtractionException('Network error connecting to Reddit: ${e.message}');
    } catch (e) {
      if (e is AppException) rethrow;
      throw NetworkExtractionException('Failed to extract Reddit video: $e');
    }
  }
}
