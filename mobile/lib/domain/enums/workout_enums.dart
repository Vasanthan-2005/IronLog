/// Supported exercise tracking formats.
enum ExerciseType {
  weightedReps('weighted_reps', 'Weighted Reps', true, true, false, false),
  bodyweightReps(
    'bodyweight_reps',
    'Bodyweight Reps',
    false,
    true,
    false,
    false,
  ),
  assistedBodyweight(
    'assisted_bodyweight',
    'Assisted Bodyweight',
    true,
    true,
    false,
    false,
  ),
  duration('duration', 'Duration', false, false, true, false),
  distance('distance', 'Distance', false, false, true, true),
  cardio('cardio', 'Cardio', false, false, true, true);

  const ExerciseType(
    this.dbValue,
    this.label,
    this.tracksWeight,
    this.tracksReps,
    this.tracksDuration,
    this.tracksDistance,
  );

  final String dbValue;
  final String label;
  final bool tracksWeight;
  final bool tracksReps;
  final bool tracksDuration;
  final bool tracksDistance;

  bool get isBodyweight =>
      this == ExerciseType.bodyweightReps ||
      this == ExerciseType.assistedBodyweight;

  /// Canonical 3-category exercise tracking modality:
  /// 1) weightBased (`Weight × Reps`)
  /// 2) repBased (`Total Reps` + optional bodyweight/external load)
  /// 3) durationBased (`Duration in seconds` — never forced into kg volume)
  ExerciseTrackingModality get trackingModality => switch (this) {
    ExerciseType.weightedReps => ExerciseTrackingModality.weightBased,
    ExerciseType.bodyweightReps ||
    ExerciseType.assistedBodyweight => ExerciseTrackingModality.repBased,
    ExerciseType.duration ||
    ExerciseType.distance ||
    ExerciseType.cardio => ExerciseTrackingModality.durationBased,
  };

  static ExerciseType fromDb(String value) {
    return ExerciseType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => ExerciseType.weightedReps,
    );
  }
}

/// Three canonical exercise volume tracking modalities across IronLog.
enum ExerciseTrackingModality {
  weightBased('weight_based', 'Weight-Based (Weight × Reps)'),
  repBased('rep_based', 'Rep-Based (Total Reps)'),
  durationBased('duration_based', 'Duration-Based (Seconds)');

  const ExerciseTrackingModality(this.dbValue, this.label);

  final String dbValue;
  final String label;
}

/// Supported equipment categories.
enum EquipmentType {
  barbell('barbell', 'Barbell'),
  dumbbell('dumbbell', 'Dumbbell'),
  kettlebell('kettlebell', 'Kettlebell'),
  machine('machine', 'Machine'),
  cable('cable', 'Cable'),
  bodyweight('bodyweight', 'Bodyweight'),
  resistanceBand('resistance_band', 'Resistance Band'),
  smithMachine('smith_machine', 'Smith Machine'),
  ezBar('ez_bar', 'EZ Bar'),
  trapBar('trap_bar', 'Trap Bar'),
  cardioMachine('cardio_machine', 'Cardio Machine'),
  other('other', 'Other');

  const EquipmentType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static EquipmentType fromDb(String value) {
    return EquipmentType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => EquipmentType.other,
    );
  }
}

/// Set classification inside routines and workouts.
enum SetType {
  normal('normal', 'Normal', ''),
  warmup('warmup', 'Warm-up', 'W'),
  failure('failure', 'Failure', 'F'),
  dropSet('drop_set', 'Drop Set', 'D'),
  partial('partial', 'Partial', 'P');

  const SetType(this.dbValue, this.label, this.shortBadge);

  final String dbValue;
  final String label;
  final String shortBadge;

  bool get isWorkingSet => this != SetType.warmup;

  double get workingSetCredit => switch (this) {
    SetType.warmup => 0.0,
    SetType.partial => 0.5,
    SetType.normal || SetType.failure || SetType.dropSet => 1.0,
  };

  static SetType fromDb(String value) {
    return SetType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => SetType.normal,
    );
  }
}

/// Lifecycle state of a workout session.
enum WorkoutStatus {
  inProgress('in_progress', 'In Progress'),
  completed('completed', 'Completed'),
  discarded('discarded', 'Discarded');

  const WorkoutStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static WorkoutStatus fromDb(String value) {
    return WorkoutStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => WorkoutStatus.completed,
    );
  }
}

/// Personal record categories calculated by the PR engine.
enum PersonalRecordType {
  heaviestWeight('heaviest_weight', 'Heaviest Weight'),
  estimated1Rm('estimated_1rm', 'Estimated 1RM'),
  bestReps('best_reps', 'Best Reps'),
  bestSetVolume('best_set_volume', 'Best Set Volume'),
  bestWorkoutVolume('best_workout_volume', 'Best Workout Volume'),
  longestDuration('longest_duration', 'Longest Duration'),
  greatestDistance('greatest_distance', 'Greatest Distance');

  const PersonalRecordType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static PersonalRecordType fromDb(String value) {
    return PersonalRecordType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => PersonalRecordType.heaviestWeight,
    );
  }
}

enum WeightUnit {
  kg('kg', 'kg'),
  lb('lb', 'lb');

  const WeightUnit(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static WeightUnit fromDb(String value) {
    return WeightUnit.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => WeightUnit.kg,
    );
  }
}

enum DistanceUnit {
  km('km', 'km'),
  mi('mi', 'mi'),
  m('m', 'm');

  const DistanceUnit(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static DistanceUnit fromDb(String value) {
    return DistanceUnit.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => DistanceUnit.km,
    );
  }
}

enum BodyMeasurementUnit {
  cm('cm', 'cm'),
  inch('in', 'in');

  const BodyMeasurementUnit(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static BodyMeasurementUnit fromDb(String value) {
    return BodyMeasurementUnit.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => BodyMeasurementUnit.cm,
    );
  }
}

enum AppThemePreference {
  dark('dark', 'Dark'),
  light('light', 'Light'),
  system('system', 'System');

  const AppThemePreference(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static AppThemePreference fromDb(String value) {
    return AppThemePreference.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => AppThemePreference.dark,
    );
  }
}

/// Curated 2-color visual identities pairing neutral black/light bases with an accent.
enum AppThemeVariant {
  obsidianOrange('obsidian_orange', 'Obsidian & Orange'),
  pitchCrimson('pitch_crimson', 'Black & Crimson'),
  midnightCobalt('midnight_cobalt', 'Midnight & Cobalt'),
  carbonVolt('carbon_volt', 'Carbon & Volt Lime'),
  onyxGold('onyx_gold', 'Onyx & Gold'),
  slateCyan('slate_cyan', 'Slate & Cyan'),
  voidViolet('void_violet', 'Void & Violet'),
  monochromeSteel('monochrome_steel', 'Monochrome Steel');

  const AppThemeVariant(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static AppThemeVariant fromDb(String value) {
    return AppThemeVariant.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => AppThemeVariant.obsidianOrange,
    );
  }
}

enum PreviousValueMode {
  allRoutines('all_routines', 'Last performance across all routines'),
  currentRoutine('current_routine', 'Last performance within current routine');

  const PreviousValueMode(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static PreviousValueMode fromDb(String value) {
    return PreviousValueMode.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => PreviousValueMode.allRoutines,
    );
  }
}

enum TimeFilterRange {
  sevenDays('1W', 7),
  thirtyDays('1M', 30),
  ninetyDays('3M', 90),
  sixMonths('6M', 180),
  oneYear('1Y', 365),
  allTime('All', null),
  custom('Custom', null);

  const TimeFilterRange(this.label, this.days);

  final String label;
  final int? days;
}

enum RestTimerMode {
  auto('auto', 'Auto'),
  manual('manual', 'Manual');

  const RestTimerMode(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static RestTimerMode fromDb(String value) {
    return RestTimerMode.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => RestTimerMode.auto,
    );
  }
}

enum BodyModelPreference {
  male('male', 'Male'),
  female('female', 'Female');

  const BodyModelPreference(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static BodyModelPreference fromDb(String value) {
    return BodyModelPreference.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => BodyModelPreference.male,
    );
  }
}

enum RestVibrationPattern {
  short('short', 'Short Pulse'),
  pulse('pulse', 'Double Pulse'),
  strong('strong', 'Strong Alert');

  const RestVibrationPattern(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static RestVibrationPattern fromDb(String value) {
    return RestVibrationPattern.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => RestVibrationPattern.pulse,
    );
  }
}

enum RestExerciseCategory {
  heavyCompound('Heavy Compound', 180, 300, 210),
  compoundHypertrophy('Compound Hypertrophy', 120, 180, 150),
  machineCompound('Machine Compound', 90, 150, 120),
  isolation('Isolation', 60, 120, 90),
  abdominal('Abdominal / Core', 45, 90, 60),
  superset('Superset Transition', 15, 60, 30);

  const RestExerciseCategory(
    this.label,
    this.minSeconds,
    this.maxSeconds,
    this.recommendedSeconds,
  );

  final String label;
  final int minSeconds;
  final int maxSeconds;
  final int recommendedSeconds;
}
