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
    required this.heatPeakColor,
    required this.inactiveColor,
    required this.studioBackground,
    required this.emptyStepColor,
  });

  final bool isDark;
  final Color heatLowColor;
  final Color heatMidColor;
  final Color heatHighColor;
  final Color heatPeakColor;
  final Color inactiveColor;
  final Color studioBackground;

  /// The steps of a meter that were not reached.
  final Color emptyStepColor;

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
    Color ink(double strength) => Color.lerp(scheme.surfaceContainerHigh, scheme.onSurface, strength)!;

    if (isDark) {
      return AnatomyThemePalette(
        isDark: true,
        // One scale from little to much: yellow, orange, red, deep red
        heatLowColor: const Color(0xFFFCD34D),
        heatMidColor: const Color(0xFFFB923C),
        heatHighColor: const Color(0xFFEF4444),
        heatPeakColor: const Color(0xFFB4122F),
        inactiveColor: const Color(0xFFE6E2DB),
        studioBackground: Color.lerp(scheme.surface, const Color(0xFF090E18), 0.58)!,
        emptyStepColor: ink(0.14),
      );
    }

    return AnatomyThemePalette(
      isDark: false,
      heatLowColor: const Color(0xFFF59E0B),
      heatMidColor: const Color(0xFFEA580C),
      heatHighColor: const Color(0xFFDC2626),
      heatPeakColor: const Color(0xFF9F1239),
      inactiveColor: const Color(0xFFCDC7BE),
      studioBackground: const Color(0xFFDFD8D2),
      emptyStepColor: ink(0.13),
    );
  }

  /// The colour as it appears on the body, for legends and dots.
  Color colorForScore(double score) {
    final overlay = overlayColorForScore(score);
    return overlay == null ? inactiveColor : AnatomyTint.swatch(overlay);
  }

  /// Where the colours of the scale lie: in the middle of low, moderate and high, and at the end.
  static const _stops = [0.12, 0.45, 0.74, 1.0];

  /// Translucent highlight, so that the muscle fibres underneath stay visible.
  /// Used for the 2D map and the 3D body alike.
  Color? overlayColorForScore(double score) {
    if (score <= 0.02) return null;
    final value = score.clamp(_stops.first, 1.0);
    final colours = [heatLowColor, heatMidColor, heatHighColor, heatPeakColor];
    var i = 1;
    while (i < _stops.length - 1 && value > _stops[i]) {
      i++;
    }
    final part = (value - _stops[i - 1]) / (_stops[i] - _stops[i - 1]);
    return Color.lerp(colours[i - 1], colours[i], part)!.withValues(alpha: 0.42 + value * 0.30);
  }
}
