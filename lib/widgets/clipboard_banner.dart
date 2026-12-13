import 'package:flutter/material.dart';
import '../core/theme/app_tokens.dart';
import 'app_primitives.dart';

class ClipboardBanner extends StatelessWidget {
  final String url;
  final VoidCallback onPaste;
  final VoidCallback onDismiss;
  final bool isBetaDisabled;

  const ClipboardBanner({
    super.key,
    required this.url,
    required this.onPaste,
    required this.onDismiss,
    this.isBetaDisabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppSurfaceCard(
        borderRadius: AppRadius.xl,
        borderColor: isBetaDisabled
            ? tokens.warning.withAlpha(110)
            : tokens.primary.withAlpha(isDark ? 95 : 60),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isBetaDisabled
                    ? tokens.warning.withAlpha(26)
                    : tokens.pillHighlight,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                Icons.content_paste_go_rounded,
                size: 20,
                color: isBetaDisabled ? tokens.warning : tokens.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Link in clipboard',
                    style: context.textTheme.titleSmall?.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: tokens.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            if (isBetaDisabled)
              InkWell(
                onTap: onPaste,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: tokens.warning.withAlpha(26),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: tokens.warning.withAlpha(90)),
                  ),
                  child: Text(
                    'In Progress',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: tokens.warning,
                    ),
                  ),
                ),
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  gradient: isDark
                      ? LinearGradient(
                          colors: [
                            tokens.primaryGradientStart,
                            tokens.primaryGradientEnd,
                          ],
                        )
                      : null,
                  color: isDark ? null : tokens.pillHighlight,
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onPaste,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Analyze',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : tokens.primary,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: isDark ? Colors.white : tokens.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 2),
            IconButton(
              onPressed: onDismiss,
              tooltip: 'Dismiss clipboard suggestion',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              icon: Icon(Icons.close_rounded, size: 17, color: tokens.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
