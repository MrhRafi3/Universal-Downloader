import 'package:flutter/material.dart';

class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double pill = 999;
}

@immutable
class AppColorTokens extends ThemeExtension<AppColorTokens> {
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceSubtle;
  final Color border;
  final Color borderStrong;
  final Color primary;
  final Color primarySoft;
  final Color primaryGradientStart;
  final Color primaryGradientEnd;
  final Color surfaceGlow;
  final Color cardShadow;
  final Color inputFill;
  final Color navSurface;
  final Color pillHighlight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color error;
  final Color info;

  const AppColorTokens({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceSubtle,
    required this.border,
    required this.borderStrong,
    required this.primary,
    required this.primarySoft,
    required this.primaryGradientStart,
    required this.primaryGradientEnd,
    required this.surfaceGlow,
    required this.cardShadow,
    required this.inputFill,
    required this.navSurface,
    required this.pillHighlight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
  });

  static const AppColorTokens dark = AppColorTokens(
    background: Color(0xFF070C1B),
    surface: Color(0xFF101933),
    surfaceElevated: Color(0xFF162242),
    surfaceSubtle: Color(0xFF1C2B52),
    border: Color(0xFF21325C),
    borderStrong: Color(0xFF2E4378),
    primary: Color(0xFF3B6BF8),
    primarySoft: Color(0xFF6092FF),
    primaryGradientStart: Color(0xFF3E8BFF),
    primaryGradientEnd: Color(0xFF2347EB),
    surfaceGlow: Color(0xFF1B3A8A),
    cardShadow: Color(0x55020614),
    inputFill: Color(0xFF15203D),
    navSurface: Color(0xFF0E1730),
    pillHighlight: Color(0xFF1C3066),
    textPrimary: Color(0xFFF6F9FF),
    textSecondary: Color(0xFFAEC0E0),
    textMuted: Color(0xFF7C90B8),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFEF4444),
    info: Color(0xFF3B82F6),
  );

  static const AppColorTokens light = AppColorTokens(
    background: Color(0xFFF3F6FF),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEEF3FC),
    surfaceSubtle: Color(0xFFE3ECFA),
    border: Color(0xFFDCE5F7),
    borderStrong: Color(0xFFC5D4F0),
    primary: Color(0xFF2553F4),
    primarySoft: Color(0xFF3B6BF8),
    primaryGradientStart: Color(0xFF4285F4),
    primaryGradientEnd: Color(0xFF2342E8),
    surfaceGlow: Color(0xFFD6E3FF),
    cardShadow: Color(0x142553F4),
    inputFill: Color(0xFFEDF2FC),
    navSurface: Color(0xFFFFFFFF),
    pillHighlight: Color(0xFFE2EAFF),
    textPrimary: Color(0xFF0E1730),
    textSecondary: Color(0xFF4C5B7C),
    textMuted: Color(0xFF7281A1),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFDC2626),
    info: Color(0xFF2563EB),
  );

  @override
  AppColorTokens copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceSubtle,
    Color? border,
    Color? borderStrong,
    Color? primary,
    Color? primarySoft,
    Color? primaryGradientStart,
    Color? primaryGradientEnd,
    Color? surfaceGlow,
    Color? cardShadow,
    Color? inputFill,
    Color? navSurface,
    Color? pillHighlight,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
  }) {
    return AppColorTokens(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      primaryGradientStart: primaryGradientStart ?? this.primaryGradientStart,
      primaryGradientEnd: primaryGradientEnd ?? this.primaryGradientEnd,
      surfaceGlow: surfaceGlow ?? this.surfaceGlow,
      cardShadow: cardShadow ?? this.cardShadow,
      inputFill: inputFill ?? this.inputFill,
      navSurface: navSurface ?? this.navSurface,
      pillHighlight: pillHighlight ?? this.pillHighlight,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      info: info ?? this.info,
    );
  }

  @override
  AppColorTokens lerp(ThemeExtension<AppColorTokens>? other, double t) {
    if (other is! AppColorTokens) return this;
    return AppColorTokens(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      primaryGradientStart: Color.lerp(primaryGradientStart, other.primaryGradientStart, t)!,
      primaryGradientEnd: Color.lerp(primaryGradientEnd, other.primaryGradientEnd, t)!,
      surfaceGlow: Color.lerp(surfaceGlow, other.surfaceGlow, t)!,
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      navSurface: Color.lerp(navSurface, other.navSurface, t)!,
      pillHighlight: Color.lerp(pillHighlight, other.pillHighlight, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppColorTokens get tokens =>
      Theme.of(this).extension<AppColorTokens>() ?? AppColorTokens.dark;

  TextTheme get textTheme => Theme.of(this).textTheme;
}
