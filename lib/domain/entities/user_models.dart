import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

@immutable
class UserProfileEntity {
  const UserProfileEntity({
    required this.id,
    required this.displayName,
    this.heightMm,
    this.targetWeightGrams,
    this.weeklyWorkoutGoal = 4,
    this.onboardingCompleted = false,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String displayName;
  final int? heightMm;
  final int? targetWeightGrams;
  final int weeklyWorkoutGoal;
  final bool onboardingCompleted;
  final int createdAtMs;
  final int updatedAtMs;

  UserProfileEntity copyWith({
    String? displayName,
    int? heightMm,
    int? targetWeightGrams,
    int? weeklyWorkoutGoal,
    bool? onboardingCompleted,
    int? updatedAtMs,
  }) {
    return UserProfileEntity(
      id: id,
      displayName: displayName ?? this.displayName,
      heightMm: heightMm ?? this.heightMm,
      targetWeightGrams: targetWeightGrams ?? this.targetWeightGrams,
      weeklyWorkoutGoal: weeklyWorkoutGoal ?? this.weeklyWorkoutGoal,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

@immutable
class UserSettingsEntity {
  const UserSettingsEntity({
    required this.id,
    this.themeMode = AppThemePreference.dark,
    this.themeVariant = AppThemeVariant.obsidianOrange,
    this.weightUnit = WeightUnit.kg,
    this.distanceUnit = DistanceUnit.km,
    this.measurementUnit = BodyMeasurementUnit.cm,
    this.weekStartDay = 1,
    this.defaultRestSeconds = 90,
    this.timerSoundEnabled = true,
    this.timerSoundKey = 'chime',
    this.timerVolume = 80,
    this.showRpe = true,
    this.previousValueMode = PreviousValueMode.allRoutines,
    this.keepScreenAwake = true,
    this.smartSupersetScrolling = true,
    this.hapticFeedback = true,
    this.prNotifications = true,
    this.includeWarmupsInPr = false,
    this.restTimerEnabled = true,
    required this.updatedAtMs,
  });

  final String id;
  final AppThemePreference themeMode;
  final AppThemeVariant themeVariant;
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final BodyMeasurementUnit measurementUnit;
  final int weekStartDay; // 1 = Monday .. 7 = Sunday
  final int defaultRestSeconds;
  final bool timerSoundEnabled;
  final String timerSoundKey;
  final int timerVolume; // 0..100 integer
  final bool showRpe;
  final PreviousValueMode previousValueMode;
  final bool keepScreenAwake;
  final bool smartSupersetScrolling;
  final bool hapticFeedback;
  final bool prNotifications;
  final bool includeWarmupsInPr;
  final bool restTimerEnabled;
  final int updatedAtMs;

  UserSettingsEntity copyWith({
    AppThemePreference? themeMode,
    AppThemeVariant? themeVariant,
    WeightUnit? weightUnit,
    DistanceUnit? distanceUnit,
    BodyMeasurementUnit? measurementUnit,
    int? weekStartDay,
    int? defaultRestSeconds,
    bool? timerSoundEnabled,
    String? timerSoundKey,
    int? timerVolume,
    bool? showRpe,
    PreviousValueMode? previousValueMode,
    bool? keepScreenAwake,
    bool? smartSupersetScrolling,
    bool? hapticFeedback,
    bool? prNotifications,
    bool? includeWarmupsInPr,
    bool? restTimerEnabled,
    int? updatedAtMs,
  }) {
    return UserSettingsEntity(
      id: id,
      themeMode: themeMode ?? this.themeMode,
      themeVariant: themeVariant ?? this.themeVariant,
      weightUnit: weightUnit ?? this.weightUnit,
      distanceUnit: distanceUnit ?? this.distanceUnit,
      measurementUnit: measurementUnit ?? this.measurementUnit,
      weekStartDay: weekStartDay ?? this.weekStartDay,
      defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
      timerSoundEnabled: timerSoundEnabled ?? this.timerSoundEnabled,
      timerSoundKey: timerSoundKey ?? this.timerSoundKey,
      timerVolume: timerVolume ?? this.timerVolume,
      showRpe: showRpe ?? this.showRpe,
      previousValueMode: previousValueMode ?? this.previousValueMode,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      smartSupersetScrolling:
          smartSupersetScrolling ?? this.smartSupersetScrolling,
      hapticFeedback: hapticFeedback ?? this.hapticFeedback,
      prNotifications: prNotifications ?? this.prNotifications,
      includeWarmupsInPr: includeWarmupsInPr ?? this.includeWarmupsInPr,
      restTimerEnabled: restTimerEnabled ?? this.restTimerEnabled,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}
