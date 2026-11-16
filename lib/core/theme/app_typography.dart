import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography definitions strictly conforming to HOF design guidelines:
/// - Kaushan Script: Brand script moments (max 1 phrase per screen, never on functional UI)
/// - Source Sans 3: Primary humanist sans for all application UI
/// - Newsreader: Editorial reading for blog articles and scripture excerpts
abstract class AppTypography {
  // Brand Script Accent (max 1 phrase per screen)
  static TextStyle scriptMoment({Color? color}) {
    return GoogleFonts.kaushanScript(
      fontSize: 28,
      height: 34 / 28,
      letterSpacing: -0.3,
      color: color,
    );
  }

  // Titles
  static TextStyle titleLarge({Color? color, FontWeight weight = FontWeight.w700}) {
    return GoogleFonts.sourceSans3(
      fontSize: 22,
      height: 28 / 22,
      letterSpacing: -0.2,
      fontWeight: weight,
      color: color,
    );
  }

  static TextStyle titleMedium({Color? color, FontWeight weight = FontWeight.w600}) {
    return GoogleFonts.sourceSans3(
      fontSize: 18,
      height: 24 / 18,
      letterSpacing: -0.1,
      fontWeight: weight,
      color: color,
    );
  }

  static TextStyle titleSmall({Color? color, FontWeight weight = FontWeight.w600}) {
    return GoogleFonts.sourceSans3(
      fontSize: 15,
      height: 20 / 15,
      letterSpacing: 0.0,
      fontWeight: weight,
      color: color,
    );
  }

  // Body
  static TextStyle bodyLarge({Color? color, FontWeight weight = FontWeight.w400}) {
    return GoogleFonts.sourceSans3(
      fontSize: 15,
      height: 22 / 15,
      letterSpacing: 0.0,
      fontWeight: weight,
      color: color,
    );
  }

  static TextStyle bodyMedium({Color? color, FontWeight weight = FontWeight.w400}) {
    return GoogleFonts.sourceSans3(
      fontSize: 13,
      height: 18 / 13,
      letterSpacing: 0.0,
      fontWeight: weight,
      color: color,
    );
  }

  // Editorial & Scripture (Newsreader)
  static TextStyle bodyEditorial({Color? color, double fontSize = 18, FontWeight weight = FontWeight.w400}) {
    return GoogleFonts.newsreader(
      fontSize: fontSize,
      height: 1.6,
      letterSpacing: 0.1,
      fontWeight: weight,
      color: color,
    );
  }

  static TextStyle bodyScripture({Color? color, double fontSize = 16}) {
    return GoogleFonts.newsreader(
      fontSize: fontSize,
      height: 24 / fontSize,
      letterSpacing: 0.0,
      fontStyle: FontStyle.italic,
      fontWeight: FontWeight.w400,
      color: color,
    );
  }

  // Labels
  static TextStyle labelLarge({Color? color, FontWeight weight = FontWeight.w600}) {
    return GoogleFonts.sourceSans3(
      fontSize: 14,
      height: 18 / 14,
      letterSpacing: 0.2,
      fontWeight: weight,
      color: color,
    );
  }

  static TextStyle labelMedium({Color? color, FontWeight weight = FontWeight.w500}) {
    return GoogleFonts.sourceSans3(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0.3,
      fontWeight: weight,
      color: color,
    );
  }

  static TextStyle labelSmall({Color? color, FontWeight weight = FontWeight.w600}) {
    return GoogleFonts.sourceSans3(
      fontSize: 11,
      height: 13 / 11,
      letterSpacing: 0.3,
      fontWeight: weight,
      color: color,
    );
  }

  // Caption
  static TextStyle caption({Color? color, FontWeight weight = FontWeight.w400}) {
    return GoogleFonts.sourceSans3(
      fontSize: 11,
      height: 14 / 11,
      letterSpacing: 0.1,
      fontWeight: weight,
      color: color,
    );
  }
}

