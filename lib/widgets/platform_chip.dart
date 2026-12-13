import 'package:flutter/material.dart';
import '../core/theme/app_tokens.dart';
import '../models/platform_type.dart';
import 'app_primitives.dart';

class PlatformChip extends StatelessWidget {
  final PlatformType platform;
  final bool isSelected;
  final VoidCallback? onTap;

  const PlatformChip({
    super.key,
    required this.platform,
    this.isSelected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isInProgress = platform.isInProgress;

    final borderColor = isSelected
        ? platform.brandColor
        : isInProgress
            ? tokens.warning.withAlpha(85)
            : tokens.border;

    final backgroundColor = isSelected
        ? platform.brandColor.withAlpha(24)
        : isInProgress
            ? tokens.surfaceElevated.withAlpha(190)
            : tokens.surface;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: [
          BoxShadow(
            color: tokens.cardShadow.withAlpha(isSelected ? 40 : 18),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          side: BorderSide(
            color: borderColor,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppPlatformBadge(platform: platform, size: 20),
                const SizedBox(width: 8),
                Text(
                  platform.displayName,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isInProgress
                        ? tokens.textSecondary
                        : tokens.textPrimary,
                  ),
                ),
                if (platform.isBeta) ...[
                  const SizedBox(width: 6),
                  const AppBetaBadge(label: 'Beta'),
                ],
                if (isInProgress) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: tokens.surfaceSubtle,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      platform.statusLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: tokens.textMuted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
