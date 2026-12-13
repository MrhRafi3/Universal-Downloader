import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/download_task.dart';
import '../../providers/download_provider.dart';
import '../../widgets/app_primitives.dart';

enum MediaFilter { all, video, audio }
enum MediaSort { dateDesc, dateAsc, sizeDesc, sizeAsc }

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  MediaFilter _filter = MediaFilter.all;
  MediaSort _sort = MediaSort.dateDesc;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final allTasks = ref.watch(downloadTasksProvider);
    final completedTasks =
        allTasks.where((t) => t.status == DownloadStatus.completed).toList();

    final filtered = completedTasks.where((t) {
      if (_filter == MediaFilter.video && t.format.isAudioOnly) return false;
      if (_filter == MediaFilter.audio && !t.format.isAudioOnly) return false;
      if (_searchQuery.isNotEmpty &&
          !t.title.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (_sort) {
        case MediaSort.dateDesc:
          return (b.completedAt ?? b.createdAt).compareTo(a.completedAt ?? a.createdAt);
        case MediaSort.dateAsc:
          return (a.completedAt ?? a.createdAt).compareTo(b.completedAt ?? b.createdAt);
        case MediaSort.sizeDesc:
          return b.downloadedBytes.compareTo(a.downloadedBytes);
        case MediaSort.sizeAsc:
          return a.downloadedBytes.compareTo(b.downloadedBytes);
      }
    });

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: tokens.background,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: const Text('Library'),
          actions: [
            PopupMenuButton<MediaSort>(
              icon: Icon(Icons.sort_rounded, color: tokens.textSecondary),
              tooltip: 'Sort media',
              onSelected: (sort) => setState(() => _sort = sort),
              itemBuilder: (context) => [
                _buildSortItem(MediaSort.dateDesc, 'Newest First'),
                _buildSortItem(MediaSort.dateAsc, 'Oldest First'),
                _buildSortItem(MediaSort.sizeDesc, 'Largest Size'),
                _buildSortItem(MediaSort.sizeAsc, 'Smallest Size'),
              ],
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ),
        body: AppAtmosphericBackground(
          child: SafeArea(
            child: AppResponsiveContainer(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    child: Column(
                      children: [
                        TextField(
                          controller: _searchController,
                          onChanged: (val) => setState(() => _searchQuery = val),
                          style: context.textTheme.bodyMedium,
                          decoration: InputDecoration(
                            hintText: 'Search downloaded media...',
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: tokens.textMuted,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: tokens.textMuted,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            _buildFilterChip('All', MediaFilter.all, completedTasks.length),
                            const SizedBox(width: AppSpacing.sm),
                            _buildFilterChip(
                              'Videos',
                              MediaFilter.video,
                              completedTasks.where((t) => !t.format.isAudioOnly).length,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            _buildFilterChip(
                              'Audio',
                              MediaFilter.audio,
                              completedTasks.where((t) => t.format.isAudioOnly).length,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                child: filtered.isEmpty
                    ? AppEmptyState(
                        icon: _filter == MediaFilter.audio
                            ? Icons.music_off_rounded
                            : Icons.video_library_outlined,
                        title: _searchQuery.isNotEmpty
                            ? 'No matching media'
                            : 'No media files yet',
                        subtitle: _searchQuery.isNotEmpty
                            ? 'Try a different search term or filter'
                            : 'Completed downloads saved to your device will appear here.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: AppSpacing.md,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          final isAudio = item.format.isAudioOnly;

                          return AppSurfaceCard(
                            onTap: () => ref.read(downloadTasksProvider.notifier).openFile(item),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                  child: Container(
                                    width: 52,
                                    height: 52,
                                    color: tokens.surfaceElevated,
                                    child: item.thumbnailUrl != null &&
                                            item.thumbnailUrl!.isNotEmpty
                                        ? Image.network(
                                            item.thumbnailUrl!,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) => Icon(
                                              isAudio
                                                  ? Icons.audiotrack_rounded
                                                  : Icons.movie_rounded,
                                              color: tokens.primarySoft,
                                              size: 22,
                                            ),
                                          )
                                        : Icon(
                                            isAudio
                                                ? Icons.audiotrack_rounded
                                                : Icons.movie_rounded,
                                            color: tokens.primarySoft,
                                            size: 22,
                                          ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.textTheme.titleSmall?.copyWith(fontSize: 13.5),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${item.format.qualityLabel} • ${item.format.extension.toUpperCase()} • ${item.format.formattedSize}',
                                        style: context.textTheme.bodySmall?.copyWith(
                                          color: tokens.textMuted,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.share_outlined,
                                    size: 19,
                                    color: tokens.textSecondary,
                                  ),
                                  tooltip: 'Share',
                                  onPressed: () {
                                    ref.read(downloadTasksProvider.notifier).shareFile(item);
                                  },
                                ),
                                PopupMenuButton<String>(
                                  icon: Icon(
                                    Icons.more_vert_rounded,
                                    size: 19,
                                    color: tokens.textMuted,
                                  ),
                                  onSelected: (action) {
                                    if (action == 'delete') {
                                      _confirmDelete(context, item);
                                    } else if (action == 'info') {
                                      _showFileInfo(context, item);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'info',
                                      child: Row(
                                        children: [
                                          Icon(Icons.info_outline_rounded, size: 17),
                                          SizedBox(width: 8),
                                          Text('File Info'),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(Icons.delete_outline_rounded,
                                              size: 17, color: tokens.error),
                                          const SizedBox(width: 8),
                                          Text('Delete', style: TextStyle(color: tokens.error)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
    ),
  );
}

  PopupMenuItem<MediaSort> _buildSortItem(MediaSort value, String label) {
    final isSelected = _sort == value;
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Expanded(child: Text(label)),
          if (isSelected)
            Icon(Icons.check_rounded, size: 18, color: context.tokens.primary),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, MediaFilter filter, int count) {
    final tokens = context.tokens;
    final isSelected = _filter == filter;
    return ChoiceChip(
      label: Text('$label ($count)'),
      selected: isSelected,
      showCheckmark: false,
      onSelected: (_) => setState(() => _filter = filter),
      selectedColor: tokens.primary,
      backgroundColor: tokens.surface,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        color: isSelected ? Colors.white : tokens.textSecondary,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        side: BorderSide(color: isSelected ? tokens.primary : tokens.border),
      ),
    );
  }

  void _confirmDelete(BuildContext context, DownloadTask item) {
    final tokens = context.tokens;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete Media', style: context.textTheme.titleMedium),
        content: Text(
          'Remove "${item.title}" from Library and delete the downloaded file from device storage?',
          style: context.textTheme.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(downloadQueueManagerProvider).removeTask(item.id, deleteFile: true);
            },
            style: ElevatedButton.styleFrom(backgroundColor: tokens.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showFileInfo(BuildContext context, DownloadTask item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('File Information', style: context.textTheme.titleMedium),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow(context, 'Title', item.title),
            _buildInfoRow(
              context,
              'Format',
              '${item.format.qualityLabel} (${item.format.extension.toUpperCase()})',
            ),
            _buildInfoRow(context, 'Size', item.format.formattedSize),
            _buildInfoRow(context, 'Source', item.platform.displayName),
            _buildInfoRow(context, 'File Path', item.filePath),
            if (item.completedAt != null)
              _buildInfoRow(
                context,
                'Completed',
                item.completedAt.toString().substring(0, 16),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: tokens.textMuted)),
          const SizedBox(height: 2),
          Text(value, style: context.textTheme.bodyMedium?.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}
