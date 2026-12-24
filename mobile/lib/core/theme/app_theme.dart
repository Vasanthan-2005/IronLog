import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Two-color palette descriptor pairing a neutral dark/light base with a primary accent.
@immutable
class ThemeVariantPalette {
  const ThemeVariantPalette({
    required this.variant,
    required this.darkAccent,
    required this.onDarkAccent,
    required this.lightAccent,
    required this.onLightAccent,
    required this.darkBackground,
    required this.darkSurface,
    required this.darkSurfaceElevated,
    required this.darkSurfaceHighest,
    required this.darkBorder,
  });

  final AppThemeVariant variant;
  final Color darkAccent;
  final Color onDarkAccent;
  final Color lightAccent;
  final Color onLightAccent;
  final Color darkBackground;
  final Color darkSurface;
  final Color darkSurfaceElevated;
  final Color darkSurfaceHighest;
  final Color darkBorder;

  static ThemeVariantPalette of(AppThemeVariant variant) {
    return switch (variant) {
      AppThemeVariant.obsidianOrange => const ThemeVariantPalette(
        variant: AppThemeVariant.obsidianOrange,
        darkAccent: AppColors.ember,
        onDarkAccent: Colors.white,
        lightAccent: Color(0xFFE0481C),
        onLightAccent: Colors.white,
        darkBackground: AppColors.darkBackground,
        darkSurface: AppColors.darkSurface,
        darkSurfaceElevated: AppColors.darkSurfaceElevated,
        darkSurfaceHighest: AppColors.darkSurfaceHighest,
        darkBorder: AppColors.darkBorder,
      ),
      AppThemeVariant.pitchCrimson => const ThemeVariantPalette(
        variant: AppThemeVariant.pitchCrimson,
        darkAccent: Color(0xFFFF3B53),
        onDarkAccent: Colors.white,
        lightAccent: Color(0xFFD9263D),
        onLightAccent: Colors.white,
        darkBackground: Color(0xFF040406),
        darkSurface: Color(0xFF0D0D12),
        darkSurfaceElevated: Color(0xFF16161F),
        darkSurfaceHighest: Color(0xFF20202C),
        darkBorder: Color(0xFF2A2A38),
      ),
      AppThemeVariant.midnightCobalt => const ThemeVariantPalette(
        variant: AppThemeVariant.midnightCobalt,
        darkAccent: Color(0xFF3B82F6),
        onDarkAccent: Colors.white,
        lightAccent: Color(0xFF2563EB),
        onLightAccent: Colors.white,
        darkBackground: Color(0xFF070C15),
        darkSurface: Color(0xFF0F1726),
        darkSurfaceElevated: Color(0xFF172236),
        darkSurfaceHighest: Color(0xFF213049),
        darkBorder: Color(0xFF293B59),
      ),
      AppThemeVariant.carbonVolt => const ThemeVariantPalette(
        variant: AppThemeVariant.carbonVolt,
        darkAccent: Color(0xFFA3E635),
        onDarkAccent: Color(0xFF0E1702),
        lightAccent: Color(0xFF4D7C0F),
        onLightAccent: Colors.white,
        darkBackground: Color(0xFF080A09),
        darkSurface: Color(0xFF111513),
        darkSurfaceElevated: Color(0xFF191F1C),
        darkSurfaceHighest: Color(0xFF242D28),
        darkBorder: Color(0xFF2E3833),
      ),
      AppThemeVariant.onyxGold => const ThemeVariantPalette(
        variant: AppThemeVariant.onyxGold,
        darkAccent: Color(0xFFF5B731),
        onDarkAccent: Color(0xFF211600),
        lightAccent: Color(0xFFB45309),
        onLightAccent: Colors.white,
        darkBackground: Color(0xFF0B0A08),
        darkSurface: Color(0xFF14120E),
        darkSurfaceElevated: Color(0xFF1E1A14),
        darkSurfaceHighest: Color(0xFF2A241B),
        darkBorder: Color(0xFF362F23),
      ),
      AppThemeVariant.slateCyan => const ThemeVariantPalette(
        variant: AppThemeVariant.slateCyan,
        darkAccent: Color(0xFF06B6D4),
        onDarkAccent: Color(0xFF021A1F),
        lightAccent: Color(0xFF0E7490),
        onLightAccent: Colors.white,
        darkBackground: Color(0xFF070F14),
        darkSurface: Color(0xFF0F1B22),
        darkSurfaceElevated: Color(0xFF162730),
        darkSurfaceHighest: Color(0xFF1F3541),
        darkBorder: Color(0xFF284250),
      ),
      AppThemeVariant.voidViolet => const ThemeVariantPalette(
        variant: AppThemeVariant.voidViolet,
        darkAccent: Color(0xFFA855F7),
        onDarkAccent: Colors.white,
        lightAccent: Color(0xFF7E22CE),
        onLightAccent: Colors.white,
        darkBackground: Color(0xFF0A0812),
        darkSurface: Color(0xFF130F21),
        darkSurfaceElevated: Color(0xFF1D1730),
        darkSurfaceHighest: Color(0xFF292142),
        darkBorder: Color(0xFF352C52),
      ),
      AppThemeVariant.monochromeSteel => const ThemeVariantPalette(
        variant: AppThemeVariant.monochromeSteel,
        darkAccent: Color(0xFFE2E8F0),
        onDarkAccent: Color(0xFF0B0E14),
        lightAccent: Color(0xFF111827),
        onLightAccent: Colors.white,
        darkBackground: Color(0xFF060608),
        darkSurface: Color(0xFF101014),
        darkSurfaceElevated: Color(0xFF1A1A20),
        darkSurfaceHighest: Color(0xFF25252D),
        darkBorder: Color(0xFF30303A),
      ),
    };
  }
}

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
  static ThemeData get darkTheme =>
      darkThemeFor(AppThemeVariant.obsidianOrange);
  static ThemeData get lightTheme =>
      lightThemeFor(AppThemeVariant.obsidianOrange);

  static ThemeData darkThemeFor(AppThemeVariant variant) =>
      _buildTheme(Brightness.dark, ThemeVariantPalette.of(variant));

  static ThemeData lightThemeFor(AppThemeVariant variant) =>
      _buildTheme(Brightness.light, ThemeVariantPalette.of(variant));

  static ThemeData _buildTheme(
    Brightness brightness,
    ThemeVariantPalette palette,
  ) {
    final isDark = brightness == Brightness.dark;
    final accent = isDark ? palette.darkAccent : palette.lightAccent;
    final onAccent = isDark ? palette.onDarkAccent : palette.onLightAccent;
    final accentSoft = accent.withValues(alpha: isDark ? 0.16 : 0.12);
    final accentContainerText = isDark
        ? Color.lerp(accent, Colors.white, 0.35)!
        : accent;

    final bg = isDark ? palette.darkBackground : AppColors.lightBackground;
    final surface = isDark ? palette.darkSurface : AppColors.lightSurface;
    final elevated = isDark
        ? palette.darkSurfaceElevated
        : AppColors.lightSurfaceElevated;
    final highest = isDark
        ? palette.darkSurfaceHighest
        : AppColors.lightSurfaceHighest;
    final border = isDark ? palette.darkBorder : AppColors.lightBorder;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: accentSoft,
      onPrimaryContainer: accentContainerText,
      secondary: Color.lerp(accent, textPrimary, 0.25)!,
      onSecondary: onAccent,
      secondaryContainer: accentSoft,
      onSecondaryContainer: accentContainerText,
      tertiary: AppColors.gold,
      onTertiary: const Color(0xFF281900),
      error: AppColors.danger,
      onError: Colors.white,
      surface: surface,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      outline: border,
      outlineVariant: border.withValues(alpha: 0.6),
      surfaceContainerHighest: highest,
    );

    final ext =
        (isDark ? IronLogThemeExtension.dark : IronLogThemeExtension.light)
            .copyWith(
              surfaceElevated: elevated,
              surfaceHighest: highest,
              border: border,
              cyan: colorScheme.secondary,
              cyanSoft: accentSoft,
            );

    final text = AppTypography.buildTextTheme(brightness);
    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md));

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      textTheme: text,
      extensions: [ext],
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.headlineSmall!.copyWith(fontSize: 19, fontWeight: FontWeight.w800),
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
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: accent,
        labelColor: accent,
        unselectedLabelColor: textSecondary,
        dividerColor: border.withValues(alpha: 0.7),
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge!.copyWith(fontWeight: FontWeight.w500),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: highest,
        circularTrackColor: highest,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        height: 66,
        indicatorColor: accentSoft,
        surfaceTintColor: Colors.transparent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return text.labelSmall!.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: selected ? 23 : 21,
            color: selected ? accent : textSecondary,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: rounded,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: border),
          shape: rounded,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: rounded, textStyle: text.labelLarge),
      ),
      // Solid, so that nothing below shines through the button.
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: onAccent,
        elevation: 3,
        highlightElevation: 5,
        shape: rounded,
        extendedTextStyle: text.labelLarge,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? accent : elevated,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? onAccent : textSecondary,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: border)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
          ),
          textStyle: WidgetStatePropertyAll(text.labelLarge!.copyWith(fontSize: 13)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: textSecondary,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall,
        leadingAndTrailingTextStyle: text.bodySmall,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium!.copyWith(color: textSecondary),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: elevated,
        surfaceTintColor: Colors.transparent,
        textStyle: text.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          side: BorderSide(color: border),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elevated,
        hintStyle: text.bodyMedium!.copyWith(color: textSecondary),
        labelStyle: text.bodyMedium!.copyWith(color: textSecondary),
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
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: elevated,
        contentTextStyle: text.bodyMedium,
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
