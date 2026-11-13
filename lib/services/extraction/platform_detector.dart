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

  static PlatformType detectPlatform(String url) {
    final uri = parseUri(url);
    if (uri == null) return PlatformType.generic;

    final host = uri.host.toLowerCase();

    // YouTube
    if (host.contains('youtube.com') || host.contains('youtu.be')) {
      return PlatformType.youtube;
    }

    // Instagram
    if (host.contains('instagram.com')) {
      return PlatformType.instagram;
    }

    // Facebook
    if (host.contains('facebook.com') || host.contains('fb.watch') || host.contains('fb.com')) {
      return PlatformType.facebook;
    }

    // TikTok
    if (host.contains('tiktok.com')) {
      return PlatformType.tiktok;
    }

    // Twitter / X
    if (host.contains('twitter.com') || host.contains('x.com')) {
      return PlatformType.twitter;
    }

    // Reddit
    if (host.contains('reddit.com') || host.contains('redd.it')) {
      return PlatformType.reddit;
    }

    // Vimeo
    if (host.contains('vimeo.com')) {
      return PlatformType.vimeo;
    }

    // Dailymotion
    if (host.contains('dailymotion.com') || host.contains('dai.ly')) {
      return PlatformType.dailymotion;
    }

    // Pinterest
    if (host.contains('pinterest.com') || host.contains('pin.it')) {
      return PlatformType.pinterest;
    }

    // Direct Media
    if (isDirectMediaUrl(url)) {
      return PlatformType.direct;
    }

    return PlatformType.generic;
  }
}
