import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_radii.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

abstract class AppTheme {
  static ThemeData get lightTheme {
    final colors = HOFColors.light;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: colors.bg,
      colorScheme: ColorScheme.light(
        primary: colors.brand,
        onPrimary: AppColors.white,
        secondary: colors.accentFill,
        onSecondary: colors.accentDarkText,
        surface: colors.surface,
        onSurface: colors.textPrimary,
        error: colors.error,
        onError: AppColors.white,
      ),
      extensions: const [HOFColors.light],
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: AppTypography.titleMedium(color: colors.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderMd,
          side: BorderSide(color: colors.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.brand,
          foregroundColor: AppColors.white,
          minimumSize: const Size(0, AppSpacing.minTouchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderBtn),
          textStyle: AppTypography.labelLarge(color: AppColors.white),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.brand,
          minimumSize: const Size(0, AppSpacing.minTouchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderBtn),
          side: BorderSide(color: colors.brand, width: 1.5),
          textStyle: AppTypography.labelLarge(color: colors.brand),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.brand,
          minimumSize: const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderBtn),
          textStyle: AppTypography.labelLarge(color: colors.brand),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static ThemeData get darkTheme {
    final colors = HOFColors.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: colors.bg,
      colorScheme: ColorScheme.dark(
        primary: colors.brand,
        onPrimary: AppColors.white,
        secondary: colors.accentFill,
        onSecondary: colors.accentDarkText,
        surface: colors.surface,
        onSurface: colors.textPrimary,
        error: colors.error,
        onError: AppColors.white,
      ),
      extensions: const [HOFColors.dark],
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: AppTypography.titleMedium(color: colors.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderMd,
          side: BorderSide(color: colors.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.lightBrand,
          foregroundColor: AppColors.white,
          minimumSize: const Size(0, AppSpacing.minTouchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderBtn),
          textStyle: AppTypography.labelLarge(color: AppColors.white),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.brand,
          minimumSize: const Size(0, AppSpacing.minTouchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderBtn),
          side: BorderSide(color: colors.brand, width: 1.5),
          textStyle: AppTypography.labelLarge(color: colors.brand),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.brand,
          minimumSize: const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderBtn),
          textStyle: AppTypography.labelLarge(color: colors.brand),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
