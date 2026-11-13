import 'package:dio/dio.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class TikTokExtractor implements BaseExtractor {
  final Dio _dio;

  TikTokExtractor({Dio? dio}) : _dio = dio ?? Dio();

  @override
  PlatformType get platformType => PlatformType.tiktok;

  @override
  bool canHandle(Uri uri) {
    return uri.host.toLowerCase().contains('tiktok.com');
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    try {
      // Query TikTok's public oEmbed API for basic media information
      final oEmbedUrl = 'https://www.tiktok.com/oembed?url=${Uri.encodeComponent(uri.toString())}';
      final response = await _dio.get(
        oEmbedUrl,
        options: Options(
          headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'},
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
          validateStatus: (s) => s != null && s < 500,
        ),
      );

      String? author;
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        final data = response.data as Map<String, dynamic>;
        author = data['author_name'] as String?;
      }

      // TikTok media streams are protected by device-bound anti-bot signatures (msToken, X-Bogus, tt_chain_token)
      throw PrivateContentException(
        'TikTok media delivery requires anti-bot signature verification and session tokens${author != null ? " for content by @$author" : ""}. Direct unauthenticated video download is not supported.',
      );
    } on AppException {
      rethrow;
    } catch (_) {
      throw const PrivateContentException(
        'TikTok media delivery requires anti-bot signature verification and session tokens. Direct unauthenticated video download is not supported.',
      );
    }
  }
}
