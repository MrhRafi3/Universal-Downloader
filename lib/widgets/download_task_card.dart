import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../models/download_task.dart';

class DownloadTaskCard extends StatelessWidget {
  final DownloadTask task;
  final VoidCallback? onPause;
  final VoidCallback? onResume;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;
  final VoidCallback? onOpen;
  final VoidCallback? onShare;
  final VoidCallback? onDelete;

  const DownloadTaskCard({
    super.key,
    required this.task,
    this.onPause,
    this.onResume,
    this.onCancel,
    this.onRetry,
    this.onOpen,
    this.onShare,
    this.onDelete,
  });

  Color _getStatusColor() {
    switch (task.status) {
      case DownloadStatus.downloading:
        return AppColors.primaryLight;
      case DownloadStatus.processing:
        return AppColors.secondaryLight;
      case DownloadStatus.completed:
        return AppColors.success;
      case DownloadStatus.paused:
        return AppColors.warning;
      case DownloadStatus.failed:
      case DownloadStatus.cancelled:
        return AppColors.error;
      case DownloadStatus.queued:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: task.status == DownloadStatus.downloading
              ? AppColors.primary.withAlpha(80)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thumbnail or icon
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 52,
                  height: 52,
                  color: AppColors.surfaceElevated,
                  child: task.thumbnailUrl != null && task.thumbnailUrl!.isNotEmpty
                      ? Image.network(
                          task.thumbnailUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            task.platform.icon,
                            color: task.platform.brandColor,
                            size: 24,
                          ),
                        )
                      : Icon(
                          task.platform.icon,
                          color: task.platform.brandColor,
                          size: 24,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              // Title and platform info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor.withAlpha(30),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            task.status.displayName,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${task.format.qualityLabel} • ${task.format.extension.toUpperCase()}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Progress bar
          if (task.status == DownloadStatus.downloading ||
              task.status == DownloadStatus.paused ||
              task.status == DownloadStatus.processing) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: task.status == DownloadStatus.processing ? null : task.progress,
                minHeight: 6,
                backgroundColor: AppColors.surfaceHighlight,
                valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  task.status == DownloadStatus.processing
                      ? 'Merging video & audio streams...'
                      : '${task.formattedProgress} • ${task.formattedSizeProgress}',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
                if (task.status == DownloadStatus.downloading)
                  Text(
                    '${task.formattedSpeed}  ${task.formattedEta.isNotEmpty ? "(${task.formattedEta})" : ""}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryLight,
                    ),
                  ),
              ],
            ),
          ],

          // Error message if failed
          if (task.status == DownloadStatus.failed && task.errorMessage != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(
                task.errorMessage!,
                style: const TextStyle(fontSize: 11, color: AppColors.error),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],

          const SizedBox(height: 8),

          // Control buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (task.status == DownloadStatus.downloading && onPause != null)
                IconButton(
                  icon: const Icon(Icons.pause_circle_outline_rounded, size: 20),
                  color: AppColors.warning,
                  onPressed: onPause,
                  tooltip: 'Pause',
                ),
              if (task.status == DownloadStatus.paused && onResume != null)
                IconButton(
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                  color: AppColors.primaryLight,
                  onPressed: onResume,
                  tooltip: 'Resume',
                ),
              if ((task.status == DownloadStatus.downloading ||
                      task.status == DownloadStatus.paused ||
                      task.status == DownloadStatus.queued) &&
                  onCancel != null)
                IconButton(
                  icon: const Icon(Icons.cancel_outlined, size: 20),
                  color: AppColors.error,
                  onPressed: onCancel,
                  tooltip: 'Cancel',
                ),
              if (task.status == DownloadStatus.failed && onRetry != null)
                TextButton.icon(
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Retry', style: TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(foregroundColor: AppColors.primaryLight),
                  onPressed: onRetry,
                ),
              if (task.status == DownloadStatus.completed) ...[
                if (onOpen != null)
                  ElevatedButton.icon(
                    icon: const Icon(Icons.play_arrow_rounded, size: 16),
                    label: const Text('Open', style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.surfaceElevated,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                    onPressed: onOpen,
                  ),
                const SizedBox(width: 6),
                if (onShare != null)
                  IconButton(
                    icon: const Icon(Icons.share_rounded, size: 18),
                    color: AppColors.textSecondary,
                    onPressed: onShare,
                    tooltip: 'Share',
                  ),
              ],
              if (onDelete != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  color: AppColors.textMuted,
                  onPressed: onDelete,
                  tooltip: 'Remove',
                ),
            ],
          ),
        ],
      ),
    );
  }
}
