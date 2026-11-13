import 'package:flutter/material.dart';

enum PlatformType {
  youtube,
  instagram,
  facebook,
  tiktok,
  twitter,
  reddit,
  vimeo,
  dailymotion,
  pinterest,
  direct,
  generic;

  String get displayName {
    switch (this) {
      case PlatformType.youtube:
        return 'YouTube';
      case PlatformType.instagram:
        return 'Instagram';
      case PlatformType.facebook:
        return 'Facebook';
      case PlatformType.tiktok:
        return 'TikTok';
      case PlatformType.twitter:
        return 'X / Twitter';
      case PlatformType.reddit:
        return 'Reddit';
      case PlatformType.vimeo:
        return 'Vimeo';
      case PlatformType.dailymotion:
        return 'Dailymotion';
      case PlatformType.pinterest:
        return 'Pinterest';
      case PlatformType.direct:
        return 'Direct Link';
      case PlatformType.generic:
        return 'Web Media';
    }
  }

  IconData get icon {
    switch (this) {
      case PlatformType.youtube:
        return Icons.play_circle_fill_rounded;
      case PlatformType.instagram:
        return Icons.camera_alt_rounded;
      case PlatformType.facebook:
        return Icons.facebook_rounded;
      case PlatformType.tiktok:
        return Icons.music_note_rounded;
      case PlatformType.twitter:
        return Icons.tag_rounded;
      case PlatformType.reddit:
        return Icons.forum_rounded;
      case PlatformType.vimeo:
        return Icons.video_library_rounded;
      case PlatformType.dailymotion:
        return Icons.slow_motion_video_rounded;
      case PlatformType.pinterest:
        return Icons.push_pin_rounded;
      case PlatformType.direct:
        return Icons.link_rounded;
      case PlatformType.generic:
        return Icons.public_rounded;
    }
  }

  Color get brandColor {
    switch (this) {
      case PlatformType.youtube:
        return const Color(0xFFFF0000);
      case PlatformType.instagram:
        return const Color(0xFFE1306C);
      case PlatformType.facebook:
        return const Color(0xFF1877F2);
      case PlatformType.tiktok:
        return const Color(0xFF00F2FE);
      case PlatformType.twitter:
        return const Color(0xFF1DA1F2);
      case PlatformType.reddit:
        return const Color(0xFFFF4500);
      case PlatformType.vimeo:
        return const Color(0xFF1AB7EA);
      case PlatformType.dailymotion:
        return const Color(0xFF0066DC);
      case PlatformType.pinterest:
        return const Color(0xFFE60023);
      case PlatformType.direct:
      case PlatformType.generic:
        return const Color(0xFF6366F1);
    }
  }

  bool get isDirectlySupported {
    switch (this) {
      case PlatformType.youtube:
      case PlatformType.facebook:
      case PlatformType.direct:
      case PlatformType.generic:
        return true;
      default:
        return false;
    }
  }

  String get supportStatusDescription {
    switch (this) {
      case PlatformType.youtube:
        return 'Full support: High-definition video, separate audio tracks, and lossless FFmpeg muxing.';
      case PlatformType.facebook:
        return 'Supported: Public Facebook videos and reels (HD/SD direct CDN streams). Private posts require account login.';
      case PlatformType.direct:
        return 'Full support: Direct links to MP4, MP3, WebM, M4A, WAV, and other media containers.';
      case PlatformType.generic:
        return 'Supported: Public web pages with HTML5 video elements or OpenGraph video streams.';
      case PlatformType.vimeo:
        return 'Partial: Public progressive MP4 videos. Videos with adaptive HLS require owner download permission.';
      case PlatformType.reddit:
        return 'Restricted: Reddit enforces authenticated API credentials (anonymous queries return 403 Forbidden). Supported via hybrid backend.';
      case PlatformType.dailymotion:
        return 'Restricted: Streams are tokenized adaptive HLS requiring session authorization. Supported via hybrid backend.';
      case PlatformType.instagram:
        return 'Restricted: Instagram media requires user authentication and active login cookies. Unauthenticated extraction is not permitted.';
      case PlatformType.tiktok:
        return 'Restricted: TikTok media delivery requires anti-bot signature tokens and session headers.';
      case PlatformType.twitter:
        return 'Restricted: X / Twitter restricts unauthenticated extraction and requires developer API access.';
      case PlatformType.pinterest:
        return 'Restricted: Video pins require Pinterest user session credentials.';
    }
  }
}
