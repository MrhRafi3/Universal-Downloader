import 'package:flutter/material.dart';
import '../core/theme/app_tokens.dart';
import '../models/download_task.dart';
import 'app_primitives.dart';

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

  Color _getStatusColor(AppColorTokens tokens) {
    switch (task.status) {
      case DownloadStatus.downloading:
        return tokens.primarySoft;
      case DownloadStatus.processing:
        return tokens.info;
      case DownloadStatus.completed:
        return tokens.success;
      case DownloadStatus.paused:
        return tokens.warning;
      case DownloadStatus.failed:
      case DownloadStatus.cancelled:
        return tokens.error;
      case DownloadStatus.queued:
        return tokens.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final statusColor = _getStatusColor(tokens);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppSurfaceCard(
        borderRadius: AppRadius.xl,
        padding: const EdgeInsets.all(AppSpacing.md),
        borderColor: task.status == DownloadStatus.downloading
            ? tokens.primary.withAlpha(90)
            : tokens.border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Container(
                    width: 68,
                    height: 48,
                    color: tokens.surfaceElevated,
                    alignment: Alignment.center,
                    child: task.thumbnailUrl != null && task.thumbnailUrl!.isNotEmpty
                        ? Image.network(
                            task.thumbnailUrl!,
                            fit: BoxFit.cover,
                            width: 68,
                            height: 48,
                            errorBuilder: (_, _, _) => AppPlatformBadge(
                              platform: task.platform,
                              size: 26,
                            ),
                          )
                        : AppPlatformBadge(
                            platform: task.platform,
                            size: 26,
                          ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleSmall?.copyWith(fontSize: 13.5),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppStatusPill(
                            label: task.status.displayName,
                            color: statusColor,
                          ),
                          Text(
                            '${task.format.qualityLabel} • ${task.format.extension.toUpperCase()}',
                            style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (task.status == DownloadStatus.downloading ||
                task.status == DownloadStatus.paused ||
                task.status == DownloadStatus.processing) ...[
              const SizedBox(height: AppSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: task.status == DownloadStatus.processing ? null : task.progress,
                  minHeight: 6,
                  backgroundColor: tokens.surfaceSubtle,
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    task.status == DownloadStatus.processing
                        ? 'Merging video & audio...'
                        : '${task.formattedProgress} • ${task.formattedSizeProgress}',
                    style: context.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (task.status == DownloadStatus.downloading)
                    Text(
                      '${task.formattedSpeed}${task.formattedEta.isNotEmpty ? " • ${task.formattedEta}" : ""}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: tokens.primarySoft,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ],

            if (task.status == DownloadStatus.failed && task.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: tokens.error.withAlpha(20),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: tokens.error.withAlpha(60)),
                ),
                child: Text(
                  task.errorMessage!,
                  style: TextStyle(fontSize: 12, color: tokens.error),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (task.status == DownloadStatus.downloading && onPause != null)
                  IconButton(
                    icon: const Icon(Icons.pause_rounded, size: 20),
                    color: tokens.warning,
                    onPressed: onPause,
                    tooltip: 'Pause',
                  ),
                if (task.status == DownloadStatus.paused && onResume != null)
                  IconButton(
                    icon: const Icon(Icons.play_arrow_rounded, size: 22),
                    color: tokens.primarySoft,
                    onPressed: onResume,
                    tooltip: 'Resume',
                  ),
                if ((task.status == DownloadStatus.downloading ||
                        task.status == DownloadStatus.paused ||
                        task.status == DownloadStatus.queued) &&
                    onCancel != null)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: tokens.error,
                    onPressed: onCancel,
                    tooltip: 'Cancel',
                  ),
                if (task.status == DownloadStatus.failed && onRetry != null)
                  TextButton.icon(
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Retry'),
                    onPressed: onRetry,
                  ),
                if (task.status == DownloadStatus.completed) ...[
                  if (onOpen != null)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Open'),
                      onPressed: onOpen,
                    ),
                  if (onShare != null) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.share_outlined, size: 20),
                      color: tokens.textSecondary,
                      onPressed: onShare,
                      tooltip: 'Share',
                    ),
                  ],
                ],
                if (onDelete != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    color: tokens.textMuted,
                    onPressed: onDelete,
                    tooltip: 'Delete',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
