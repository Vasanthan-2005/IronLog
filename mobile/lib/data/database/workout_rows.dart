import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';

/// Stored sets and exercises of a workout, as the rest of the app works with them. The one place
/// for this, so that history, statistics, records and exports count the same.
extension WorkoutSetRow on WorkoutSet {
  WorkoutSetEntity toEntity({PreviousSetData? previous}) => WorkoutSetEntity(
    id: id,
    workoutExerciseId: workoutExerciseId,
    sortOrder: sortOrder,
    setType: SetType.fromDb(setType),
    weightGrams: weightGrams,
    reps: reps,
    durationSeconds: durationSeconds,
    distanceMm: distanceMm,
    isCompleted: isCompleted,
    completedAtMs: completedAtMs,
    notes: notes,
    previous: previous,
    assistanceGrams: assistanceGrams,
    manualEffectiveLoadGrams: manualEffectiveLoadGrams,
    rpeTenths: rpeTenths,
  );
}

extension WorkoutExerciseRow on WorkoutExercise {
  /// How the sets of this exercise count: as it was when the workout was done, and for what was
  /// not kept then as [exercise] is now.
  ExerciseCalculationProfile calculationProfile(
    Exercise? exercise, {
    List<String> secondaryMuscleIds = const [],
    List<String> stabilizerMuscleIds = const [],
  }) {
    double? share(int? basisPoints) => basisPoints == null ? null : basisPoints / 10000.0;
    return ExerciseCalculationEngine.resolveProfile(
      exerciseId: exerciseId,
      exerciseName: exerciseNameSnapshot,
      equipment: EquipmentType.fromDb(equipmentSnapshot),
      exerciseType: ExerciseType.fromDb(exerciseTypeSnapshot),
      primaryMuscleId: primaryMuscleIdSnapshot,
      secondaryMuscleIds: secondaryMuscleIds,
      stabilizerMuscleIds: stabilizerMuscleIds,
      resistanceModeOverride:
          ResistanceCalculationMode.fromDbOrNull(resistanceModeSnapshot) ??
          ResistanceCalculationMode.fromDbOrNull(exercise?.resistanceMode),
      bodyweightFactorOverride: share(bodyweightFactorBpsSnapshot ?? exercise?.bodyweightFactorBps),
      resistanceRatioOverride: share(resistanceRatioBpsSnapshot ?? exercise?.resistanceRatioBps),
      machineBaseWeightGramsOverride: machineBaseWeightGramsSnapshot ?? exercise?.machineBaseWeightGrams,
      isUnilateralOverride: isUnilateralSnapshot ?? exercise?.isUnilateral,
      supportsPerHandPairInputOverride: exercise?.supportsPerHandPair,
    );
  }
}
