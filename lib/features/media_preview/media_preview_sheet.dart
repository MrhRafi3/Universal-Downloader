import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../models/media_format.dart';
import '../../models/media_metadata.dart';

class MediaPreviewSheet extends StatefulWidget {
  final MediaMetadata metadata;
  final ValueChanged<MediaFormat> onDownloadSelected;

  const MediaPreviewSheet({
    super.key,
    required this.metadata,
    required this.onDownloadSelected,
  });

  @override
  State<MediaPreviewSheet> createState() => _MediaPreviewSheetState();
}

class _MediaPreviewSheetState extends State<MediaPreviewSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  MediaFormat? _selectedFormat;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    if (widget.metadata.videoFormats.isNotEmpty) {
      _selectedFormat = widget.metadata.videoFormats.first;
    } else if (widget.metadata.audioFormats.isNotEmpty) {
      _selectedFormat = widget.metadata.audioFormats.first;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header with media info
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 80,
                    height: 80,
                    color: AppColors.surfaceElevated,
                    child: widget.metadata.thumbnailUrl != null
                        ? Image.network(
                            widget.metadata.thumbnailUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Icon(
                              widget.metadata.platform.icon,
                              color: widget.metadata.platform.brandColor,
                              size: 32,
                            ),
                          )
                        : Icon(
                            widget.metadata.platform.icon,
                            color: widget.metadata.platform.brandColor,
                            size: 32,
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.metadata.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            widget.metadata.platform.icon,
                            size: 14,
                            color: widget.metadata.platform.brandColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.metadata.platform.displayName,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: widget.metadata.platform.brandColor,
                            ),
                          ),
                          if (widget.metadata.formattedDuration.isNotEmpty) ...[
                            const Text(
                              ' • ',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                            Text(
                              widget.metadata.formattedDuration,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (widget.metadata.author != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.metadata.author!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Video / Audio Tab Bar
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              indicatorColor: AppColors.primary,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelColor: Colors.white,
              unselectedLabelColor: AppColors.textMuted,
              labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              indicator: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              tabs: [
                Tab(
                  icon: const Icon(Icons.videocam_rounded, size: 18),
                  text: 'Video (${widget.metadata.videoFormats.length})',
                ),
                Tab(
                  icon: const Icon(Icons.audiotrack_rounded, size: 18),
                  text: 'Audio (${widget.metadata.audioFormats.length})',
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Format selection lists
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildFormatList(widget.metadata.videoFormats, isVideo: true),
                _buildFormatList(widget.metadata.audioFormats, isVideo: false),
              ],
            ),
          ),

          // Download CTA bar
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              12 + MediaQuery.of(context).padding.bottom,
            ),
            decoration: const BoxDecoration(
              color: AppColors.surfaceElevated,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Selected Format',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                      Text(
                        _selectedFormat != null
                            ? '${_selectedFormat!.qualityLabel} (${_selectedFormat!.extension.toUpperCase()}) • ${_selectedFormat!.formattedSize}'
                            : 'Select a format',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _selectedFormat != null
                      ? () {
                          Navigator.of(context).pop();
                          widget.onDownloadSelected(_selectedFormat!);
                        }
                      : null,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Download'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormatList(List<MediaFormat> formats, {required bool isVideo}) {
    if (formats.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isVideo ? Icons.videocam_off_rounded : Icons.music_off_rounded,
              size: 40,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 8),
            Text(
              isVideo ? 'No video formats available' : 'No audio formats available',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      itemCount: formats.length,
      itemBuilder: (context, index) {
        final format = formats[index];
        final isSelected = _selectedFormat == format;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: isSelected
                ? AppColors.primary.withAlpha(35)
                : AppColors.surfaceElevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: isSelected ? AppColors.primary : AppColors.border,
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              dense: true,
              onTap: () => setState(() => _selectedFormat = format),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary.withAlpha(50)
                      : AppColors.surfaceHighlight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isVideo ? Icons.hd_rounded : Icons.graphic_eq_rounded,
                  size: 20,
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                ),
              ),
              title: Row(
                children: [
                  Text(
                    format.qualityLabel,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHighlight,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      format.extension.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  if (format.requiresMuxing) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withAlpha(40),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'HD Merged',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondaryLight,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              subtitle: Text(
                format.formattedSize,
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              trailing: Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
                size: 22,
              ),
            ),
          ),
        );
      },
    );
  }
}
