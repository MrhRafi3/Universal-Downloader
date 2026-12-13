import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exceptions.dart';
import '../../models/media_metadata.dart';
import '../../models/platform_type.dart';
import '../../providers/settings_provider.dart';
import 'extractors/backend_extractor.dart';
import 'extractors/base_extractor.dart';
import 'extractors/direct_extractor.dart';
import 'extractors/facebook_extractor.dart';
import 'extractors/instagram_extractor.dart';
import 'extractors/youtube_extractor.dart';
import 'platform_detector.dart';

class ExtractorRegistry {
  final List<BaseExtractor> _extractors;
  final BackendExtractor? backendExtractor;
  final bool preferBackendForAll;

  ExtractorRegistry({
    List<BaseExtractor>? extractors,
    this.backendExtractor,
    this.preferBackendForAll = false,
  }) : _extractors = extractors ??
            [
              YouTubeExtractor(),
              DirectExtractor(),
              InstagramExtractor(),
              FacebookExtractor(),
            ];

  PlatformType? detectPlatform(String url) {
    return PlatformDetector.detectPlatform(url);
  }

  BaseExtractor findExtractor(Uri uri) {
    for (final extractor in _extractors) {
      if (extractor.canHandle(uri)) {
        return extractor;
      }
    }
    throw const UnsupportedUrlException(
      'Unsupported link. Supported sources: YouTube, Facebook, Instagram, and direct media URLs.',
    );
  }

  Future<MediaMetadata> extract(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (!PlatformDetector.isValidUrl(trimmed)) {
      throw const UnsupportedUrlException('Invalid URL format. Please enter a valid web link.');
    }

    final platform = PlatformDetector.detectPlatform(trimmed);
    if (platform == null) {
      throw const UnsupportedUrlException(
        'Unsupported platform. Only YouTube, Facebook, Instagram, and direct media URLs are supported.',
      );
    }

    final uri = Uri.parse(trimmed);

    // Instagram ALWAYS routes automatically through the backend extractor (never falls back to on-device stub)
    if (platform == PlatformType.instagram) {
      if (backendExtractor == null) {
        throw const NetworkExtractionException(
          'Instagram downloads are currently unavailable. Check your connection or server settings in Settings → Advanced.',
        );
      }
      return await backendExtractor!.extract(uri);
    }

    // For YouTube/Facebook, use backend first only when preferBackendForAll is enabled
    if (preferBackendForAll && backendExtractor != null && platform != PlatformType.direct) {
      try {
        return await backendExtractor!.extract(uri);
      } on UnsupportedUrlException {
        rethrow;
      } on PrivateContentException {
        rethrow;
      } on ContentUnavailableException {
        rethrow;
      } catch (_) {
        // Fall back to on-device extractor if backend is unreachable
      }
    }

    final extractor = findExtractor(uri);
    return await extractor.extract(uri);
  }
}

final extractorRegistryProvider = Provider<ExtractorRegistry>((ref) {
  final settings = ref.watch(settingsProvider);
  final trimmedUrl = settings.backendApiUrl.trim();
  final backendExtractor =
      trimmedUrl.isNotEmpty ? BackendExtractor(backendUrl: trimmedUrl) : null;
  return ExtractorRegistry(
    backendExtractor: backendExtractor,
    preferBackendForAll: settings.useBackendExtractor,
  );
});
