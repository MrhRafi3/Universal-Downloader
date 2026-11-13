import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../models/download_task.dart';
import '../../providers/download_provider.dart';

enum MediaFilter { all, video, audio }
enum MediaSort { dateDesc, dateAsc, sizeDesc, sizeAsc }

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  MediaFilter _filter = MediaFilter.all;
  MediaSort _sort = MediaSort.dateDesc;
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final allTasks = ref.watch(downloadTasksProvider);
    final completedTasks = allTasks.where((t) => t.status == DownloadStatus.completed).toList();

    // Apply Filter
    var filtered = completedTasks.where((t) {
      if (_filter == MediaFilter.video && t.format.isAudioOnly) return false;
      if (_filter == MediaFilter.audio && !t.format.isAudioOnly) return false;
      if (_searchQuery.isNotEmpty &&
          !t.title.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    // Apply Sort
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          PopupMenuButton<MediaSort>(
            icon: const Icon(Icons.sort_rounded, color: AppColors.textSecondary),
            tooltip: 'Sort By',
            onSelected: (sort) => setState(() => _sort = sort),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: MediaSort.dateDesc,
                child: Text('Newest First'),
              ),
              const PopupMenuItem(
                value: MediaSort.dateAsc,
                child: Text('Oldest First'),
              ),
              const PopupMenuItem(
                value: MediaSort.sizeDesc,
                child: Text('Largest Size'),
              ),
              const PopupMenuItem(
                value: MediaSort.sizeAsc,
                child: Text('Smallest Size'),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips & Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => setState(() => _searchQuery = val),
                  style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search downloaded media...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.textMuted),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    filled: true,
                    fillColor: AppColors.surface,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _buildFilterChip('All', MediaFilter.all, completedTasks.length),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      'Videos',
                      MediaFilter.video,
                      completedTasks.where((t) => !t.format.isAudioOnly).length,
                    ),
                    const SizedBox(width: 8),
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

          const Divider(),

          // Media List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _filter == MediaFilter.audio
                              ? Icons.music_off_rounded
                              : Icons.video_library_outlined,
                          size: 48,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No media files found',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Downloaded media will be organized here',
                          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final isAudio = item.format.isAudioOnly;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: AppColors.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                          onTap: () {
                            ref.read(downloadTasksProvider.notifier).openFile(item);
                          },
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 50,
                              height: 50,
                              color: AppColors.surfaceElevated,
                              child: item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty
                                  ? Image.network(
                                      item.thumbnailUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Icon(
                                        isAudio ? Icons.audiotrack_rounded : Icons.movie_rounded,
                                        color: AppColors.primaryLight,
                                        size: 24,
                                      ),
                                    )
                                  : Icon(
                                      isAudio ? Icons.audiotrack_rounded : Icons.movie_rounded,
                                      color: AppColors.primaryLight,
                                      size: 24,
                                    ),
                            ),
                          ),
                          title: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '${item.format.qualityLabel} • ${item.format.extension.toUpperCase()} • ${item.format.formattedSize}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.share_rounded, size: 18),
                                color: AppColors.textSecondary,
                                onPressed: () {
                                  ref.read(downloadTasksProvider.notifier).shareFile(item);
                                },
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert_rounded, size: 18, color: AppColors.textMuted),
                                onSelected: (action) {
                                  if (action == 'delete') {
                                    ref.read(downloadTasksProvider.notifier).removeTask(item.id);
                                  } else if (action == 'info') {
                                    _showFileInfo(context, item);
                                  }
                                },
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'info',
                                    child: Row(
                                      children: [
                                        Icon(Icons.info_outline_rounded, size: 16),
                                        SizedBox(width: 8),
                                        Text('File Info'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.error),
                                        SizedBox(width: 8),
                                        Text('Delete', style: TextStyle(color: AppColors.error)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, MediaFilter filter, int count) {
    final isSelected = _filter == filter;
    return ChoiceChip(
      label: Text('$label ($count)'),
      selected: isSelected,
      onSelected: (_) => setState(() => _filter = filter),
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surface,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        color: isSelected ? Colors.white : AppColors.textSecondary,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isSelected ? AppColors.primary : AppColors.border,
        ),
      ),
    );
  }

  void _showFileInfo(BuildContext context, DownloadTask item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('File Information', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow('Title', item.title),
            _buildInfoRow('Format', '${item.format.qualityLabel} (${item.format.extension.toUpperCase()})'),
            _buildInfoRow('Size', item.format.formattedSize),
            _buildInfoRow('Platform', item.platform.displayName),
            _buildInfoRow('File Path', item.filePath),
            if (item.completedAt != null)
              _buildInfoRow('Date', item.completedAt.toString().substring(0, 16)),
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

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}
