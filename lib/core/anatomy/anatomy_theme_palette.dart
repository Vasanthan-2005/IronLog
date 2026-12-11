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
    final hsl = HSLColor.fromColor(scheme.primary);
    final isAchromatic = hsl.saturation < 0.14;

    if (isAchromatic) {
      // Realistic warm anatomical base tones give strong contrast against gold/orange/crimson heat.
      return isDark
          ? const AnatomyThemePalette(
              isDark: true,
              heatLowColor: Color(0xFFFBBF24),
              heatMidColor: Color(0xFFFF6B2C),
              heatHighColor: Color(0xFFE11D48),
              inactiveColor: Color(0xFF5D4E4D),
              contextColor: Color(0xFF493E3D),
              studioBackground: Color(0xFF0E1420),
            )
          : const AnatomyThemePalette(
              isDark: false,
              heatLowColor: Color(0xFFD97706),
              heatMidColor: Color(0xFFEA580C),
              heatHighColor: Color(0xFFB91C1C),
              inactiveColor: Color(0xFFD6CBC2),
              contextColor: Color(0xFFC5BAB1),
              studioBackground: Color(0xFFF0F4FA),
            );
    }

    final baseHue = hsl.hue;
    final warmShift = isDark ? -18.0 : -14.0;
    final highHue = (baseHue + warmShift + 360.0) % 360.0;
    final lowHue = (baseHue + 18.0) % 360.0;

    if (isDark) {
      final low = HSLColor.fromAHSL(
        1.0,
        lowHue,
        (hsl.saturation * 0.88).clamp(0.62, 0.92),
        0.70,
      ).toColor();
      final mid = HSLColor.fromAHSL(
        1.0,
        baseHue,
        hsl.saturation.clamp(0.78, 0.98),
        0.56,
      ).toColor();
      final high = HSLColor.fromAHSL(
        1.0,
        highHue,
        0.96,
        0.48,
      ).toColor();

      return AnatomyThemePalette(
        isDark: true,
        heatLowColor: low,
        heatMidColor: mid,
        heatHighColor: high,
        inactiveColor: const Color(0xFF5D4E4D),
        contextColor: const Color(0xFF493E3D),
        studioBackground: Color.lerp(
          scheme.surface,
          const Color(0xFF090E18),
          0.58,
        )!,
      );
    }

    // Light themes need deeper saturation & lower lightness to stand out clearly.
    final lowLight = HSLColor.fromAHSL(
      1.0,
      lowHue,
      (hsl.saturation * 0.88).clamp(0.66, 0.94),
      0.54,
    ).toColor();
    final midLight = HSLColor.fromAHSL(
      1.0,
      baseHue,
      hsl.saturation.clamp(0.78, 0.98),
      0.43,
    ).toColor();
    final highLight = HSLColor.fromAHSL(
      1.0,
      highHue,
      0.95,
      0.34,
    ).toColor();

    return AnatomyThemePalette(
      isDark: false,
      heatLowColor: lowLight,
      heatMidColor: midLight,
      heatHighColor: highLight,
      inactiveColor: const Color(0xFFD6CBC2),
      contextColor: const Color(0xFFC5BAB1),
      studioBackground: const Color(0xFFF0F4FA),
    );
  }

  Color colorForScore(double score, {bool isSecondary = false}) {
    if (score <= 0.01) return inactiveColor;
    final effective = isSecondary
        ? (score * 0.72).clamp(0.12, 0.72)
        : score.clamp(0.14, 1.0);
    if (effective < 0.40) {
      return Color.lerp(heatLowColor, heatMidColor, effective / 0.40)!;
    }
    return Color.lerp(
      heatMidColor,
      heatHighColor,
      ((effective - 0.40) / 0.60).clamp(0.0, 1.0),
    )!;
  }

  Color? overlayColorForScore(double score, {bool isSecondary = false}) {
    if (score <= 0.01) return null;
    return colorForScore(score, isSecondary: isSecondary);
  }
}
