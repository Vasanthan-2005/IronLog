import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';

/// Typography scale tailored for workout telemetry, tabular numbers, and legibility.
abstract final class AppTypography {
  /// Named, so that components with a style of their own do not fall back to another font of the
  /// phone.
  static const String family = 'Roboto';

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextTheme buildTextTheme(Brightness brightness) {
    final primary = brightness == Brightness.dark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = brightness == Brightness.dark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    TextStyle style(double size, FontWeight weight, {double spacing = 0, double? height, Color? color}) => TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      height: height,
      color: color ?? primary,
    );

    return TextTheme(
      displaySmall: style(32, FontWeight.w800, spacing: -0.6),
      headlineMedium: style(24, FontWeight.w800, spacing: -0.4),
      headlineSmall: style(20, FontWeight.w700, spacing: -0.3),
      titleLarge: style(18, FontWeight.w700, spacing: -0.2),
      titleMedium: style(16, FontWeight.w600, spacing: -0.1),
      titleSmall: style(14, FontWeight.w600),
      bodyLarge: style(15, FontWeight.w500, height: 1.4),
      bodyMedium: style(14, FontWeight.w400, height: 1.4),
      bodySmall: style(12.5, FontWeight.w400, height: 1.35, color: secondary),
      labelLarge: style(14, FontWeight.w700),
      labelMedium: style(12, FontWeight.w600, color: secondary),
      labelSmall: style(11, FontWeight.w600, spacing: 0.1, color: secondary),
    );
  }

  static TextStyle metric(BuildContext context, {double size = 22}) {
    return Theme.of(context).textTheme.headlineSmall!.copyWith(
      fontSize: size,
      fontWeight: FontWeight.w800,
      fontFeatures: tabular,
    );
  }
}
