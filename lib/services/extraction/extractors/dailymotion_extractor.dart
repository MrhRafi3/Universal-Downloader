import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class DailymotionExtractor implements BaseExtractor {
  DailymotionExtractor();

  @override
  PlatformType get platformType => PlatformType.dailymotion;

  @override
  bool canHandle(Uri uri) {
    final host = uri.host.toLowerCase();
    return host.contains('dailymotion.com') || host.contains('dai.ly');
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    final videoId = _extractVideoId(uri);
    if (videoId == null) {
      throw const UnsupportedUrlException('Invalid Dailymotion video URL format.');
    }

    // Dailymotion strictly provides tokenized HLS / AES-128 streams requiring session tokens.
    // Progressive direct downloading is not supported without hybrid backend.
    throw const ContentUnavailableException(
      'Dailymotion media is delivered via tokenized adaptive HLS streaming. Progressive media download is not supported.',
    );
  }

  String? _extractVideoId(Uri uri) {
    if (uri.host.contains('dai.ly')) {
      final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      return segs.isNotEmpty ? segs.first : null;
    }
    final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segs.contains('video')) {
      final idx = segs.indexOf('video');
      if (idx + 1 < segs.length) {
        return segs[idx + 1].split('?').first.split('_').first;
      }
    }
    return segs.isNotEmpty ? segs.last.split('?').first.split('_').first : null;
  }
}
