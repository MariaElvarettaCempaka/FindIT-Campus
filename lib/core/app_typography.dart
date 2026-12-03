import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Sistem tipografi terpusat berkarakter Apple SF Pro Display & SF Pro Text.
/// Menggunakan `.SF Pro Display` / `SF Pro Text` di Apple OS dan `Inter`
/// (padanan metrik SF Pro) sebagai font utama lintas platform Android/Web/Desktop,
/// lengkap dengan optical tracking sesuai ukuran teks.
class AppTypography {
  AppTypography._();

  static const List<String> sfProFallbacks = [
    '.SF Pro Display',
    'SF Pro Display',
    'SF Pro Text',
    '.SF UI Text',
    'Roboto',
  ];

  /// Menghitung optical letter-spacing ala Apple SF Pro Display / SF Pro Text.
  static double resolveOpticalTracking(double? fontSize) {
    if (fontSize == null) return -0.15;
    if (fontSize >= 24) return -0.75; // SF Pro Display Large
    if (fontSize >= 20) return -0.45; // SF Pro Display Title
    if (fontSize >= 17) return -0.30; // SF Pro Headline
    if (fontSize >= 13) return -0.12; // SF Pro Text Body
    return 0.0; // SF Pro Text Caption / Label
  }

  /// Style teks terstandar untuk seluruh aplikasi.
  static TextStyle style({
    TextStyle? textStyle,
    Color? color,
    Color? backgroundColor,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? wordSpacing,
    double? height,
    Locale? locale,
    Paint? foreground,
    Paint? background,
    List<Shadow>? shadows,
    List<FontFeature>? fontFeatures,
    TextDecoration? decoration,
    Color? decorationColor,
    TextDecorationStyle? decorationStyle,
    double? decorationThickness,
  }) {
    final resolvedTracking = letterSpacing ?? resolveOpticalTracking(fontSize);
    return GoogleFonts.inter(
      textStyle: textStyle,
      color: color,
      backgroundColor: backgroundColor,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      letterSpacing: resolvedTracking,
      wordSpacing: wordSpacing,
      height: height,
      locale: locale,
      foreground: foreground,
      background: background,
      shadows: shadows,
      fontFeatures: fontFeatures,
      decoration: decoration,
      decorationColor: decorationColor,
      decorationStyle: decorationStyle,
      decorationThickness: decorationThickness,
    ).copyWith(
      fontFamilyFallback: sfProFallbacks,
    );
  }

  /// TextTheme dasar untuk Light & Dark Theme.
  static TextTheme baseTextTheme([TextTheme? base]) {
    return GoogleFonts.interTextTheme(base);
  }
}
