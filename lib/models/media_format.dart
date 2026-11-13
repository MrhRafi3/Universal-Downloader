class MediaFormat {
  final String formatId;
  final String qualityLabel;
  final String extension;
  final int? filesize;
  final int? width;
  final int? height;
  final int? bitrate;
  final bool hasVideo;
  final bool hasAudio;
  final bool isAudioOnly;
  final String? videoCodec;
  final String? audioCodec;
  final String url;
  final bool requiresMuxing;
  final String? companionAudioUrl;

  const MediaFormat({
    required this.formatId,
    required this.qualityLabel,
    required this.extension,
    this.filesize,
    this.width,
    this.height,
    this.bitrate,
    this.hasVideo = true,
    this.hasAudio = true,
    this.isAudioOnly = false,
    this.videoCodec,
    this.audioCodec,
    required this.url,
    this.requiresMuxing = false,
    this.companionAudioUrl,
  });

  String get formattedSize {
    if (filesize == null || filesize! <= 0) return 'Size unknown';
    final mb = filesize! / (1024 * 1024);
    if (mb < 1.0) {
      final kb = filesize! / 1024;
      return '${kb.toStringAsFixed(1)} KB';
    } else if (mb > 1024) {
      final gb = mb / 1024;
      return '${gb.toStringAsFixed(2)} GB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }

  Map<String, dynamic> toJson() => {
    'formatId': formatId,
    'qualityLabel': qualityLabel,
    'extension': extension,
    'filesize': filesize,
    'width': width,
    'height': height,
    'bitrate': bitrate,
    'hasVideo': hasVideo,
    'hasAudio': hasAudio,
    'isAudioOnly': isAudioOnly,
    'videoCodec': videoCodec,
    'audioCodec': audioCodec,
    'url': url,
    'requiresMuxing': requiresMuxing,
    'companionAudioUrl': companionAudioUrl,
  };

  factory MediaFormat.fromJson(Map<String, dynamic> json) => MediaFormat(
    formatId: json['formatId'] as String,
    qualityLabel: json['qualityLabel'] as String,
    extension: json['extension'] as String,
    filesize: json['filesize'] as int?,
    width: json['width'] as int?,
    height: json['height'] as int?,
    bitrate: json['bitrate'] as int?,
    hasVideo: json['hasVideo'] as bool? ?? true,
    hasAudio: json['hasAudio'] as bool? ?? true,
    isAudioOnly: json['isAudioOnly'] as bool? ?? false,
    videoCodec: json['videoCodec'] as String?,
    audioCodec: json['audioCodec'] as String?,
    url: json['url'] as String,
    requiresMuxing: json['requiresMuxing'] as bool? ?? false,
    companionAudioUrl: json['companionAudioUrl'] as String?,
  );
}
