import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class TwitterExtractor implements BaseExtractor {
  TwitterExtractor();

  @override
  PlatformType get platformType => PlatformType.twitter;

  @override
  bool canHandle(Uri uri) {
    final host = uri.host.toLowerCase();
    return host.contains('twitter.com') || host.contains('x.com');
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    // X / Twitter strictly requires OAuth / API bearer credentials for media access
    throw const PrivateContentException(
      'X (Twitter) restricts unauthenticated video stream extraction and requires developer API credentials. Direct extraction without credentials is not supported.',
    );
  }
}
