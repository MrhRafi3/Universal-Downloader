import 'package:flutter/material.dart';

enum PlatformType {
  youtube,
  facebook,
  instagram,
  direct;

  String get displayName {
    switch (this) {
      case PlatformType.youtube:
        return 'YouTube';
      case PlatformType.facebook:
        return 'Facebook';
      case PlatformType.instagram:
        return 'Instagram';
      case PlatformType.direct:
        return 'Direct Media';
    }
  }

  IconData get icon {
    switch (this) {
      case PlatformType.youtube:
        return Icons.play_circle_fill_rounded;
      case PlatformType.facebook:
        return Icons.facebook_rounded;
      case PlatformType.instagram:
        return Icons.camera_alt_rounded;
      case PlatformType.direct:
        return Icons.link_rounded;
    }
  }

  Color get brandColor {
    switch (this) {
      case PlatformType.youtube:
        return const Color(0xFFFF0000);
      case PlatformType.facebook:
        return const Color(0xFF1877F2);
      case PlatformType.instagram:
        return const Color(0xFFE1306C);
      case PlatformType.direct:
        return const Color(0xFF6366F1);
    }
  }

  static const String instagramInProgressMessage =
      'Instagram support is currently under development and will be available in a future update.';

  bool get isInProgress => this == PlatformType.instagram;

  bool get isBeta => this == PlatformType.instagram;

  bool get isDownloadEnabled => this != PlatformType.instagram;

  String get statusLabel => isInProgress ? 'In Progress' : 'Available';

  bool get isDirectlySupported {
    switch (this) {
      case PlatformType.youtube:
      case PlatformType.facebook:
      case PlatformType.direct:
        return true;
      case PlatformType.instagram:
        return false;
    }
  }

  String get supportStatusDescription {
    switch (this) {
      case PlatformType.youtube:
        return 'Full support: Public video & audio downloads, including HD FFmpeg muxing.';
      case PlatformType.facebook:
        return 'Supported: Public Facebook videos, Watch links, and Reels (Reels & Share links work best with the optional Backend Engine).';
      case PlatformType.instagram:
        return instagramInProgressMessage;
      case PlatformType.direct:
        return 'Full support: Direct links to MP4, MP3, WebM, M4A, WAV, and other media files.';
    }
  }
}
