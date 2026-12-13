import 'media_format.dart';
import 'platform_type.dart';

enum DownloadStatus {
  queued,
  downloading,
  processing, // FFmpeg merging or audio extraction
  paused,
  completed,
  failed,
  cancelled;

  String get displayName {
    switch (this) {
      case DownloadStatus.queued:
        return 'Queued';
      case DownloadStatus.downloading:
        return 'Downloading';
      case DownloadStatus.processing:
        return 'Processing Media';
      case DownloadStatus.paused:
        return 'Paused';
      case DownloadStatus.completed:
        return 'Completed';
      case DownloadStatus.failed:
        return 'Failed';
      case DownloadStatus.cancelled:
        return 'Cancelled';
    }
  }

  bool get isActive => this == downloading || this == processing || this == queued;
  bool get isDone => this == completed || this == failed || this == cancelled;
}

class DownloadTask {
  final String id;
  final String url;
  final String title;
  final PlatformType platform;
  final String? thumbnailUrl;
  final MediaFormat format;
  final String filePath;
  final String tempPath;
  final DownloadStatus status;
  final double progress; // 0.0 to 1.0
  final int downloadedBytes;
  final int totalBytes;
  final double speedBytesPerSec;
  final int? etaSeconds;
  final String? errorMessage;
  final DateTime createdAt;
  final DateTime? completedAt;

  const DownloadTask({
    required this.id,
    required this.url,
    required this.title,
    required this.platform,
    this.thumbnailUrl,
    required this.format,
    required this.filePath,
    required this.tempPath,
    this.status = DownloadStatus.queued,
    this.progress = 0.0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.speedBytesPerSec = 0.0,
    this.etaSeconds,
    this.errorMessage,
    required this.createdAt,
    this.completedAt,
  });

  String get formattedSpeed {
    if (speedBytesPerSec <= 0) return '0 KB/s';
    final mb = speedBytesPerSec / (1024 * 1024);
    if (mb >= 1.0) {
      return '${mb.toStringAsFixed(1)} MB/s';
    }
    final kb = speedBytesPerSec / 1024;
    return '${kb.toStringAsFixed(0)} KB/s';
  }

  String get formattedProgress {
    final percent = (progress * 100).clamp(0, 100).toStringAsFixed(1);
    return '$percent%';
  }

  String get formattedSizeProgress {
    final downMb = downloadedBytes / (1024 * 1024);
    if (totalBytes > 0) {
      final totalMb = totalBytes / (1024 * 1024);
      return '${downMb.toStringAsFixed(1)} / ${totalMb.toStringAsFixed(1)} MB';
    }
    return '${downMb.toStringAsFixed(1)} MB';
  }

  String get formattedEta {
    if (etaSeconds == null || etaSeconds! <= 0) return '';
    final m = etaSeconds! ~/ 60;
    final s = etaSeconds! % 60;
    if (m > 0) {
      return '$m min $s sec left';
    }
    return '$s sec left';
  }

  DownloadTask copyWith({
    DownloadStatus? status,
    double? progress,
    int? downloadedBytes,
    int? totalBytes,
    double? speedBytesPerSec,
    int? etaSeconds,
    String? errorMessage,
    bool clearError = false,
    DateTime? completedAt,
    String? filePath,
    MediaFormat? format,
  }) {
    return DownloadTask(
      id: id,
      url: url,
      title: title,
      platform: platform,
      thumbnailUrl: thumbnailUrl,
      format: format ?? this.format,
      filePath: filePath ?? this.filePath,
      tempPath: tempPath,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      etaSeconds: etaSeconds ?? this.etaSeconds,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      createdAt: createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'url': url,
      'title': title,
      'platform': platform.name,
      'thumbnail_url': thumbnailUrl,
      'format_json': format.toJson().toString(),
      'file_path': filePath,
      'temp_path': tempPath,
      'status': status.name,
      'progress': progress,
      'downloaded_bytes': downloadedBytes,
      'total_bytes': totalBytes,
      'error_message': errorMessage,
      'created_at': createdAt.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
    };
  }
}
