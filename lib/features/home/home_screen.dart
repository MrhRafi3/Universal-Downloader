import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../models/platform_type.dart';
import '../../providers/clipboard_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../widgets/clipboard_banner.dart';
import '../../widgets/platform_chip.dart';
import '../../widgets/url_input_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final ValueChanged<String>? onAnalyzeUrl;
  final bool isLoading;

  const HomeScreen({
    super.key,
    this.onAnalyzeUrl,
    this.isLoading = false,
  });

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _urlController = TextEditingController();
  PlatformType? _detectedPlatform;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(clipboardProvider.notifier).checkClipboard();
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _detectPlatform(String input) {
    final lower = input.toLowerCase();
    setState(() {
      if (lower.contains('youtube.com') || lower.contains('youtu.be')) {
        _detectedPlatform = PlatformType.youtube;
      } else if (lower.contains('instagram.com')) {
        _detectedPlatform = PlatformType.instagram;
      } else if (lower.contains('facebook.com') || lower.contains('fb.watch')) {
        _detectedPlatform = PlatformType.facebook;
      } else if (lower.contains('tiktok.com')) {
        _detectedPlatform = PlatformType.tiktok;
      } else if (lower.contains('twitter.com') || lower.contains('x.com')) {
        _detectedPlatform = PlatformType.twitter;
      } else if (lower.contains('reddit.com') || lower.contains('redd.it')) {
        _detectedPlatform = PlatformType.reddit;
      } else if (lower.contains('vimeo.com')) {
        _detectedPlatform = PlatformType.vimeo;
      } else if (lower.contains('dailymotion.com') || lower.contains('dai.ly')) {
        _detectedPlatform = PlatformType.dailymotion;
      } else if (lower.contains('pinterest.com') || lower.contains('pin.it')) {
        _detectedPlatform = PlatformType.pinterest;
      } else if (lower.endsWith('.mp4') ||
          lower.endsWith('.mp3') ||
          lower.endsWith('.m4a') ||
          lower.endsWith('.mkv') ||
          lower.endsWith('.webm')) {
        _detectedPlatform = PlatformType.direct;
      } else if (lower.startsWith('http://') || lower.startsWith('https://')) {
        _detectedPlatform = PlatformType.generic;
      } else {
        _detectedPlatform = null;
      }
    });
  }

  void _handleSubmit() {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please paste or enter a media URL')),
      );
      return;
    }
    widget.onAnalyzeUrl?.call(url);
  }

  @override
  Widget build(BuildContext context) {
    final clipboardState = ref.watch(clipboardProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.cloud_download_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UNIVERSAL DOWNLOADER',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  'High Speed Media Engine',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded, color: AppColors.textSecondary),
            tooltip: 'Downloads',
            onPressed: () {
              ref.read(navigationIndexProvider.notifier).setIndex(1);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(clipboardProvider.notifier).checkClipboard();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Clipboard suggestion banner
              if (clipboardState.detectedUrl != null && !clipboardState.hasDismissed)
                ClipboardBanner(
                  url: clipboardState.detectedUrl!,
                  onPaste: () {
                    _urlController.text = clipboardState.detectedUrl!;
                    _detectPlatform(clipboardState.detectedUrl!);
                    ref.read(clipboardProvider.notifier).dismiss();
                    _handleSubmit();
                  },
                  onDismiss: () {
                    ref.read(clipboardProvider.notifier).dismiss();
                  },
                ),

              // Main URL Input Card
              UrlInputCard(
                controller: _urlController,
                isLoading: widget.isLoading,
                detectedPlatform: _detectedPlatform,
                onChanged: _detectPlatform,
                onClear: () {
                  _urlController.clear();
                  _detectPlatform('');
                },
                onSubmit: _handleSubmit,
              ),

              const SizedBox(height: 24),

              // Supported Platforms Section
              const Text(
                'SUPPORTED PLATFORMS',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PlatformType.values.map((platform) {
                  final isSelected = _detectedPlatform == platform;
                  return PlatformChip(
                    platform: platform,
                    isSelected: isSelected,
                    onTap: () {
                      // Platform filter or info
                    },
                  );
                }).toList(),
              ),

              const SizedBox(height: 24),

              // Quick Actions / Engine Capabilities
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.bolt_rounded, size: 18, color: AppColors.secondary),
                        SizedBox(width: 8),
                        Text(
                          'Engine Highlights',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildFeatureRow(
                      Icons.hd_rounded,
                      'Ultra-High Quality',
                      'Supports up to 4K 60fps & 1080p stream extraction',
                    ),
                    const SizedBox(height: 10),
                    _buildFeatureRow(
                      Icons.merge_type_rounded,
                      'Embedded FFmpeg Muxer',
                      'Seamlessly merges separate video and audio tracks',
                    ),
                    const SizedBox(height: 10),
                    _buildFeatureRow(
                      Icons.pause_presentation_rounded,
                      'Range Resume & Pause',
                      'Recovers partial downloads upon network interruption',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: AppColors.primaryLight),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
