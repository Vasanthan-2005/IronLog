import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// How resistance and effective load are determined for an exercise.
enum ResistanceCalculationMode {
  externalWeight('external_weight', 'External Weight'),
  dumbbellPairOrSingle('dumbbell_pair_or_single', 'Dumbbell Load'),
  bodyweightPercent('bodyweight_percent', 'Bodyweight % + Load'),
  bodyweightPlusExternal('bodyweight_plus_external', 'Bodyweight + Added Load'),
  assistedBodyweight('assisted_bodyweight', 'Assisted Bodyweight'),
  machineWithRatio('machine_with_ratio', 'Machine Resistance'),
  cableStack('cable_stack', 'Cable Stack'),
  resistanceBand('resistance_band', 'Resistance Band'),
  isometricDuration('isometric_duration', 'Isometric Hold'),
  cardioOrDistance('cardio_or_distance', 'Cardio / Distance');

  const ResistanceCalculationMode(this.dbValue, this.label);
  final String dbValue;
  final String label;

  bool get usesBodyweight =>
      this == ResistanceCalculationMode.bodyweightPercent ||
      this == ResistanceCalculationMode.bodyweightPlusExternal ||
      this == ResistanceCalculationMode.assistedBodyweight;

  bool get isRepetitionResistance =>
      this != ResistanceCalculationMode.isometricDuration &&
      this != ResistanceCalculationMode.cardioOrDistance;

  static ResistanceCalculationMode? fromDbOrNull(String? value) {
    if (value == null || value.isEmpty) return null;
    for (final mode in values) {
      if (mode.dbValue == value) return mode;
    }
    return null;
  }
}

/// How entered set weight should be interpreted for dumbbell / bilateral inputs.
enum LoadInputMode {
  combinedTotal('combined_total', 'Combined Total'),
  perHand('per_hand', 'Per Dumbbell (×2)'),
  perSideSingle('per_side_single', 'Single Side');

  const LoadInputMode(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static LoadInputMode fromDb(String? value) => LoadInputMode.values.firstWhere(
    (e) => e.dbValue == value,
    orElse: () => LoadInputMode.combinedTotal,
  );
}

/// Muscle involvement tier for fractional working-set & volume attribution.
enum MuscleContributionRole {
  primary('primary', 'Primary', 1.0),
  secondary('secondary', 'Secondary', 0.5),
  stabilizer('stabilizer', 'Stabilizer', 0.0);

  const MuscleContributionRole(this.dbValue, this.label, this.defaultSetCredit);
  final String dbValue;
  final String label;
  final double defaultSetCredit;

  static MuscleContributionRole fromDb(String? value) =>
      MuscleContributionRole.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => MuscleContributionRole.secondary,
      );
}

/// Modality-specific progressive overload signal categories.
enum OverloadModality {
  weightedStrength('Weighted Strength'),
  bodyweightRepsAndLoad('Bodyweight Endurance & Load'),
  assistedBodyweight('Assisted Reduction'),
  isometricHold('Isometric Duration & Load'),
  unilateralPerSide('Unilateral Per-Side'),
  cardioDistance('Cardio / Conditioning');

  const OverloadModality(this.label);
  final String label;
}

@immutable
class MuscleContributionSpec {
  const MuscleContributionSpec({
    required this.muscleId,
    required this.role,
    required this.setCredit,
    required this.volumeCredit,
  });

  final String muscleId;
  final MuscleContributionRole role;

  /// Direct = 1.0, Indirect fractional = 0.5 (or calibrated), Stabilizer = 0.0.
  final double setCredit;

  /// Attribution weight for weekly volume per muscle group (1.0 / 0.5 / 0.0).
  final double volumeCredit;
}

@immutable
class ExerciseCalculationProfile {
  const ExerciseCalculationProfile({
    required this.exerciseId,
    required this.exerciseName,
    required this.equipment,
    required this.exerciseType,
    required this.resistanceMode,
    required this.isCompound,
    required this.isUnilateral,
    required this.supportsPerHandPairInput,
    required this.primaryMuscleId,
    required this.secondaryMuscleIds,
    required this.stabilizerMuscleIds,
    this.bodyweightFactor,
    this.resistanceRatio,
    this.machineBaseWeightGrams,
    this.ratioKnown = true,
    this.requiresConfiguration = false,
    this.configurationNote,
    this.contributions = const [],
  });

  final String exerciseId;
  final String exerciseName;
  final EquipmentType equipment;
  final ExerciseType exerciseType;
  final ResistanceCalculationMode resistanceMode;
  final bool isCompound;
  final bool isUnilateral;
  final bool supportsPerHandPairInput;
  final String primaryMuscleId;
  final List<String> secondaryMuscleIds;
  final List<String> stabilizerMuscleIds;

  /// Fraction of body weight moved in closed-chain / BW movements (e.g. 0.65).
  final double? bodyweightFactor;

  /// Mechanical advantage multiplier when configured (e.g. 0.5 pulley, 0.707 sled).
  /// Null if unknown so the engine never invents arbitrary ratios.
  final double? resistanceRatio;

  /// Unloaded carriage/bar/sled tare mass in grams when configured by the user.
  final int? machineBaseWeightGrams;

  final bool ratioKnown;
  final bool requiresConfiguration;
  final String? configurationNote;
  final List<MuscleContributionSpec> contributions;

  bool get dependsOnBodyweight =>
      resistanceMode == ResistanceCalculationMode.bodyweightPercent ||
      resistanceMode == ResistanceCalculationMode.bodyweightPlusExternal ||
      resistanceMode == ResistanceCalculationMode.assistedBodyweight ||
      (resistanceMode == ResistanceCalculationMode.isometricDuration &&
          bodyweightFactor != null &&
          bodyweightFactor! > 0);

  /// True for isometric holds and pure duration exercises (never forced into kg volume).
  bool get isDurationBased =>
      exerciseType == ExerciseType.duration ||
      resistanceMode == ResistanceCalculationMode.isometricDuration;
}

@immutable
class SetValidationResult {
  const SetValidationResult({
    this.isValid = true,
    this.errors = const [],
    this.warnings = const [],
  });

  final bool isValid;
  final List<String> errors;
  final List<String> warnings;

  static const SetValidationResult ok = SetValidationResult();
}

@immutable
class SetCalculationResult {
  const SetCalculationResult({
    required this.setId,
    required this.exerciseId,
    required this.setType,
    required this.resistanceMode,
    required this.isCompleted,
    required this.qualifiesAsWorkingSet,
    required this.workingSetCredit,
    required this.reps,
    required this.durationSeconds,
    required this.distanceMm,
    required this.externalLoadGrams,
    required this.estimatedEffectiveLoadGrams,
    required this.bodyweightLoadComponentGrams,
    required this.assistanceGrams,
    required this.externalVolumeGramReps,
    required this.estimatedEffectiveVolumeGramReps,
    required this.bodyweightVolumeGramReps,
    required this.isometricDurationSeconds,
    this.completedDurationSeconds = 0,
    required this.isometricExternalLoadGrams,
    required this.isometricEffectiveLoadGrams,
    required this.isEstimated,
    required this.isManualOverride,
    required this.requiresBodyweightInput,
    required this.requiresConfiguration,
    required this.isUnilateral,
    this.warnings = const [],
  });

  final String setId;
  final String exerciseId;
  final SetType setType;
  final ResistanceCalculationMode resistanceMode;
  final bool isCompleted;
  final bool qualifiesAsWorkingSet;
  final double workingSetCredit;
  final int reps;
  final int durationSeconds;
  final int distanceMm;

  /// External added / stack / bar / dumbbell resistance in grams.
  final int externalLoadGrams;

  /// Null when calculation requires user bodyweight and bodyweight is missing
  /// (never fabricated!).
  final int? estimatedEffectiveLoadGrams;

  /// Bodyweight portion in grams (when applicable & bodyweight is available).
  final int bodyweightLoadComponentGrams;

  /// Counterweight / band assistance deducted in grams.
  final int assistanceGrams;

  /// External resistance volume (grams * reps). Always 0 for isometrics & cardio.
  final int externalVolumeGramReps;

  /// Estimated effective resistance volume (grams * reps). Always 0 for isometrics & cardio.
  final int estimatedEffectiveVolumeGramReps;

  /// Portion of effective volume coming from bodyweight / weighted-BW / assisted exercises.
  final int bodyweightVolumeGramReps;

  /// Isometric duration tracked separately without converting seconds to reps.
  final int isometricDurationSeconds;

  /// Completed set duration in seconds (populated for all duration-based / cardio sets).
  final int completedDurationSeconds;
  final int isometricExternalLoadGrams;
  final int? isometricEffectiveLoadGrams;

  final bool isEstimated;
  final bool isManualOverride;
  final bool requiresBodyweightInput;
  final bool requiresConfiguration;
  final bool isUnilateral;
  final List<String> warnings;
}

@immutable
class ExerciseVolumeSummary {
  const ExerciseVolumeSummary({
    required this.exerciseId,
    required this.exerciseName,
    required this.profile,
    required this.completedSetCount,
    required this.workingSetCount,
    required this.totalWorkingSetCredit,
    required this.totalReps,
    required this.externalVolumeGramReps,
    required this.rawAllSetsExternalVolumeGramReps,
    this.rawAllSetsEstimatedEffectiveVolumeGramReps = 0,
    required this.estimatedEffectiveVolumeGramReps,
    required this.bodyweightVolumeGramReps,
    required this.isometricDurationSeconds,
    required this.isometricSetCount,
    this.totalDurationSeconds = 0,
    this.rawAllSetsDurationSeconds = 0,
    this.bestDurationSeconds = 0,
    required this.peakExternalLoadGrams,
    required this.peakEstimatedEffectiveLoadGrams,
    required this.hasUnresolvedBodyweight,
    required this.requiresConfiguration,
    required this.setResults,
  });

  final String exerciseId;
  final String exerciseName;
  final ExerciseCalculationProfile profile;
  final int completedSetCount;
  final int workingSetCount;
  final double totalWorkingSetCredit;
  final int totalReps;

  /// Qualifying working sets external volume (excludes warm-ups).
  final int externalVolumeGramReps;

  /// Legacy-compatible completed sets external volume (includes warm-ups if logged).
  final int rawAllSetsExternalVolumeGramReps;

  /// All completed sets estimated effective volume (includes bodyweight factor & warm-ups if logged).
  final int rawAllSetsEstimatedEffectiveVolumeGramReps;

  /// Qualifying working sets estimated effective volume (excludes warm-ups).
  final int estimatedEffectiveVolumeGramReps;
  final int bodyweightVolumeGramReps;
  final int isometricDurationSeconds;
  final int isometricSetCount;

  /// Completed duration volume in seconds across all duration-based exercises (Plank, Dead Hang, Jump Rope, etc.).
  final int totalDurationSeconds;

  /// Completed duration across all sets (including warm-ups if logged).
  final int rawAllSetsDurationSeconds;

  /// Longest single completed set duration in seconds (for PR & summary display).
  final int bestDurationSeconds;
  final int peakExternalLoadGrams;
  final int? peakEstimatedEffectiveLoadGrams;
  final bool hasUnresolvedBodyweight;
  final bool requiresConfiguration;
  final List<SetCalculationResult> setResults;

  int get combinedDisplayVolumeGramReps => profile.isDurationBased
      ? 0
      : (profile.dependsOnBodyweight
            ? (rawAllSetsEstimatedEffectiveVolumeGramReps >
                      rawAllSetsExternalVolumeGramReps
                  ? rawAllSetsEstimatedEffectiveVolumeGramReps
                  : rawAllSetsExternalVolumeGramReps)
            : rawAllSetsExternalVolumeGramReps);
}

@immutable
class MuscleStimulationBucket {
  const MuscleStimulationBucket({
    required this.muscleId,
    this.directSets = 0.0,
    this.indirectSets = 0.0,
    this.stabilizerExposures = 0,
    this.externalVolumeGramReps = 0,
    this.effectiveVolumeGramReps = 0,
    this.isometricDurationSeconds = 0,
  });

  final String muscleId;
  final double directSets;
  final double indirectSets;
  final int stabilizerExposures;
  final int externalVolumeGramReps;
  final int effectiveVolumeGramReps;
  final int isometricDurationSeconds;

  double get totalFractionalSets => directSets + indirectSets;
}

@immutable
class WorkoutCalculationSummary {
  const WorkoutCalculationSummary({
    required this.completedSetCount,
    required this.workingSetCount,
    required this.totalReps,
    required this.externalVolumeGramReps,
    required this.rawAllSetsExternalVolumeGramReps,
    this.rawAllSetsEstimatedEffectiveVolumeGramReps = 0,
    required this.estimatedEffectiveVolumeGramReps,
    required this.bodyweightVolumeGramReps,
    required this.isometricDurationSeconds,
    required this.isometricSetCount,
    this.totalDurationVolumeSeconds = 0,
    this.durationExerciseSetCount = 0,
    required this.hasUnresolvedBodyweight,
    required this.exercisesWithConfigurationHints,
    required this.exerciseSummaries,
    required this.muscleStimulation,
  });

  final int completedSetCount;
  final int workingSetCount;
  final int totalReps;
  final int externalVolumeGramReps;
  final int rawAllSetsExternalVolumeGramReps;
  final int rawAllSetsEstimatedEffectiveVolumeGramReps;
  final int estimatedEffectiveVolumeGramReps;
  final int bodyweightVolumeGramReps;
  final int isometricDurationSeconds;
  final int isometricSetCount;

  /// Total completed set duration across all duration-based exercises in the workout (seconds).
  final int totalDurationVolumeSeconds;

  /// Total completed sets for duration-based exercises in the workout.
  final int durationExerciseSetCount;
  final bool hasUnresolvedBodyweight;
  final int exercisesWithConfigurationHints;
  final Map<String, ExerciseVolumeSummary> exerciseSummaries;
  final Map<String, MuscleStimulationBucket> muscleStimulation;

  int get combinedDisplayVolumeGramReps => exerciseSummaries.values.fold<int>(
    0,
    (sum, ex) => sum + ex.combinedDisplayVolumeGramReps,
  );
}
