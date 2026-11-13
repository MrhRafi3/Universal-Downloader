import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../core/constants/app_colors.dart';
import '../models/download_task.dart';
import '../models/media_format.dart';
import '../models/media_metadata.dart';
import '../models/platform_type.dart';
import '../providers/download_provider.dart';
import '../providers/navigation_provider.dart';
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
      // In Phase 02, generate real sample structure based on URL platform
      // In Phase 03, this calls the extractor registry service
      await Future.delayed(const Duration(milliseconds: 600));

      final platform = _detectPlatform(url);
      final sampleMetadata = MediaMetadata(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        originalUrl: url,
        title: 'Sample Extracted Media (${platform.displayName})',
        platform: platform,
        author: 'Content Creator',
        duration: const Duration(minutes: 3, seconds: 45),
        thumbnailUrl: null,
        videoFormats: [
          MediaFormat(
            formatId: '1080p',
            qualityLabel: '1080p Full HD',
            extension: 'mp4',
            filesize: 68 * 1024 * 1024,
            width: 1920,
            height: 1080,
            hasAudio: true,
            hasVideo: true,
            requiresMuxing: true,
            url: url,
          ),
          MediaFormat(
            formatId: '720p',
            qualityLabel: '720p HD',
            extension: 'mp4',
            filesize: 35 * 1024 * 1024,
            width: 1280,
            height: 720,
            hasAudio: true,
            hasVideo: true,
            url: url,
          ),
          MediaFormat(
            formatId: '480p',
            qualityLabel: '480p SD',
            extension: 'mp4',
            filesize: 18 * 1024 * 1024,
            width: 854,
            height: 480,
            hasAudio: true,
            hasVideo: true,
            url: url,
          ),
        ],
        audioFormats: [
          MediaFormat(
            formatId: 'audio-high',
            qualityLabel: '320 kbps (High Quality)',
            extension: 'mp3',
            filesize: 8 * 1024 * 1024,
            bitrate: 320,
            hasAudio: true,
            hasVideo: false,
            isAudioOnly: true,
            url: url,
          ),
          MediaFormat(
            formatId: 'audio-standard',
            qualityLabel: '128 kbps (Standard)',
            extension: 'm4a',
            filesize: 3 * 1024 * 1024,
            bitrate: 128,
            hasAudio: true,
            hasVideo: false,
            isAudioOnly: true,
            url: url,
          ),
        ],
        extractedAt: DateTime.now(),
      );

      if (mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (ctx) => MediaPreviewSheet(
            metadata: sampleMetadata,
            onDownloadSelected: (format) {
              _startDownload(sampleMetadata, format);
            },
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  PlatformType _detectPlatform(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('youtube.com') || lower.contains('youtu.be')) return PlatformType.youtube;
    if (lower.contains('instagram.com')) return PlatformType.instagram;
    if (lower.contains('facebook.com') || lower.contains('fb.watch')) return PlatformType.facebook;
    if (lower.contains('tiktok.com')) return PlatformType.tiktok;
    if (lower.contains('twitter.com') || lower.contains('x.com')) return PlatformType.twitter;
    if (lower.contains('reddit.com') || lower.contains('redd.it')) return PlatformType.reddit;
    if (lower.contains('vimeo.com')) return PlatformType.vimeo;
    if (lower.contains('dailymotion.com') || lower.contains('dai.ly')) return PlatformType.dailymotion;
    if (lower.contains('pinterest.com') || lower.contains('pin.it')) return PlatformType.pinterest;
    if (lower.endsWith('.mp4') || lower.endsWith('.mp3') || lower.endsWith('.m4a')) return PlatformType.direct;
    return PlatformType.generic;
  }

  void _startDownload(MediaMetadata metadata, MediaFormat format) {
    final task = DownloadTask(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      url: metadata.originalUrl,
      title: metadata.title,
      platform: metadata.platform,
      thumbnailUrl: metadata.thumbnailUrl,
      format: format,
      filePath: '/storage/emulated/0/Download/${metadata.title}.${format.extension}',
      tempPath: '/data/user/0/com.antigravity.downloader.downloader_app/cache/temp_${DateTime.now().millisecondsSinceEpoch}.${format.extension}',
      status: DownloadStatus.downloading,
      progress: 0.25,
      downloadedBytes: (format.filesize ?? 20000000) ~/ 4,
      totalBytes: format.filesize ?? 20000000,
      speedBytesPerSec: 3.5 * 1024 * 1024,
      etaSeconds: 15,
      createdAt: DateTime.now(),
    );

    ref.read(downloadTasksProvider.notifier).addTask(task);
    ref.read(navigationIndexProvider.notifier).setIndex(1); // Switch to downloads tab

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
