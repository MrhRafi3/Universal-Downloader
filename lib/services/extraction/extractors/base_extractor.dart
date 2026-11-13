import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';

abstract class BaseExtractor {
  PlatformType get platformType;
  bool canHandle(Uri uri);
  Future<MediaMetadata> extract(Uri uri);
}
