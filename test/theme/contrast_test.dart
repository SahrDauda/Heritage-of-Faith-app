import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/theme/app_colors.dart';

double _linearize(double component) {
  if (component <= 0.04045) {
    return component / 12.92;
  }
  return math.pow((component + 0.055) / 1.055, 2.4).toDouble();
}

double _relativeLuminance(Color c) {
  final r = _linearize(c.r);
  final g = _linearize(c.g);
  final b = _linearize(c.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double contrastRatio(Color foreground, Color background) {
  final l1 = _relativeLuminance(foreground);
  final l2 = _relativeLuminance(background);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('WCAG Contrast Compliance Tests', () {
    test('Light Theme: textPrimary meets WCAG AAA (>= 7.0:1)', () {
      final ratioOnSurface = contrastRatio(AppColors.lightTextPrimary, AppColors.lightSurface);
      final ratioOnBg = contrastRatio(AppColors.lightTextPrimary, AppColors.lightBg);
      expect(ratioOnSurface, greaterThanOrEqualTo(7.0), reason: 'textPrimary on surface must pass AAA');
      expect(ratioOnBg, greaterThanOrEqualTo(7.0), reason: 'textPrimary on bg must pass AAA');
    });

    test('Light Theme: textSecondary meets WCAG AA (>= 4.5:1)', () {
      final ratioOnSurface = contrastRatio(AppColors.lightTextSecondary, AppColors.lightSurface);
      final ratioOnBg = contrastRatio(AppColors.lightTextSecondary, AppColors.lightBg);
      expect(ratioOnSurface, greaterThanOrEqualTo(4.5), reason: 'textSecondary on surface must pass AA');
      expect(ratioOnBg, greaterThanOrEqualTo(4.5), reason: 'textSecondary on bg must pass AA');
    });

    test('Light Theme: textMuted meets WCAG AA on surface and bg (>= 4.5:1)', () {
      final ratioOnSurface = contrastRatio(AppColors.lightTextMuted, AppColors.lightSurface);
      final ratioOnBg = contrastRatio(AppColors.lightTextMuted, AppColors.lightBg);
      expect(ratioOnSurface, greaterThanOrEqualTo(4.5), reason: 'textMuted on surface must pass AA');
      expect(ratioOnBg, greaterThanOrEqualTo(4.5), reason: 'textMuted on bg must pass AA');
    });

    test('Light Theme: brand and brandDark buttons with white text meet WCAG AA (>= 4.5:1)', () {
      final brandRatio = contrastRatio(AppColors.white, AppColors.lightBrand);
      final brandDarkRatio = contrastRatio(AppColors.white, AppColors.lightBrandDark);
      expect(brandRatio, greaterThanOrEqualTo(4.5), reason: 'white on brand must pass AA');
      expect(brandDarkRatio, greaterThanOrEqualTo(7.0), reason: 'white on brandDark must pass AAA');
    });

    test('Light Theme: accentFill with dark text (#2B1700) meets WCAG AAA (>= 7.0:1)', () {
      final ratio = contrastRatio(AppColors.accentDarkText, AppColors.lightAccentFill);
      expect(ratio, greaterThanOrEqualTo(7.0), reason: 'accentDarkText on lightAccentFill must pass AAA');
    });

    test('Light Theme: accentText meets WCAG AA on surface and bg (>= 4.5:1)', () {
      final ratioOnSurface = contrastRatio(AppColors.lightAccentText, AppColors.lightSurface);
      final ratioOnBg = contrastRatio(AppColors.lightAccentText, AppColors.lightBg);
      expect(ratioOnSurface, greaterThanOrEqualTo(4.5), reason: 'lightAccentText on surface must pass AA');
      expect(ratioOnBg, greaterThanOrEqualTo(4.5), reason: 'lightAccentText on bg must pass AA');
    });

    test('Dark Theme: darkTextPrimary meets WCAG AAA on darkSurface (>= 7.0:1)', () {
      final ratio = contrastRatio(AppColors.darkTextPrimary, AppColors.darkSurface);
      expect(ratio, greaterThanOrEqualTo(7.0), reason: 'darkTextPrimary on darkSurface must pass AAA');
    });

    test('Dark Theme: darkTextSecondary meets WCAG AA on darkSurface (>= 4.5:1)', () {
      final ratio = contrastRatio(AppColors.darkTextSecondary, AppColors.darkSurface);
      expect(ratio, greaterThanOrEqualTo(4.5), reason: 'darkTextSecondary on darkSurface must pass AA');
    });

    test('Dark Theme: darkTextMuted meets WCAG AA on darkSurface (>= 4.5:1)', () {
      final ratio = contrastRatio(AppColors.darkTextMuted, AppColors.darkSurface);
      expect(ratio, greaterThanOrEqualTo(4.5), reason: 'darkTextMuted on darkSurface must pass AA');
    });

    test('Dark Theme: darkBrandOnDark meets WCAG AA on darkSurface (>= 4.5:1)', () {
      final ratio = contrastRatio(AppColors.darkBrandOnDark, AppColors.darkSurface);
      expect(ratio, greaterThanOrEqualTo(4.5), reason: 'darkBrandOnDark on darkSurface must pass AA');
    });

    test('Dark Theme: darkAccentFill with dark text (#2B1700) meets WCAG AAA (>= 7.0:1)', () {
      final ratio = contrastRatio(AppColors.accentDarkText, AppColors.darkAccentFill);
      expect(ratio, greaterThanOrEqualTo(7.0), reason: 'accentDarkText on darkAccentFill must pass AAA');
    });
  });
}

