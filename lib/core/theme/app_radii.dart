import 'package:flutter/material.dart';

/// Standard corner radii scale strictly defined for the HOF design system:
/// - 6dp: Chips, tags, status pills
/// - 10dp: Cards, form inputs, list rows
/// - 12dp: Action buttons
/// - 14dp: Hero cards, bottom sheet top corners
/// - full: Circular play buttons, avatars
abstract class AppRadii {
  static const double sm = 6.0;
  static const double md = 10.0;
  static const double btn = 12.0;
  static const double lg = 14.0;
  static const double full = 9999.0;

  static const Radius rSm = Radius.circular(sm);
  static const Radius rMd = Radius.circular(md);
  static const Radius rBtn = Radius.circular(btn);
  static const Radius rLg = Radius.circular(lg);

  static const BorderRadius borderSm = BorderRadius.all(rSm);
  static const BorderRadius borderMd = BorderRadius.all(rMd);
  static const BorderRadius borderBtn = BorderRadius.all(rBtn);
  static const BorderRadius borderLg = BorderRadius.all(rLg);
  static const BorderRadius borderFull = BorderRadius.all(Radius.circular(full));

  static const BorderRadius sheetTop = BorderRadius.vertical(top: rLg);
}

