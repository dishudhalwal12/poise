// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Editorial dark-room design system for Poise.
class PoiseColors {
  PoiseColors._();

  static const Color background = Color(0xFF0C0C0F);
  static const Color surface = Color(0xFF15151A);
  static const Color surfaceElevated = Color(0xFF1E1E26);
  static const Color border = Color(0xFF282833);

  static const Color inkPrimary = Color(0xFFF6F3EC);
  static const Color inkSecondary = Color(0xFF9C99A6);
  static const Color inkMuted = Color(0xFF63616E);

  /// Signature match-locked accent (vivid studio lime).
  static const Color accent = Color(0xFFC9F26B);
  static const Color accentInk = Color(0xFF0C0C0F);

  static const Color success = Color(0xFF4ADE80);
  static const Color warning = Color(0xFFFBBF24);
  static const Color error = Color(0xFFFF6B6B);
}

ThemeData buildPoiseTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: PoiseColors.background,
    colorScheme: const ColorScheme.dark(
      primary: PoiseColors.accent,
      onPrimary: PoiseColors.accentInk,
      secondary: PoiseColors.inkPrimary,
      onSecondary: PoiseColors.background,
      surface: PoiseColors.surface,
      onSurface: PoiseColors.inkPrimary,
      error: PoiseColors.error,
      onError: PoiseColors.background,
    ),
  );

  final displayFont = GoogleFonts.spaceGroteskTextTheme(base.textTheme);

  return base.copyWith(
    textTheme: displayFont.apply(
      bodyColor: PoiseColors.inkPrimary,
      displayColor: PoiseColors.inkPrimary,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: PoiseColors.background,
      foregroundColor: PoiseColors.inkPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: PoiseColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: PoiseColors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: PoiseColors.surfaceElevated,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PoiseColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PoiseColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PoiseColors.accent, width: 1.4),
      ),
      labelStyle: const TextStyle(color: PoiseColors.inkSecondary),
      hintStyle: const TextStyle(color: PoiseColors.inkMuted),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: PoiseColors.surfaceElevated,
      contentTextStyle: const TextStyle(color: PoiseColors.inkPrimary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: PoiseColors.border),
      ),
    ),
  );
}
