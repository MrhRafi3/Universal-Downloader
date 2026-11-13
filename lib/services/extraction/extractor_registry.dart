import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exceptions.dart';
import '../../models/media_metadata.dart';
import '../../models/platform_type.dart';
import 'extractors/base_extractor.dart';
import 'extractors/direct_extractor.dart';
import 'extractors/generic_extractor.dart';
import 'extractors/reddit_extractor.dart';
import 'extractors/vimeo_extractor.dart';
import 'extractors/youtube_extractor.dart';
import 'platform_detector.dart';

class ExtractorRegistry {
  final List<BaseExtractor> _extractors;

  ExtractorRegistry({List<BaseExtractor>? extractors})
      : _extractors = extractors ??
            [
              YouTubeExtractor(),
              RedditExtractor(),
              VimeoExtractor(),
              DirectExtractor(),
              GenericExtractor(),
            ];

  PlatformType detectPlatform(String url) {
    return PlatformDetector.detectPlatform(url);
  }

  BaseExtractor findExtractor(Uri uri) {
    for (final extractor in _extractors) {
      if (extractor.canHandle(uri)) {
        return extractor;
      }
    }
    throw const UnsupportedUrlException('No suitable media extractor found for this link.');
  }

  Future<MediaMetadata> extract(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (!PlatformDetector.isValidUrl(trimmed)) {
      throw const UnsupportedUrlException('Invalid URL format. Please enter a valid web link.');
    }

    final uri = Uri.parse(trimmed);
    final extractor = findExtractor(uri);
    return await extractor.extract(uri);
  }
}

final extractorRegistryProvider = Provider<ExtractorRegistry>((ref) {
  return ExtractorRegistry();
});
