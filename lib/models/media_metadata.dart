import 'media_format.dart';
import 'platform_type.dart';

class MediaMetadata {
  final String id;
  final String originalUrl;
  final String title;
  final PlatformType platform;
  final String? thumbnailUrl;
  final String? author;
  final Duration? duration;
  final List<MediaFormat> videoFormats;
  final List<MediaFormat> audioFormats;
  final DateTime extractedAt;

  const MediaMetadata({
    required this.id,
    required this.originalUrl,
    required this.title,
    required this.platform,
    this.thumbnailUrl,
    this.author,
    this.duration,
    required this.videoFormats,
    required this.audioFormats,
    required this.extractedAt,
  });

  String get formattedDuration {
    if (duration == null) return '';
    final hours = duration!.inHours;
    final minutes = duration!.inMinutes.remainder(60);
    final seconds = duration!.inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'originalUrl': originalUrl,
    'title': title,
    'platform': platform.name,
    'thumbnailUrl': thumbnailUrl,
    'author': author,
    'durationMs': duration?.inMilliseconds,
    'videoFormats': videoFormats.map((f) => f.toJson()).toList(),
    'audioFormats': audioFormats.map((f) => f.toJson()).toList(),
    'extractedAt': extractedAt.toIso8601String(),
  };

  factory MediaMetadata.fromJson(Map<String, dynamic> json) => MediaMetadata(
    id: json['id'] as String,
    originalUrl: json['originalUrl'] as String,
    title: json['title'] as String,
    platform: PlatformType.values.byName(json['platform'] as String),
    thumbnailUrl: json['thumbnailUrl'] as String?,
    author: json['author'] as String?,
    duration: json['durationMs'] != null 
        ? Duration(milliseconds: json['durationMs'] as int) 
        : null,
    videoFormats: (json['videoFormats'] as List<dynamic>)
        .map((e) => MediaFormat.fromJson(e as Map<String, dynamic>))
        .toList(),
    audioFormats: (json['audioFormats'] as List<dynamic>)
        .map((e) => MediaFormat.fromJson(e as Map<String, dynamic>))
        .toList(),
    extractedAt: DateTime.parse(json['extractedAt'] as String),
  );
}
