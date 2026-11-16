import 'package:flutter/material.dart';

/// Spacing scale built on a disciplined 4dp base grid with 16dp standard screen margins.
/// All interactive touch targets must be at least 48x48dp.
abstract class AppSpacing {
  static const double s2 = 2.0;
  static const double s4 = 4.0;
  static const double s8 = 8.0;
  static const double s12 = 12.0;
  static const double s16 = 16.0;
  static const double s20 = 20.0;
  static const double s24 = 24.0;
  static const double s32 = 32.0;
  static const double s40 = 40.0;
  static const double s48 = 48.0;

  // Screen horizontal margins
  static const double screenMargin = 16.0;
  static const EdgeInsets screenPadding = EdgeInsets.symmetric(horizontal: screenMargin);
  static const EdgeInsets screenPaddingAll = EdgeInsets.all(screenMargin);

  // Minimum touch target dimension
  static const double minTouchTarget = 48.0;
}

