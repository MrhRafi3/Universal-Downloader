import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/download_task.dart';
import '../../models/platform_type.dart';
import '../../providers/clipboard_provider.dart';
import '../../providers/download_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/extraction/platform_detector.dart';
import '../../widgets/app_primitives.dart';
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
  String? _validationError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(settingsProvider).clipboardAutoDetect) {
        ref.read(clipboardProvider.notifier).checkClipboard();
      }
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _onUrlChanged(String input) {
    final trimmed = input.trim();
    setState(() {
      _validationError = null;
      if (PlatformDetector.isValidUrl(trimmed)) {
        _detectedPlatform = PlatformDetector.detectPlatform(trimmed);
      } else {
        _detectedPlatform = null;
      }
    });
  }

  void _showInstagramInProgressSnackBar() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(PlatformType.instagramInProgressMessage),
      ),
    );
  }

  void _handleSubmit() {
    FocusScope.of(context).unfocus();
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      setState(() => _validationError = 'Please enter or paste a media link');
      return;
    }
    if (!PlatformDetector.isValidUrl(url)) {
      setState(() => _validationError = 'Enter a valid http:// or https:// URL');
      return;
    }
    final platform = PlatformDetector.detectPlatform(url);
    if (platform == null) {
      setState(() {
        _validationError =
            'Supported sources: YouTube, Facebook, Instagram, or direct media files';
      });
      return;
    }
    if (platform.isInProgress) {
      _showInstagramInProgressSnackBar();
      return;
    }
    setState(() => _validationError = null);
    widget.onAnalyzeUrl?.call(url);
  }

  void _showPlatformInfo(BuildContext context, PlatformType platform) {
    final tokens = context.tokens;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            AppPlatformBadge(platform: platform, size: 24),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(platform.displayName, style: context.textTheme.titleMedium),
            ),
            if (platform.isBeta) ...[
              const SizedBox(width: 8),
              const AppBetaBadge(label: 'Beta'),
            ],
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppStatusPill(
              label: platform.isInProgress
                  ? 'In Progress'
                  : (platform.isDirectlySupported
                      ? 'On-device & Backend'
                      : 'Requires Backend Engine'),
              color: platform.isInProgress
                  ? tokens.warning
                  : (platform.isDirectlySupported ? tokens.success : tokens.warning),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              platform.supportStatusDescription,
              style: context.textTheme.bodySmall?.copyWith(
                height: 1.45,
                color: tokens.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAllSourcesSheet(BuildContext context) {
    final tokens = context.tokens;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
          border: Border(top: BorderSide(color: tokens.border)),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.xl,
          AppSpacing.xl + MediaQuery.of(ctx).padding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: tokens.borderStrong,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Supported Sources', style: context.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final platform in PlatformType.values) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppSurfaceCard(
                  borderRadius: AppRadius.lg,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppPlatformBadge(platform: platform, size: 26),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  platform.displayName,
                                  style: context.textTheme.titleSmall,
                                ),
                                if (platform.isBeta) ...[
                                  const SizedBox(width: 6),
                                  const AppBetaBadge(label: 'Beta'),
                                ],
                                const Spacer(),
                                AppStatusPill(
                                  label: platform.statusLabel,
                                  color: platform.isInProgress
                                      ? tokens.warning
                                      : tokens.success,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              platform.supportStatusDescription,
                              style: context.textTheme.bodySmall?.copyWith(
                                color: tokens.textMuted,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final clipboardState = ref.watch(clipboardProvider);
    final clipboardEnabled =
        ref.watch(settingsProvider.select((s) => s.clipboardAutoDetect));
    final recentTasks = ref.watch(downloadTasksProvider).take(3).toList();

    final showClipboardBanner = clipboardEnabled &&
        clipboardState.detectedUrl != null &&
        !clipboardState.hasDismissed;

    final clipboardPlatform = showClipboardBanner
        ? PlatformDetector.detectPlatform(clipboardState.detectedUrl!)
        : null;
    final isClipboardBetaDisabled = clipboardPlatform?.isInProgress ?? false;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: tokens.background,
        body: AppAtmosphericBackground(
          child: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: () async {
                if (ref.read(settingsProvider).clipboardAutoDetect) {
                  await ref.read(clipboardProvider.notifier).checkClipboard();
                }
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                child: AppResponsiveContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HeroHeader(
                        onSettingsTap: () {
                          FocusScope.of(context).unfocus();
                          ref.read(navigationIndexProvider.notifier).setIndex(3);
                        },
                      ),

                      const SizedBox(height: AppSpacing.xl),

                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: showClipboardBanner
                            ? ClipboardBanner(
                                url: clipboardState.detectedUrl!,
                                isBetaDisabled: isClipboardBetaDisabled,
                                onPaste: () {
                                  _urlController.text = clipboardState.detectedUrl!;
                                  _onUrlChanged(clipboardState.detectedUrl!);
                                  ref.read(clipboardProvider.notifier).dismiss();
                                  if (isClipboardBetaDisabled) {
                                    _showInstagramInProgressSnackBar();
                                  } else {
                                    _handleSubmit();
                                  }
                                },
                                onDismiss: () {
                                  ref.read(clipboardProvider.notifier).dismiss();
                                },
                              )
                            : const SizedBox.shrink(),
                      ),

                      UrlInputCard(
                        controller: _urlController,
                        isLoading: widget.isLoading,
                        detectedPlatform: _detectedPlatform,
                        validationError: _validationError,
                        onChanged: _onUrlChanged,
                        onClear: () {
                          _urlController.clear();
                          _onUrlChanged('');
                        },
                        onSubmit: _handleSubmit,
                      ),

                      const SizedBox(height: AppSpacing.xxl),

                      AppSectionHeader(
                        title: 'Supported Sources',
                        icon: Icons.local_fire_department_rounded,
                        trailing: TextButton(
                          onPressed: () => _showAllSourcesSheet(context),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'See all',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.primarySoft,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 14,
                                color: tokens.primarySoft,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: PlatformType.values.map((platform) {
                          return PlatformChip(
                            platform: platform,
                            isSelected: _detectedPlatform == platform,
                            onTap: () => _showPlatformInfo(context, platform),
                          );
                        }).toList(),
                      ),

                      if (recentTasks.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xxl),
                        AppSectionHeader(
                          title: 'Recent Activity',
                          icon: Icons.schedule_rounded,
                          trailing: TextButton(
                            onPressed: () {
                              ref.read(navigationIndexProvider.notifier).setIndex(1);
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'See all',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.primarySoft,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 14,
                                  color: tokens.primarySoft,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppSurfaceCard(
                          borderRadius: AppRadius.xl,
                          child: Column(
                            children: [
                              for (var i = 0; i < recentTasks.length; i++) ...[
                                if (i > 0) const Divider(height: 1),
                                _RecentTaskRow(task: recentTasks[i]),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  final VoidCallback onSettingsTap;

  const _HeroHeader({required this.onSettingsTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Align(
          alignment: Alignment.topRight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.surface.withAlpha(220),
              shape: BoxShape.circle,
              border: Border.all(color: tokens.border),
              boxShadow: [
                BoxShadow(
                  color: tokens.cardShadow,
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: IconButton(
              onPressed: onSettingsTap,
              tooltip: 'Settings',
              icon: Icon(
                Icons.settings_outlined,
                size: 20,
                color: tokens.textSecondary,
              ),
            ),
          ),
        ),
        Column(
          children: [
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tokens.primary.withAlpha(18),
              ),
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    colors: [
                      tokens.primaryGradientStart,
                      tokens.primaryGradientEnd,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: tokens.primary.withAlpha(90),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.download_rounded,
                  size: 30,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Universal Downloader',
              textAlign: TextAlign.center,
              style: context.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Download anything, anywhere ✨',
              textAlign: TextAlign.center,
              style: context.textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RecentTaskRow extends ConsumerWidget {
  final DownloadTask task;

  const _RecentTaskRow({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final isDone = task.status == DownloadStatus.completed;

    return InkWell(
      onTap: () {
        if (isDone) {
          ref.read(downloadTasksProvider.notifier).openFile(task);
        } else {
          ref.read(navigationIndexProvider.notifier).setIndex(1);
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 11,
        ),
        child: Row(
          children: [
            AppPlatformBadge(platform: task.platform, size: 28),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleSmall?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${task.status.displayName} • ${task.format.qualityLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: tokens.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: tokens.pillHighlight,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isDone ? Icons.play_arrow_rounded : Icons.chevron_right_rounded,
                size: 19,
                color: tokens.primary,
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert_rounded,
                size: 19,
                color: tokens.textMuted,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onSelected: (value) {
                if (value == 'open' && isDone) {
                  ref.read(downloadTasksProvider.notifier).openFile(task);
                } else if (value == 'share' && isDone) {
                  ref.read(downloadTasksProvider.notifier).shareFile(task);
                } else if (value == 'downloads') {
                  ref.read(navigationIndexProvider.notifier).setIndex(1);
                }
              },
              itemBuilder: (context) => [
                if (isDone) ...[
                  const PopupMenuItem(value: 'open', child: Text('Open')),
                  const PopupMenuItem(value: 'share', child: Text('Share')),
                ],
                const PopupMenuItem(
                  value: 'downloads',
                  child: Text('View in Downloads'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
