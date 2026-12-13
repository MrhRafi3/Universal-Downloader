import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_tokens.dart';
import '../models/platform_type.dart';
import 'app_primitives.dart';

class UrlInputCard extends StatelessWidget {
  final TextEditingController controller;
  final bool isLoading;
  final PlatformType? detectedPlatform;
  final String? validationError;
  final VoidCallback onSubmit;
  final VoidCallback onClear;
  final ValueChanged<String> onChanged;

  const UrlInputCard({
    super.key,
    required this.controller,
    required this.isLoading,
    this.detectedPlatform,
    this.validationError,
    required this.onSubmit,
    required this.onClear,
    required this.onChanged,
  });

  Future<void> _handlePaste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) {
      controller.text = text;
      onChanged(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final hasText = controller.text.trim().isNotEmpty;
    final isInProgressPlatform = detectedPlatform?.isInProgress ?? false;
    final headerColor = detectedPlatform?.brandColor ?? tokens.primary;

    return AppSurfaceCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderColor: validationError != null
          ? tokens.error.withAlpha(140)
          : isInProgressPlatform
              ? tokens.warning.withAlpha(115)
              : (detectedPlatform != null ? headerColor.withAlpha(110) : tokens.border),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: detectedPlatform != null
                      ? headerColor.withAlpha(26)
                      : tokens.pillHighlight,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: detectedPlatform != null
                    ? AppPlatformBadge(platform: detectedPlatform!, size: 22)
                    : Icon(
                        Icons.link_rounded,
                        size: 21,
                        color: tokens.primary,
                      ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            detectedPlatform != null
                                ? detectedPlatform!.displayName
                                : 'Paste Media Link',
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.titleSmall?.copyWith(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (detectedPlatform?.isBeta ?? false) ...[
                          const SizedBox(width: 6),
                          const AppBetaBadge(label: 'Beta'),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detectedPlatform != null
                          ? (isInProgressPlatform ? 'In Progress' : 'Ready to analyze')
                          : 'YouTube, Facebook, Instagram, or direct MP4/MP3',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: isInProgressPlatform ? tokens.warning : tokens.textMuted,
                        fontWeight: isInProgressPlatform ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasText)
                IconButton(
                  onPressed: isLoading ? null : onClear,
                  icon: Icon(Icons.close_rounded, size: 19, color: tokens.textMuted),
                  tooltip: 'Clear link',
                ),
              const SizedBox(width: 2),
              Material(
                color: tokens.pillHighlight,
                borderRadius: BorderRadius.circular(AppRadius.md),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: isLoading ? null : _handlePaste,
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.content_paste_rounded,
                      size: 19,
                      color: tokens.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: controller,
            enabled: !isLoading,
            onChanged: onChanged,
            onSubmitted: (_) {
              if (!isInProgressPlatform) onSubmit();
            },
            textInputAction: TextInputAction.go,
            keyboardType: TextInputType.url,
            autocorrect: false,
            style: context.textTheme.bodyMedium,
            decoration: InputDecoration(
              hintText: 'https://youtube.com/watch?v=...',
              errorText: validationError,
              prefixIcon: Icon(
                Icons.play_arrow_outlined,
                size: 21,
                color: tokens.primary,
              ),
              filled: true,
              fillColor: tokens.inputFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: tokens.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: tokens.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: tokens.primary, width: 1.5),
              ),
            ),
          ),
          if (isInProgressPlatform) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: tokens.warning.withAlpha(20),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: tokens.warning.withAlpha(75)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: tokens.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AppStatusPill(
                              label: 'In Progress',
                              color: tokens.warning,
                            ),
                            const SizedBox(width: 6),
                            const AppBetaBadge(label: 'Beta'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          PlatformType.instagramInProgressMessage,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: tokens.textPrimary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppGradientButton(
            label: 'Analyze Link',
            icon: Icons.search_rounded,
            showTrailingChevron: true,
            isLoading: isLoading,
            loadingLabel: 'Analyzing link...',
            onPressed: (isLoading || isInProgressPlatform) ? null : onSubmit,
          ),
        ],
      ),
    );
  }
}
