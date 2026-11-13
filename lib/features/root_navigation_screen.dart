import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../core/constants/app_colors.dart';
import '../core/errors/app_exceptions.dart';
import '../models/download_task.dart';
import '../models/media_format.dart';
import '../models/media_metadata.dart';
import '../providers/download_provider.dart';
import '../providers/navigation_provider.dart';
import '../services/extraction/extractor_registry.dart';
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
      ref.read(downloadTasksProvider.notifier).loadFromDatabase();
    });
  }

  void _initShareIntent() {
    // For sharing or opening URLs while app is in memory
    _intentSub = ReceiveSharingIntent.instance.getMediaStream().listen((value) {
      if (value.isNotEmpty) {
        final path = value.first.path;
        if (path.startsWith('http://') || path.startsWith('https://')) {
          _handleIncomingUrl(path);
        }
      }
    }, onError: (_) {});

    // For sharing or opening URLs when app is launched from closed state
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
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to process URL: $e'),
            backgroundColor: AppColors.error,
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
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F\x7F]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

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
    Directory downloadDir;
    try {
      final extDir = await getExternalStorageDirectory();
      if (extDir != null && await extDir.exists()) {
        downloadDir = extDir;
      } else {
        downloadDir = await getApplicationDocumentsDirectory();
      }
    } catch (_) {
      downloadDir = await getApplicationDocumentsDirectory();
    }

    final tempDir = await getTemporaryDirectory();

    final sanitizedTitle = _sanitizeFileName(metadata.title);
    final targetPath = '${downloadDir.path}/$sanitizedTitle.${format.extension}';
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
    ref.read(navigationIndexProvider.notifier).setIndex(1); // Switch to downloads tab

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Started download: ${metadata.title}'),
          action: SnackBarAction(
            label: 'View',
            textColor: AppColors.primaryLight,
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

    return Scaffold(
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (index) {
          ref.read(navigationIndexProvider.notifier).setIndex(index);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: activeCount > 0,
              label: Text('$activeCount'),
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.download_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: activeCount > 0,
              label: Text('$activeCount'),
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.download_rounded),
            ),
            label: 'Downloads',
          ),
          const NavigationDestination(
            icon: Icon(Icons.video_library_outlined),
            selectedIcon: Icon(Icons.video_library_rounded),
            label: 'Library',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
