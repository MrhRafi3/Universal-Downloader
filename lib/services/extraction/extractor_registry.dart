import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exceptions.dart';
import '../../models/media_metadata.dart';
import '../../models/platform_type.dart';
import '../../providers/settings_provider.dart';
import 'extractors/backend_extractor.dart';
import 'extractors/base_extractor.dart';
import 'extractors/dailymotion_extractor.dart';
import 'extractors/direct_extractor.dart';
import 'extractors/facebook_extractor.dart';
import 'extractors/generic_extractor.dart';
import 'extractors/instagram_extractor.dart';
import 'extractors/pinterest_extractor.dart';
import 'extractors/reddit_extractor.dart';
import 'extractors/tiktok_extractor.dart';
import 'extractors/twitter_extractor.dart';
import 'extractors/vimeo_extractor.dart';
import 'extractors/youtube_extractor.dart';
import 'platform_detector.dart';

class ExtractorRegistry {
  final List<BaseExtractor> _extractors;
  final BackendExtractor? backendExtractor;

  ExtractorRegistry({
    List<BaseExtractor>? extractors,
    this.backendExtractor,
  }) : _extractors = extractors ??
            [
              YouTubeExtractor(),
              DirectExtractor(),
              RedditExtractor(),
              VimeoExtractor(),
              DailymotionExtractor(),
              InstagramExtractor(),
              FacebookExtractor(),
              TikTokExtractor(),
              TwitterExtractor(),
              PinterestExtractor(),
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

    // If backend extractor is active and not a direct media link, try backend first
    if (backendExtractor != null) {
      final pathLower = uri.path.toLowerCase();
      final isDirect = pathLower.endsWith('.mp4') ||
          pathLower.endsWith('.mp3') ||
          pathLower.endsWith('.webm') ||
          pathLower.endsWith('.m4a');
      if (!isDirect) {
        try {
          return await backendExtractor!.extract(uri);
        } catch (_) {
          // Seamlessly fall back to on-device extractor if backend is unreachable or fails
        }
      }
    }

    final extractor = findExtractor(uri);
    return await extractor.extract(uri);
  }
}

final extractorRegistryProvider = Provider<ExtractorRegistry>((ref) {
  final settings = ref.watch(settingsProvider);
  BackendExtractor? backendExtractor;
  if (settings.useBackendExtractor && settings.backendApiUrl.isNotEmpty) {
    backendExtractor = BackendExtractor(backendUrl: settings.backendApiUrl);
  }
  return ExtractorRegistry(backendExtractor: backendExtractor);
});
