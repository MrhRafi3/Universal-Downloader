import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/media_format.dart';
import '../../models/media_metadata.dart';
import '../../models/platform_type.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/app_primitives.dart';

class MediaPreviewSheet extends ConsumerStatefulWidget {
  final MediaMetadata metadata;
  final ValueChanged<MediaFormat> onDownloadSelected;

  const MediaPreviewSheet({
    super.key,
    required this.metadata,
    required this.onDownloadSelected,
  });

  @override
  ConsumerState<MediaPreviewSheet> createState() => _MediaPreviewSheetState();
}

class _MediaPreviewSheetState extends ConsumerState<MediaPreviewSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  MediaFormat? _selectedFormat;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final settings = ref.read(settingsProvider);

    if (widget.metadata.videoFormats.isNotEmpty) {
      _selectedFormat = _pickPreferredVideoFormat(
        widget.metadata.videoFormats,
        settings.defaultVideoQuality,
      );
    } else if (widget.metadata.audioFormats.isNotEmpty) {
      _tabController.index = 1;
      _selectedFormat = _pickPreferredAudioFormat(
        widget.metadata.audioFormats,
        settings.defaultAudioFormat,
      );
    }

    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      final currentSettings = ref.read(settingsProvider);
      if (_tabController.index == 0 &&
          widget.metadata.videoFormats.isNotEmpty &&
          (_selectedFormat == null || _selectedFormat!.isAudioOnly)) {
        setState(() {
          _selectedFormat = _pickPreferredVideoFormat(
            widget.metadata.videoFormats,
            currentSettings.defaultVideoQuality,
          );
        });
      } else if (_tabController.index == 1 &&
          widget.metadata.audioFormats.isNotEmpty &&
          (_selectedFormat == null || !_selectedFormat!.isAudioOnly)) {
        setState(() {
          _selectedFormat = _pickPreferredAudioFormat(
            widget.metadata.audioFormats,
            currentSettings.defaultAudioFormat,
          );
        });
      }
    });
  }

  MediaFormat _pickPreferredVideoFormat(List<MediaFormat> formats, String preference) {
    final targetMatch = RegExp(r'(\d{3,4})p').firstMatch(preference);
    if (targetMatch != null) {
      final targetHeight = int.tryParse(targetMatch.group(1)!);
      if (targetHeight != null) {
        final exact = formats.where((f) => f.height == targetHeight).toList();
        if (exact.isNotEmpty) return exact.first;
      }
    }
    return formats.first;
  }

  MediaFormat _pickPreferredAudioFormat(List<MediaFormat> formats, String preference) {
    final prefLower = preference.toLowerCase();
    if (prefLower != 'original') {
      final exact = formats.where((f) => f.extension.toLowerCase() == prefLower).toList();
      if (exact.isNotEmpty) return exact.first;
    }
    return formats.first;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isInProgress = widget.metadata.platform.isInProgress;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        border: Border(top: BorderSide(color: tokens.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.sm),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: tokens.borderStrong,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: Container(
                        width: 112,
                        height: 68,
                        color: tokens.surfaceElevated,
                        child: widget.metadata.thumbnailUrl != null
                            ? Image.network(
                                widget.metadata.thumbnailUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Icon(
                                  widget.metadata.platform.icon,
                                  color: widget.metadata.platform.brandColor,
                                  size: 28,
                                ),
                              )
                            : Icon(
                                widget.metadata.platform.icon,
                                color: widget.metadata.platform.brandColor,
                                size: 28,
                              ),
                      ),
                    ),
                    if (widget.metadata.formattedDuration.isNotEmpty)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withAlpha(190),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            widget.metadata.formattedDuration,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.metadata.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            widget.metadata.platform.icon,
                            size: 14,
                            color: widget.metadata.platform.brandColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            widget.metadata.platform.displayName,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: widget.metadata.platform.brandColor,
                            ),
                          ),
                        ],
                      ),
                      if (widget.metadata.author != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.metadata.author!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.sm),

          Container(
            margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: tokens.surfaceElevated,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: tokens.border),
            ),
            child: TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelColor: Colors.white,
              unselectedLabelColor: tokens.textMuted,
              indicator: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    tokens.primaryGradientStart,
                    tokens.primaryGradientEnd,
                  ],
                ),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              tabs: [
                Tab(
                  height: 38,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.videocam_rounded, size: 17),
                      const SizedBox(width: 6),
                      Text('Video (${widget.metadata.videoFormats.length})'),
                    ],
                  ),
                ),
                Tab(
                  height: 38,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.audiotrack_rounded, size: 17),
                      const SizedBox(width: 6),
                      Text('Audio (${widget.metadata.audioFormats.length})'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildFormatList(widget.metadata.videoFormats, isVideo: true),
                _buildFormatList(widget.metadata.audioFormats, isVideo: false),
              ],
            ),
          ),

          if (isInProgress)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                0,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: tokens.warning.withAlpha(22),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: tokens.warning.withAlpha(80)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 18, color: tokens.warning),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        PlatformType.instagramInProgressMessage,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          Container(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.md + MediaQuery.of(context).padding.bottom,
            ),
            decoration: BoxDecoration(
              color: tokens.surfaceElevated,
              border: Border(top: BorderSide(color: tokens.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Selected Format',
                        style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _selectedFormat != null
                            ? '${_selectedFormat!.qualityLabel} • ${_selectedFormat!.extension.toUpperCase()} • ${_selectedFormat!.formattedSize}'
                            : 'Select a format',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleSmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                SizedBox(
                  width: 150,
                  child: AppGradientButton(
                    label: 'Download',
                    icon: Icons.download_rounded,
                    height: 46,
                    onPressed: (_selectedFormat != null && !isInProgress)
                        ? () {
                            Navigator.of(context).pop();
                            widget.onDownloadSelected(_selectedFormat!);
                          }
                        : null,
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
    final tokens = context.tokens;

    if (formats.isEmpty) {
      return AppEmptyState(
        icon: isVideo ? Icons.videocam_off_rounded : Icons.music_off_rounded,
        title: isVideo ? 'No video formats' : 'No audio formats',
        subtitle: isVideo
            ? 'Try the Audio tab for audio-only streams'
            : 'No standalone audio streams available',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.md,
      ),
      itemCount: formats.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final format = formats[index];
        final isSelected = _selectedFormat == format;

        return Material(
          color: isSelected
              ? tokens.primary.withAlpha(24)
              : tokens.surfaceElevated,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(
              color: isSelected ? tokens.primary : tokens.border,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _selectedFormat = format),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10,
              ),
              child: Row(
                children: [
                  Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: isSelected ? tokens.primary : tokens.textMuted,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              format.qualityLabel,
                              style: context.textTheme.titleSmall?.copyWith(
                                color: isSelected ? tokens.primarySoft : tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            AppStatusPill(
                              label: format.extension.toUpperCase(),
                              color: tokens.textSecondary,
                            ),
                            if (format.requiresMuxing) ...[
                              const SizedBox(width: 6),
                              AppStatusPill(
                                label: 'HD Muxed',
                                color: tokens.info,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          format.formattedSize,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: tokens.textMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
