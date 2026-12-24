import 'package:flutter/material.dart';

/// Original IRONLOG palette tokens — dark-first gym obsidian with forged ember accent.
abstract final class AppColors {
  // Primary brand accents
  static const Color ember = Color(0xFFFF5A2C);
  static const Color emberDark = Color(0xFFD9441A);
  static const Color emberSoft = Color(0x24FF5A2C);

  static const Color cyan = Color(0xFF2CD4D9);
  static const Color cyanSoft = Color(0x202CD4D9);

  /// Kinds of training days, everywhere they are shown. Checked against the dark and the light
  /// card: they keep 3:1 contrast and stay apart for colour-blind eyes.
  static const Color gym = Color(0xFF17A567);
  static const Color cardio = Color(0xFF2F80ED);
  static const Color sport = Color(0xFFE8650F);
  static const Color rest = Color(0xFF8A94A6);

  /// Weight and size of the body in charts.
  static const Color body = Color(0xFF8B6CEF);

  static const Color gold = Color(0xFFFFB547);
  static const Color goldSoft = Color(0x24FFB547);

  static const Color success = Color(0xFF28C780);
  static const Color successSoft = Color(0x2028C780);

  static const Color warning = Color(0xFFF5A623);
  static const Color warningSoft = Color(0x20F5A623);

  static const Color danger = Color(0xFFFF4D5E);
  static const Color dangerSoft = Color(0x20FF4D5E);

  // Dark surface hierarchy
  static const Color darkBackground = Color(0xFF0B0E14);
  static const Color darkSurface = Color(0xFF131822);
  static const Color darkSurfaceElevated = Color(0xFF1A2130);
  static const Color darkSurfaceHighest = Color(0xFF232C3F);
  static const Color darkBorder = Color(0xFF283246);
  static const Color darkTextPrimary = Color(0xFFF1F5FB);
  static const Color darkTextSecondary = Color(0xFF9AA7BE);
  static const Color darkTextMuted = Color(0xFF6B7890);

  // Light surface hierarchy
  static const Color lightBackground = Color(0xFFF4F6FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFEDF1F7);
  static const Color lightSurfaceHighest = Color(0xFFE2E8F2);
  static const Color lightBorder = Color(0xFFD3DCEB);
  static const Color lightTextPrimary = Color(0xFF101521);
  static const Color lightTextSecondary = Color(0xFF4F5D75);
  static const Color lightTextMuted = Color(0xFF7D89A0);

  // Superset accent palette
  static const List<Color> supersetColors = [
    Color(0xFF2CD4D9),
    Color(0xFFFFB547),
    Color(0xFFA78BFA),
    Color(0xFF34D399),
    Color(0xFFF472B6),
  ];
}

abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}

abstract final class AppRadius {
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double pill = 999;
}

abstract final class AppElevation {
  static const List<BoxShadow> none = [];
  static const List<BoxShadow> low = [
    BoxShadow(color: Color(0x18000000), blurRadius: 8, offset: Offset(0, 2)),
  ];
  static const List<BoxShadow> medium = [
    BoxShadow(color: Color(0x28000000), blurRadius: 16, offset: Offset(0, 6)),
  ];
}
