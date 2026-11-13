import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../models/platform_type.dart';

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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? platform.brandColor.withAlpha(40)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? platform.brandColor : AppColors.border,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                platform.icon,
                size: 16,
                color: isSelected ? platform.brandColor : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                platform.displayName,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
