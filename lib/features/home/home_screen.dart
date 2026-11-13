import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../models/platform_type.dart';
import '../../providers/clipboard_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../services/extraction/platform_detector.dart';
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
    setState(() {
      if (PlatformDetector.isValidUrl(input)) {
        _detectedPlatform = PlatformDetector.detectPlatform(input);
      } else {
        _detectedPlatform = null;
      }
    });
  }

  void _showPlatformInfo(BuildContext context, PlatformType platform) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Row(
          children: [
            Icon(platform.icon, color: platform.brandColor, size: 24),
            const SizedBox(width: 10),
            Text(
              platform.displayName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: platform.isDirectlySupported
                    ? AppColors.success.withAlpha(40)
                    : AppColors.warning.withAlpha(40),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                platform.isDirectlySupported
                    ? 'Direct Download Supported'
                    : 'Access Restricted / Login Required',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: platform.isDirectlySupported
                      ? AppColors.success
                      : AppColors.warning,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              platform.supportStatusDescription,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close', style: TextStyle(color: AppColors.primaryLight)),
          ),
        ],
      ),
    );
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
                    onTap: () => _showPlatformInfo(context, platform),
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
