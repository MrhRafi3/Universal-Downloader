import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_format.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class InstagramExtractor implements BaseExtractor {
  final Dio _dio;

  InstagramExtractor({Dio? dio}) : _dio = dio ?? Dio();

  @override
  PlatformType get platformType => PlatformType.instagram;

  @override
  bool canHandle(Uri uri) {
    return uri.host.toLowerCase().contains('instagram.com');
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    try {
      final response = await _dio.get(
        uri.toString(),
        options: Options(
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          },
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
          followRedirects: true,
          validateStatus: (s) => s != null && s < 500,
        ),
      );

      final htmlContent = response.data.toString();
      final document = html_parser.parse(htmlContent);

      final ogVideo = document
          .querySelector('meta[property="og:video"]')
          ?.attributes['content'];

      if (ogVideo != null && ogVideo.startsWith('http')) {
        final title = document
                .querySelector('meta[property="og:title"]')
                ?.attributes['content'] ??
            'Instagram Media';
        final thumbnail = document
            .querySelector('meta[property="og:image"]')
            ?.attributes['content'];

        return MediaMetadata(
          id: uri.pathSegments.isNotEmpty
              ? uri.pathSegments.last
              : DateTime.now().millisecondsSinceEpoch.toString(),
          originalUrl: uri.toString(),
          title: title,
          platform: PlatformType.instagram,
          thumbnailUrl: thumbnail,
          videoFormats: [
            MediaFormat(
              formatId: 'instagram_video',
              qualityLabel: 'Standard Video',
              extension: 'mp4',
              hasAudio: true,
              hasVideo: true,
              url: ogVideo,
              requiresMuxing: false,
            ),
          ],
          audioFormats: [],
          extractedAt: DateTime.now(),
        );
      }

      // Instagram strictly requires user login/session for media extraction
      throw const PrivateContentException(
        'Instagram media requires an active login session or private API authentication. Direct extraction without credentials is not supported.',
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw const PrivateContentException(
        'Instagram media requires an active login session or private API authentication. Direct extraction without credentials is not supported.',
      );
    }
  }
}
