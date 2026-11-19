import 'package:flutter/material.dart';

/// Single source of truth for all brand and semantic tokens in the HOF app.
/// NEVER hard-code hexadecimal colors in UI widgets.
abstract class AppColors {
  // ---------------------------------------------------------------------------
  // LIGHT TOKENS
  // ---------------------------------------------------------------------------
  static const Color lightBg = Color(0xFFFAF7F2);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFF3EEE6);
  static const Color lightBorder = Color(0xFFE6DFD3);

  static const Color lightTextPrimary = Color(0xFF1E1A16);
  static const Color lightTextSecondary = Color(0xFF5C554B);
  static const Color lightTextMuted = Color(0xFF766E62);

  static const Color lightBrand = Color(0xFF1F4E9C);
  static const Color lightBrandDark = Color(0xFF173C7A);
  static const Color lightBrandTint = Color(0xFFEAF0F9);

  // Accent fill is always paired with dark text (accentDarkText #2B1700)
  static const Color lightAccentFill = Color(0xFFF29A2E);
  static const Color accentDarkText = Color(0xFF2B1700);
  static const Color lightAccentText = Color(0xFF9A4F00);

  static const Color lightSuccess = Color(0xFF15803D);
  static const Color lightError = Color(0xFFB42318);
  static const Color lightWarning = Color(0xFFA15C07);

  // ---------------------------------------------------------------------------
  // DARK TOKENS (Neutral Charcoal Standard — zero blue tint)
  // ---------------------------------------------------------------------------
  static const Color darkBg = Color(0xFF121212);
  static const Color darkSurface = Color(0xFF1E1E1E);
  static const Color darkSurfaceAlt = Color(0xFF262626);
  static const Color darkBorder = Color(0xFF333333);

  static const Color darkTextPrimary = Color(0xFFF5F5F5);
  static const Color darkTextSecondary = Color(0xFFC8C2B7);
  static const Color darkTextMuted = Color(0xFF9E988E);

  static const Color darkBrandOnDark = Color(0xFF8DB0EE);
  static const Color darkBrandTint = Color(0xFF202A3B);

  // Dark accent fill paired with dark text (#2B1700)
  static const Color darkAccentFill = Color(0xFFF2A743);

  static const Color darkSuccess = Color(0xFF4ADE80);
  static const Color darkError = Color(0xFFF87171);
  static const Color darkWarning = Color(0xFFFBBF24);

  // Universal text on brand fills (white on brand or brandDark)
  static const Color white = Color(0xFFFFFFFF);

  // Devotional flyer template tokens (matched to HOF Telegram flyers)
  static const Color devotionalRegularPaper = Color(0xFFE9E4DE);
  static const Color devotionalRegularPlum = Color(0xFF3A0C3A);
  static const Color devotionalRegularHeaderScrim = Color(0xFF0A0614);
  static const Color devotionalFortyDotPaper = Color(0xFFFBFBF1);
  static const Color devotionalFortyDotBlue = Color(0xFF110B79);
  static const Color devotionalFortyDotGold = Color(0xFFF6DC43);

  // Splash studio canvas matched cleanly to hof_splash_logo.mp4 frame 0
  static const Color splashStudioBg = Color(0xFFFDFEF9);
}

/// Custom ThemeExtension providing type-safe, theme-aware semantic color tokens.
@immutable
class HOFColors extends ThemeExtension<HOFColors> {
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color brand;
  final Color brandDark;
  final Color brandTint;
  final Color accentFill;
  final Color accentDarkText;
  final Color accentText;
  final Color success;
  final Color error;
  final Color warning;

  const HOFColors({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.brand,
    required this.brandDark,
    required this.brandTint,
    required this.accentFill,
    required this.accentDarkText,
    required this.accentText,
    required this.success,
    required this.error,
    required this.warning,
  });

  static const HOFColors light = HOFColors(
    bg: AppColors.lightBg,
    surface: AppColors.lightSurface,
    surfaceAlt: AppColors.lightSurfaceAlt,
    border: AppColors.lightBorder,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textMuted: AppColors.lightTextMuted,
    brand: AppColors.lightBrand,
    brandDark: AppColors.lightBrandDark,
    brandTint: AppColors.lightBrandTint,
    accentFill: AppColors.lightAccentFill,
    accentDarkText: AppColors.accentDarkText,
    accentText: AppColors.lightAccentText,
    success: AppColors.lightSuccess,
    error: AppColors.lightError,
    warning: AppColors.lightWarning,
  );

  static const HOFColors dark = HOFColors(
    bg: AppColors.darkBg,
    surface: AppColors.darkSurface,
    surfaceAlt: AppColors.darkSurfaceAlt,
    border: AppColors.darkBorder,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: AppColors.darkTextMuted,
    brand: AppColors.darkBrandOnDark,
    brandDark: AppColors.lightBrand,
    brandTint: AppColors.darkBrandTint,
    accentFill: AppColors.darkAccentFill,
    accentDarkText: AppColors.accentDarkText,
    accentText: AppColors.darkAccentFill,
    success: AppColors.darkSuccess,
    error: AppColors.darkError,
    warning: AppColors.darkWarning,
  );

  @override
  HOFColors copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? brand,
    Color? brandDark,
    Color? brandTint,
    Color? accentFill,
    Color? accentDarkText,
    Color? accentText,
    Color? success,
    Color? error,
    Color? warning,
  }) {
    return HOFColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      brand: brand ?? this.brand,
      brandDark: brandDark ?? this.brandDark,
      brandTint: brandTint ?? this.brandTint,
      accentFill: accentFill ?? this.accentFill,
      accentDarkText: accentDarkText ?? this.accentDarkText,
      accentText: accentText ?? this.accentText,
      success: success ?? this.success,
      error: error ?? this.error,
      warning: warning ?? this.warning,
    );
  }

  @override
  HOFColors lerp(ThemeExtension<HOFColors>? other, double t) {
    if (other is! HOFColors) return this;
    return HOFColors(
      bg: Color.lerp(bg, other.bg, t) ?? bg,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t) ?? surfaceAlt,
      border: Color.lerp(border, other.border, t) ?? border,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      brand: Color.lerp(brand, other.brand, t) ?? brand,
      brandDark: Color.lerp(brandDark, other.brandDark, t) ?? brandDark,
      brandTint: Color.lerp(brandTint, other.brandTint, t) ?? brandTint,
      accentFill: Color.lerp(accentFill, other.accentFill, t) ?? accentFill,
      accentDarkText: Color.lerp(accentDarkText, other.accentDarkText, t) ?? accentDarkText,
      accentText: Color.lerp(accentText, other.accentText, t) ?? accentText,
      success: Color.lerp(success, other.success, t) ?? success,
      error: Color.lerp(error, other.error, t) ?? error,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
    );
  }
}

extension HOFThemeContext on BuildContext {
  HOFColors get hofColors =>
      Theme.of(this).extension<HOFColors>() ?? HOFColors.light;
}

