import '../../models/platform_type.dart';

class PlatformDetector {
  static const List<String> _mediaExtensions = [
    '.mp4', '.m4v', '.webm', '.mkv', '.mov', '.avi', '.wmv', '.flv',
    '.mp3', '.m4a', '.aac', '.wav', '.ogg', '.opus', '.flac'
  ];

  static bool isValidUrl(String url) {
    final trimmed = url.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return false;
    }
    final uri = Uri.tryParse(trimmed);
    return uri != null && uri.hasAuthority && uri.host.isNotEmpty;
  }

  static Uri? parseUri(String url) {
    if (!isValidUrl(url)) return null;
    return Uri.tryParse(url.trim());
  }

  static bool isDirectMediaUrl(String url) {
    final uri = parseUri(url);
    if (uri == null) return false;
    final path = uri.path.toLowerCase();
    return _mediaExtensions.any((ext) => path.endsWith(ext));
  }

  static bool isSupportedUrl(String url) => detectPlatform(url) != null;

  static PlatformType? detectPlatform(String url) {
    final uri = parseUri(url);
    if (uri == null) return null;

    final host = uri.host.toLowerCase();

    if (host.contains('youtube.com') || host.contains('youtu.be')) {
      return PlatformType.youtube;
    }

    if (host.contains('facebook.com') || host.contains('fb.watch') || host.contains('fb.com')) {
      return PlatformType.facebook;
    }

    if (host.contains('instagram.com')) {
      return PlatformType.instagram;
    }

    if (isDirectMediaUrl(url)) {
      return PlatformType.direct;
    }

    return null;
  }
}
