import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_tint.dart';

/// Highlight colours of the anatomy views, for dark and light themes.
/// Muscles that are not trained stay natural white.
@immutable
class AnatomyThemePalette {
  const AnatomyThemePalette({
    required this.isDark,
    required this.heatLowColor,
    required this.heatMidColor,
    required this.heatHighColor,
    required this.inactiveColor,
    required this.studioBackground,
  });

  final bool isDark;
  final Color heatLowColor;
  final Color heatMidColor;
  final Color heatHighColor;
  final Color inactiveColor;
  final Color studioBackground;

  int get studioBackgroundArgb => studioBackground.toARGB32();

  /// Pool of light on the floor under an exercise demonstration: linear red, green,
  /// blue and opacity.
  Float64List get studioFloor =>
      Float64List.fromList(isDark ? const [0.30, 0.40, 0.62, 0.12] : const [1, 0.98, 0.95, 0.42]);

  /// Strength of the contact shadows on that floor.
  double get studioShadow => isDark ? 1.15 : 0.8;

  static AnatomyThemePalette of(BuildContext context) {
    final theme = Theme.of(context);
    return fromColorScheme(theme.colorScheme);
  }

  static AnatomyThemePalette fromColorScheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;

    if (isDark) {
      return AnatomyThemePalette(
        isDark: true,
        // Requirement #11: Light Yellow/Orange (Low) -> Orange (Moderate) -> Red (High)
        heatLowColor: const Color(0xFFFCD34D),
        heatMidColor: const Color(0xFFFB923C),
        heatHighColor: const Color(0xFFEF4444),
        inactiveColor: const Color(0xFFE6E2DB),
        studioBackground: Color.lerp(
          scheme.surface,
          const Color(0xFF090E18),
          0.58,
        )!,
      );
    }

    return const AnatomyThemePalette(
      isDark: false,
      heatLowColor: Color(0xFFF59E0B),
      heatMidColor: Color(0xFFEA580C),
      heatHighColor: Color(0xFFDC2626),
      inactiveColor: Color(0xFFCDC7BE),
      studioBackground: Color(0xFFDFD8D2), // as behind the 2D map
    );
  }

  /// The colour as it appears on the body, for legends and dots.
  Color colorForScore(double score, {bool isSecondary = false}) {
    final overlay = overlayColorForScore(score, isSecondary: isSecondary);
    return overlay == null ? inactiveColor : AnatomyTint.swatch(overlay);
  }

  /// Translucent highlight, so that the muscle fibres underneath stay visible.
  /// Used for the 2D map and the 3D body alike.
  Color? overlayColorForScore(double score, {bool isSecondary = false}) {
    if (score <= 0.01) return null;
    final effective = isSecondary
        ? (score * 0.72).clamp(0.12, 0.70)
        : score.clamp(0.14, 1.0);
    final pure = effective < 0.42
        ? Color.lerp(heatLowColor, heatMidColor, effective / 0.42)!
        : Color.lerp(
            heatMidColor,
            heatHighColor,
            ((effective - 0.42) / 0.58).clamp(0.0, 1.0),
          )!;
    final alpha = (0.34 + effective * 0.34).clamp(0.34, 0.68);
    return pure.withValues(alpha: alpha);
  }
}
