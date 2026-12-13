import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../core/errors/app_exceptions.dart';
import '../core/theme/app_tokens.dart';
import '../models/download_task.dart';
import '../models/media_format.dart';
import '../models/media_metadata.dart';
import '../models/platform_type.dart';
import '../providers/download_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/settings_provider.dart';
import '../services/extraction/extractor_registry.dart';
import '../services/extraction/platform_detector.dart';
import 'downloads/downloads_screen.dart';
import 'home/home_screen.dart';
import 'library/library_screen.dart';
import 'media_preview/media_preview_sheet.dart';
import 'settings/settings_screen.dart';

class RootNavigationScreen extends ConsumerStatefulWidget {
  const RootNavigationScreen({super.key});

  @override
  ConsumerState<RootNavigationScreen> createState() => _RootNavigationScreenState();
}

class _RootNavigationScreenState extends ConsumerState<RootNavigationScreen> {
  StreamSubscription? _intentSub;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initShareIntent();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(settingsProvider.notifier).loadSettings();
      ref.read(downloadTasksProvider.notifier).loadFromDatabase();
    });
  }

  void _initShareIntent() {
    _intentSub = ReceiveSharingIntent.instance.getMediaStream().listen((value) {
      if (value.isNotEmpty) {
        final path = value.first.path;
        if (path.startsWith('http://') || path.startsWith('https://')) {
          _handleIncomingUrl(path);
        }
      }
    }, onError: (_) {});

    ReceiveSharingIntent.instance.getInitialMedia().then((value) {
      if (value.isNotEmpty) {
        final path = value.first.path;
        if (path.startsWith('http://') || path.startsWith('https://')) {
          _handleIncomingUrl(path);
        }
      }
      ReceiveSharingIntent.instance.reset();
    });
  }

  @override
  void dispose() {
    _intentSub?.cancel();
    super.dispose();
  }

  void _handleIncomingUrl(String url) {
    ref.read(navigationIndexProvider.notifier).setIndex(0);
    _analyzeUrl(url);
  }

  Future<void> _analyzeUrl(String url) async {
    final platform = PlatformDetector.detectPlatform(url);
    if (platform != null && platform.isInProgress) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(PlatformType.instagramInProgressMessage),
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);
    try {
      final registry = ref.read(extractorRegistryProvider);
      final metadata = await registry.extract(url);

      if (mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (ctx) => MediaPreviewSheet(
            metadata: metadata,
            onDownloadSelected: (format) {
              _startDownload(metadata, format);
            },
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: context.tokens.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to process URL: $e'),
            backgroundColor: context.tokens.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _sanitizeFileName(String input) {
    var sanitized = input
        .replaceAll('..', '_')
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F\x7F]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    while (sanitized.startsWith('.') || sanitized.startsWith('_')) {
      sanitized = sanitized.substring(1).trim();
    }
    while (sanitized.endsWith('.') || sanitized.endsWith(' ') || sanitized.endsWith('_')) {
      sanitized = sanitized.substring(0, sanitized.length - 1).trim();
    }

    if (sanitized.length > 80) {
      sanitized = sanitized.substring(0, 80).trim();
    }

    if (sanitized.isEmpty) {
      sanitized = 'media_${DateTime.now().millisecondsSinceEpoch}';
    }
    return sanitized;
  }

  String _getUniqueFilePath(String targetPath) {
    var file = File(targetPath);
    if (!file.existsSync()) return targetPath;

    final dir = file.parent.path;
    final ext = file.path.contains('.') ? '.${file.path.split('.').last}' : '';
    final nameWithoutExt = file.path.contains('.')
        ? file.path.substring(file.path.lastIndexOf('/') + 1, file.path.lastIndexOf('.'))
        : file.path.substring(file.path.lastIndexOf('/') + 1);

    int counter = 1;
    while (file.existsSync()) {
      file = File('$dir/$nameWithoutExt ($counter)$ext');
      counter++;
    }
    return file.path;
  }

  Future<void> _startDownload(MediaMetadata metadata, MediaFormat format) async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final stagingDir = Directory('${appDocDir.path}/staging');
    if (!await stagingDir.exists()) {
      await stagingDir.create(recursive: true);
    }

    final tempDir = await getTemporaryDirectory();

    final sanitizedTitle = _sanitizeFileName(metadata.title);
    final targetPath = '${stagingDir.path}/$sanitizedTitle.${format.extension}';
    final finalPath = _getUniqueFilePath(targetPath);
    final tempPath = '${tempDir.path}/${metadata.id}_${DateTime.now().millisecondsSinceEpoch}.${format.extension}.part';

    final task = DownloadTask(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      url: metadata.originalUrl,
      title: metadata.title,
      platform: metadata.platform,
      thumbnailUrl: metadata.thumbnailUrl,
      format: format,
      filePath: finalPath,
      tempPath: tempPath,
      status: DownloadStatus.queued,
      progress: 0.0,
      downloadedBytes: 0,
      totalBytes: format.filesize ?? 0,
      createdAt: DateTime.now(),
    );

    await ref.read(downloadQueueManagerProvider).enqueueTask(task);
    ref.read(navigationIndexProvider.notifier).setIndex(1);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Queued: ${metadata.title}'),
          action: SnackBarAction(
            label: 'View',
            textColor: context.tokens.primarySoft,
            onPressed: () {
              ref.read(navigationIndexProvider.notifier).setIndex(1);
            },
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(navigationIndexProvider);
    final tasks = ref.watch(downloadTasksProvider);
    final activeCount = tasks.where((t) => t.status.isActive).length;
    final tokens = context.tokens;

    return PopScope(
      canPop: currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (currentIndex != 0) {
          FocusScope.of(context).unfocus();
          ref.read(navigationIndexProvider.notifier).setIndex(0);
        }
      },
      child: Scaffold(
        backgroundColor: tokens.background,
        body: IndexedStack(
          index: currentIndex,
          children: [
            HomeScreen(
              isLoading: _isLoading,
              onAnalyzeUrl: _analyzeUrl,
            ),
            const DownloadsScreen(),
            const LibraryScreen(),
            const SettingsScreen(),
          ],
        ),
        bottomNavigationBar: _FloatingPillNavBar(
          currentIndex: currentIndex,
          activeCount: activeCount,
          onSelect: (index) {
            FocusScope.of(context).unfocus();
            ref.read(navigationIndexProvider.notifier).setIndex(index);
          },
        ),
      ),
    );
  }
}

class _FloatingPillNavBar extends StatelessWidget {
  final int currentIndex;
  final int activeCount;
  final ValueChanged<int> onSelect;

  const _FloatingPillNavBar({
    required this.currentIndex,
    required this.activeCount,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.navSurface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: tokens.border),
            boxShadow: [
              BoxShadow(
                color: tokens.cardShadow,
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: SizedBox(
            height: 66,
            child: Row(
              children: [
                _NavPillItem(
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_rounded,
                  label: 'Home',
                  isSelected: currentIndex == 0,
                  onTap: () => onSelect(0),
                ),
                _NavPillItem(
                  icon: Icons.download_outlined,
                  selectedIcon: Icons.download_rounded,
                  label: 'Downloads',
                  isSelected: currentIndex == 1,
                  badgeCount: activeCount,
                  onTap: () => onSelect(1),
                ),
                _NavPillItem(
                  icon: Icons.video_library_outlined,
                  selectedIcon: Icons.video_library_rounded,
                  label: 'Library',
                  isSelected: currentIndex == 2,
                  onTap: () => onSelect(2),
                ),
                _NavPillItem(
                  icon: Icons.settings_outlined,
                  selectedIcon: Icons.settings_rounded,
                  label: 'Settings',
                  isSelected: currentIndex == 3,
                  onTap: () => onSelect(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavPillItem extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool isSelected;
  final int badgeCount;
  final VoidCallback onTap;

  const _NavPillItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.isSelected,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final iconWidget = Icon(
      isSelected ? selectedIcon : icon,
      size: 21,
      color: isSelected
          ? (isDark ? Colors.white : tokens.primary)
          : tokens.textMuted,
    );

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  gradient: isSelected && isDark
                      ? LinearGradient(
                          colors: [
                            tokens.primaryGradientStart,
                            tokens.primaryGradientEnd,
                          ],
                        )
                      : null,
                  color: isSelected && !isDark
                      ? tokens.pillHighlight
                      : Colors.transparent,
                  boxShadow: isSelected && isDark
                      ? [
                          BoxShadow(
                            color: tokens.primary.withAlpha(80),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: badgeCount > 0
                    ? Badge(
                        label: Text('$badgeCount'),
                        backgroundColor: tokens.primary,
                        child: iconWidget,
                      )
                    : iconWidget,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? (isDark ? Colors.white : tokens.primary)
                      : tokens.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
