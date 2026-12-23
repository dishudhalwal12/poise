// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens forensically matched to the Poise reference UI (`tokens.css` &
/// `DESIGN_TOKENS.md`), keeping dark obsidian surfaces with coral, red-orange,
/// purple, and studio-green accents.
class PoiseColors {
  PoiseColors._();

  // Surfaces
  static const Color background = Color(0xFF121214);
  static const Color backgroundDeep = Color(0xFF0E0E10);
  static const Color surface = Color(0xFF222226);
  static const Color surfaceElevated = Color(0xFF28282D);
  static const Color border = Color(0x1FFFFFFF); // rgba(255,255,255,0.12)
  static const Color badgeBg = Color(0x8C08080A); // rgba(8,8,10,0.55)

  // Text
  static const Color inkPrimary = Color(0xFFFFFFFF);
  static const Color inkBody = Color(0xFFEDEDEF);
  static const Color inkSecondary = Color(0xFF9A989C);
  static const Color inkMuted = Color(0xFF6E6E76);

  // Onboarding warm rust gradient stops
  static const Color onboardRustTop = Color(0xFF9C2F12);
  static const Color onboardRustMid = Color(0xFF8A2813);
  static const Color onboardRustLow = Color(0xFF5F231C);
  static const Color onboardRustFade = Color(0xFF2C1B1E);

  // Sampled accents
  static const Color accent = Color(0xFFE85B22); // headline coral
  static const Color accentInk = Color(0xFFFFFFFF);

  static const Color rejectHi = Color(0xFFF04E00);
  static const Color rejectLo = Color(0xFFD93808);
  static const Color redOrange = Color(0xFFE63E0B);

  static const Color purple = Color(0xFF7B32C8);
  static const Color purpleHi = Color(0xFF8B3DDE);
  static const Color purpleLo = Color(0xFF7B32C8);

  static const Color greenHi = Color(0xFF86B337);
  static const Color greenLo = Color(0xFF6FA02E);

  static const Color badgeRed = Color(0xFFDC3508);
  static const Color badgeBlue = Color(0xFF2B89F3);
  static const Color badgePurple = Color(0xFF8237CD);

  static const Color success = Color(0xFF40D648); // status green
  static const Color warning = Color(0xFFFFC978);
  static const Color error = Color(0xFFFF9B8A);
}

const LinearGradient poiseOnboardingGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  stops: [0.0, 0.14, 0.28, 0.40, 0.50, 1.0],
  colors: [
    PoiseColors.onboardRustTop,
    PoiseColors.onboardRustMid,
    PoiseColors.onboardRustLow,
    PoiseColors.onboardRustFade,
    PoiseColors.background,
    PoiseColors.background,
  ],
);

const RadialGradient poiseRejectGradient = RadialGradient(
  center: Alignment(-0.3, -0.4),
  radius: 1.0,
  colors: [PoiseColors.rejectHi, PoiseColors.rejectLo],
);

const RadialGradient poiseRecreateGradient = RadialGradient(
  center: Alignment(-0.3, -0.4),
  radius: 1.0,
  colors: [PoiseColors.purpleHi, PoiseColors.purpleLo],
);

const RadialGradient poiseWishGradient = RadialGradient(
  center: Alignment(-0.3, -0.4),
  radius: 1.0,
  colors: [PoiseColors.greenHi, PoiseColors.greenLo],
);

ThemeData buildPoiseTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: PoiseColors.background,
    colorScheme: const ColorScheme.dark(
      primary: PoiseColors.purpleHi,
      onPrimary: Colors.white,
      secondary: PoiseColors.accent,
      onSecondary: Colors.white,
      surface: PoiseColors.surface,
      onSurface: PoiseColors.inkPrimary,
      error: PoiseColors.error,
      onError: PoiseColors.background,
    ),
  );

  final textTheme = GoogleFonts.interTextTheme(base.textTheme);

  return base.copyWith(
    textTheme: textTheme.apply(
      bodyColor: PoiseColors.inkPrimary,
      displayColor: PoiseColors.inkPrimary,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: PoiseColors.background,
      foregroundColor: PoiseColors.inkPrimary,
      elevation: 0,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      color: PoiseColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: PoiseColors.border),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: PoiseColors.purpleHi,
      inactiveTrackColor: Color(0xFF3A3A3E),
      thumbColor: PoiseColors.purpleHi,
      overlayColor: Color(0x338B3DDE),
      trackHeight: 5,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: PoiseColors.surfaceElevated,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: PoiseColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: PoiseColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: PoiseColors.purpleHi, width: 1.4),
      ),
      labelStyle: const TextStyle(color: PoiseColors.inkSecondary),
      hintStyle: const TextStyle(color: PoiseColors.inkMuted),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF2C2C30),
      contentTextStyle: const TextStyle(
        color: PoiseColors.inkPrimary,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: const BorderSide(color: PoiseColors.border),
      ),
    ),
  );
}
