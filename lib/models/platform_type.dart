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
}
