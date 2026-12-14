import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

@immutable
class UserProfileEntity {
  const UserProfileEntity({
    required this.id,
    required this.displayName,
    this.gender = BodyModelPreference.male,
    this.dobMs,
    this.heightMm,
    this.currentWeightGrams,
    this.targetWeightGrams,
    this.weeklyWorkoutGoal = 4,
    this.onboardingCompleted = false,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String displayName;
  final BodyModelPreference gender;
  final int? dobMs;
  final int? heightMm;
  final int? currentWeightGrams;
  final int? targetWeightGrams;
  final int weeklyWorkoutGoal;
  final bool onboardingCompleted;
  final int createdAtMs;
  final int updatedAtMs;

  UserProfileEntity copyWith({
    String? displayName,
    BodyModelPreference? gender,
    int? dobMs,
    bool clearDob = false,
    int? heightMm,
    bool clearHeight = false,
    int? currentWeightGrams,
    bool clearCurrentWeight = false,
    int? targetWeightGrams,
    bool clearTargetWeight = false,
    int? weeklyWorkoutGoal,
    bool? onboardingCompleted,
    int? updatedAtMs,
  }) {
    return UserProfileEntity(
      id: id,
      displayName: displayName ?? this.displayName,
      gender: gender ?? this.gender,
      dobMs: clearDob ? null : (dobMs ?? this.dobMs),
      heightMm: clearHeight ? null : (heightMm ?? this.heightMm),
      currentWeightGrams: clearCurrentWeight
          ? null
          : (currentWeightGrams ?? this.currentWeightGrams),
      targetWeightGrams: clearTargetWeight
          ? null
          : (targetWeightGrams ?? this.targetWeightGrams),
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
    this.weekStartDay = 7,
    this.defaultRestSeconds = 90,
    this.betweenExercisesRestSeconds = 150,
    this.timerSoundEnabled = true,
    this.timerSoundKey = 'cling',
    this.timerVolume = 85,
    this.previousValueMode = PreviousValueMode.allRoutines,
    this.keepScreenAwake = true,
    this.smartSupersetScrolling = true,
    this.hapticFeedback = true,
    this.prNotifications = true,
    this.prSoundKey = 'champion',
    this.prSoundEnabled = true,
    this.prSoundVolume = 85,
    this.includeWarmupsInPr = false,
    this.restTimerEnabled = true,
    this.restTimerMode = RestTimerMode.auto,
    this.bodyModel = BodyModelPreference.male,
    this.restCompletionNotification = true,
    this.vibrationPattern = RestVibrationPattern.pulse,
    this.activeSplitId,
    this.activeSplitFolderId,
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
  final int betweenExercisesRestSeconds;
  final bool timerSoundEnabled;
  final String timerSoundKey;
  final int timerVolume; // 0..100 integer
  final PreviousValueMode previousValueMode;
  final bool keepScreenAwake;
  final bool smartSupersetScrolling;
  final bool hapticFeedback;
  final bool prNotifications;
  final String prSoundKey;
  final bool prSoundEnabled;
  final int prSoundVolume;
  final bool includeWarmupsInPr;
  final bool restTimerEnabled;
  final RestTimerMode restTimerMode;
  final BodyModelPreference bodyModel;
  final bool restCompletionNotification;
  final RestVibrationPattern vibrationPattern;
  final String? activeSplitId;
  final String? activeSplitFolderId;
  final int updatedAtMs;

  UserSettingsEntity copyWith({
    AppThemePreference? themeMode,
    AppThemeVariant? themeVariant,
    WeightUnit? weightUnit,
    DistanceUnit? distanceUnit,
    BodyMeasurementUnit? measurementUnit,
    int? weekStartDay,
    int? defaultRestSeconds,
    int? betweenExercisesRestSeconds,
    bool? timerSoundEnabled,
    String? timerSoundKey,
    int? timerVolume,
    PreviousValueMode? previousValueMode,
    bool? keepScreenAwake,
    bool? smartSupersetScrolling,
    bool? hapticFeedback,
    bool? prNotifications,
    String? prSoundKey,
    bool? prSoundEnabled,
    int? prSoundVolume,
    bool? includeWarmupsInPr,
    bool? restTimerEnabled,
    RestTimerMode? restTimerMode,
    BodyModelPreference? bodyModel,
    bool? restCompletionNotification,
    RestVibrationPattern? vibrationPattern,
    String? Function()? activeSplitId,
    String? Function()? activeSplitFolderId,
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
      betweenExercisesRestSeconds:
          betweenExercisesRestSeconds ?? this.betweenExercisesRestSeconds,
      timerSoundEnabled: timerSoundEnabled ?? this.timerSoundEnabled,
      timerSoundKey: timerSoundKey ?? this.timerSoundKey,
      timerVolume: timerVolume ?? this.timerVolume,
      previousValueMode: previousValueMode ?? this.previousValueMode,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      smartSupersetScrolling:
          smartSupersetScrolling ?? this.smartSupersetScrolling,
      hapticFeedback: hapticFeedback ?? this.hapticFeedback,
      prNotifications: prNotifications ?? this.prNotifications,
      prSoundKey: prSoundKey ?? this.prSoundKey,
      prSoundEnabled: prSoundEnabled ?? this.prSoundEnabled,
      prSoundVolume: prSoundVolume ?? this.prSoundVolume,
      includeWarmupsInPr: includeWarmupsInPr ?? this.includeWarmupsInPr,
      restTimerEnabled: restTimerEnabled ?? this.restTimerEnabled,
      restTimerMode: restTimerMode ?? this.restTimerMode,
      bodyModel: bodyModel ?? this.bodyModel,
      restCompletionNotification:
          restCompletionNotification ?? this.restCompletionNotification,
      vibrationPattern: vibrationPattern ?? this.vibrationPattern,
      activeSplitId: activeSplitId != null
          ? activeSplitId()
          : this.activeSplitId,
      activeSplitFolderId: activeSplitFolderId != null
          ? activeSplitFolderId()
          : this.activeSplitFolderId,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}
