import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';

/// Semantic theme extension for surface tiers and workout status colors.
@immutable
class IronLogThemeExtension extends ThemeExtension<IronLogThemeExtension> {
  const IronLogThemeExtension({
    required this.surfaceElevated,
    required this.surfaceHighest,
    required this.border,
    required this.textMuted,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.gold,
    required this.goldSoft,
    required this.cyan,
    required this.cyanSoft,
  });

  final Color surfaceElevated;
  final Color surfaceHighest;
  final Color border;
  final Color textMuted;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color gold;
  final Color goldSoft;
  final Color cyan;
  final Color cyanSoft;

  static const dark = IronLogThemeExtension(
    surfaceElevated: AppColors.darkSurfaceElevated,
    surfaceHighest: AppColors.darkSurfaceHighest,
    border: AppColors.darkBorder,
    textMuted: AppColors.darkTextMuted,
    success: AppColors.success,
    successSoft: AppColors.successSoft,
    warning: AppColors.warning,
    warningSoft: AppColors.warningSoft,
    gold: AppColors.gold,
    goldSoft: AppColors.goldSoft,
    cyan: AppColors.cyan,
    cyanSoft: AppColors.cyanSoft,
  );

  static const light = IronLogThemeExtension(
    surfaceElevated: AppColors.lightSurfaceElevated,
    surfaceHighest: AppColors.lightSurfaceHighest,
    border: AppColors.lightBorder,
    textMuted: AppColors.lightTextMuted,
    success: AppColors.success,
    successSoft: AppColors.successSoft,
    warning: AppColors.warning,
    warningSoft: AppColors.warningSoft,
    gold: AppColors.gold,
    goldSoft: AppColors.goldSoft,
    cyan: AppColors.cyan,
    cyanSoft: AppColors.cyanSoft,
  );

  @override
  IronLogThemeExtension copyWith({
    Color? surfaceElevated,
    Color? surfaceHighest,
    Color? border,
    Color? textMuted,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? gold,
    Color? goldSoft,
    Color? cyan,
    Color? cyanSoft,
  }) {
    return IronLogThemeExtension(
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceHighest: surfaceHighest ?? this.surfaceHighest,
      border: border ?? this.border,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      gold: gold ?? this.gold,
      goldSoft: goldSoft ?? this.goldSoft,
      cyan: cyan ?? this.cyan,
      cyanSoft: cyanSoft ?? this.cyanSoft,
    );
  }

  @override
  IronLogThemeExtension lerp(
    covariant ThemeExtension<IronLogThemeExtension>? other,
    double t,
  ) {
    if (other is! IronLogThemeExtension) return this;
    return IronLogThemeExtension(
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceHighest: Color.lerp(surfaceHighest, other.surfaceHighest, t)!,
      border: Color.lerp(border, other.border, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldSoft: Color.lerp(goldSoft, other.goldSoft, t)!,
      cyan: Color.lerp(cyan, other.cyan, t)!,
      cyanSoft: Color.lerp(cyanSoft, other.cyanSoft, t)!,
    );
  }
}

abstract final class AppTheme {
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);
  static ThemeData get lightTheme => _buildTheme(Brightness.light);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final elevated = isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.lightSurfaceElevated;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.ember,
      onPrimary: Colors.white,
      primaryContainer: AppColors.emberSoft,
      onPrimaryContainer: isDark
          ? const Color(0xFFFFB49E)
          : AppColors.emberDark,
      secondary: AppColors.cyan,
      onSecondary: const Color(0xFF062024),
      secondaryContainer: AppColors.cyanSoft,
      onSecondaryContainer: isDark ? AppColors.cyan : const Color(0xFF0A6669),
      tertiary: AppColors.gold,
      onTertiary: const Color(0xFF281900),
      error: AppColors.danger,
      onError: Colors.white,
      surface: surface,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      outline: border,
      outlineVariant: border.withValues(alpha: 0.6),
      surfaceContainerHighest: elevated,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      textTheme: AppTypography.buildTextTheme(brightness),
      extensions: [
        isDark ? IronLogThemeExtension.dark : IronLogThemeExtension.light,
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: surface,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: surface,
              ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: AppColors.emberSoft,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.ember : textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? AppColors.ember : textSecondary,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.ember, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: elevated,
        contentTextStyle: TextStyle(color: textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          side: BorderSide(color: border),
        ),
      ),
    );
  }
}

extension IronLogThemeContext on BuildContext {
  IronLogThemeExtension get ironTheme =>
      Theme.of(this).extension<IronLogThemeExtension>() ??
      IronLogThemeExtension.dark;
}
