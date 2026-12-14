import 'package:flutter/material.dart';

/// Theme-adaptive anatomical intensity palette so highlighted muscles contrast
/// crisply against both dark obsidian and light anatomical models across all variants.
@immutable
class AnatomyThemePalette {
  const AnatomyThemePalette({
    required this.isDark,
    required this.heatLowColor,
    required this.heatMidColor,
    required this.heatHighColor,
    required this.inactiveColor,
    required this.contextColor,
    required this.studioBackground,
  });

  final bool isDark;
  final Color heatLowColor;
  final Color heatMidColor;
  final Color heatHighColor;
  final Color inactiveColor;
  final Color contextColor;
  final Color studioBackground;

  int get heatLowArgb => heatLowColor.toARGB32();
  int get heatMidArgb => heatMidColor.toARGB32();
  int get heatHighArgb => heatHighColor.toARGB32();
  int get inactiveArgb => inactiveColor.toARGB32();
  int get studioBackgroundArgb => studioBackground.toARGB32();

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
        inactiveColor: const Color(0xFF5D504F),
        contextColor: const Color(0xFF473D3C),
        studioBackground: Color.lerp(
          scheme.surface,
          const Color(0xFF090E18),
          0.58,
        )!,
      );
    }

    return AnatomyThemePalette(
      isDark: false,
      heatLowColor: const Color(0xFFF59E0B),
      heatMidColor: const Color(0xFFEA580C),
      heatHighColor: const Color(0xFFDC2626),
      inactiveColor: const Color(0xFFD6CBC2),
      contextColor: const Color(0xFFC5BAB1),
      studioBackground: const Color(0xFFF0F4FA),
    );
  }

  /// Light, slightly transparent-looking activation tint blended gently over the neutral
  /// anatomical tone so individual muscles stay crisply separated.
  Color colorForScore(double score, {bool isSecondary = false}) {
    if (score <= 0.01) return inactiveColor;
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
    final washStrength = (0.42 + effective * 0.34).clamp(0.42, 0.76);
    return Color.lerp(inactiveColor, pure, washStrength)!;
  }

  /// Soft semi-transparent tint overlay for 2D anatomical atlases so muscle fibers show through.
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
