import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';

@immutable
class PreviousSetData {
  const PreviousSetData({
    this.weightGrams,
    this.reps,
    this.durationSeconds,
    this.distanceMm,
  });

  final int? weightGrams;
  final int? reps;
  final int? durationSeconds;
  final int? distanceMm;
}

@immutable
class WorkoutSetEntity {
  const WorkoutSetEntity({
    required this.id,
    required this.workoutExerciseId,
    required this.sortOrder,
    this.setType = SetType.normal,
    this.weightGrams,
    this.reps,
    this.durationSeconds,
    this.distanceMm,
    this.isCompleted = false,
    this.completedAtMs,
    this.notes = '',
    this.previous,
    this.assistanceGrams,
    this.manualEffectiveLoadGrams,
    this.rpeTenths,
  });

  final String id;
  final String workoutExerciseId;
  final int sortOrder;
  final SetType setType;
  final int? weightGrams;
  final int? reps;
  final int? durationSeconds;
  final int? distanceMm;
  final bool isCompleted;
  final int? completedAtMs;
  final String notes;
  final PreviousSetData? previous;
  final int? assistanceGrams;
  final int? manualEffectiveLoadGrams;

  /// Rate of perceived exertion × 10 (e.g. 85 = RPE 8.5), when recorded.
  final int? rpeTenths;

  WorkoutSetEntity copyWith({
    int? sortOrder,
    SetType? setType,
    int? Function()? weightGrams,
    int? Function()? reps,
    int? Function()? durationSeconds,
    int? Function()? distanceMm,
    bool? isCompleted,
    int? Function()? completedAtMs,
    String? notes,
    PreviousSetData? Function()? previous,
    int? Function()? assistanceGrams,
    int? Function()? manualEffectiveLoadGrams,
  }) {
    return WorkoutSetEntity(
      id: id,
      workoutExerciseId: workoutExerciseId,
      sortOrder: sortOrder ?? this.sortOrder,
      setType: setType ?? this.setType,
      weightGrams: weightGrams != null ? weightGrams() : this.weightGrams,
      reps: reps != null ? reps() : this.reps,
      durationSeconds: durationSeconds != null
          ? durationSeconds()
          : this.durationSeconds,
      distanceMm: distanceMm != null ? distanceMm() : this.distanceMm,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAtMs: completedAtMs != null
          ? completedAtMs()
          : this.completedAtMs,
      notes: notes ?? this.notes,
      previous: previous != null ? previous() : this.previous,
      assistanceGrams: assistanceGrams != null
          ? assistanceGrams()
          : this.assistanceGrams,
      manualEffectiveLoadGrams: manualEffectiveLoadGrams != null
          ? manualEffectiveLoadGrams()
          : this.manualEffectiveLoadGrams,
      rpeTenths: rpeTenths,
    );
  }
}

@immutable
class WorkoutExerciseEntity {
  const WorkoutExerciseEntity({
    required this.id,
    required this.workoutId,
    required this.exerciseId,
    required this.exerciseName,
    required this.exerciseType,
    required this.equipment,
    required this.primaryMuscleId,
    this.primaryMuscleSlug,
    required this.sortOrder,
    this.supersetGroupId,
    this.supersetOrder,
    this.restSeconds = 90,
    this.notes = '',
    this.sets = const [],
    this.previousCompletedSetCount = 0,
    this.previousSessionVolumeGramReps = 0,
    this.previousBestWeightGrams = 0,
    this.resistanceModeSnapshot,
    this.bodyweightFactorBpsSnapshot,
    this.resistanceRatioBpsSnapshot,
    this.machineBaseWeightGramsSnapshot,
    this.isUnilateralSnapshot,
    this.loadInputMode = LoadInputMode.combinedTotal,
    this.secondaryMuscleIds = const [],
    this.stabilizerMuscleIds = const [],
  });

  final String id;
  final String workoutId;
  final String exerciseId;
  final String exerciseName;
  final ExerciseType exerciseType;
  final EquipmentType equipment;
  final String primaryMuscleId;
  final String? primaryMuscleSlug;
  final int sortOrder;
  final String? supersetGroupId;
  final int? supersetOrder;
  final int restSeconds;
  final String notes;
  final List<WorkoutSetEntity> sets;
  final int previousCompletedSetCount;
  final int previousSessionVolumeGramReps;
  final int previousBestWeightGrams;
  final ResistanceCalculationMode? resistanceModeSnapshot;
  final int? bodyweightFactorBpsSnapshot;
  final int? resistanceRatioBpsSnapshot;
  final int? machineBaseWeightGramsSnapshot;
  final bool? isUnilateralSnapshot;
  final LoadInputMode loadInputMode;
  final List<String> secondaryMuscleIds;
  final List<String> stabilizerMuscleIds;

  ExerciseCalculationProfile get calculationProfile =>
      ExerciseCalculationEngine.resolveProfile(
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        equipment: equipment,
        exerciseType: exerciseType,
        primaryMuscleId: primaryMuscleId,
        secondaryMuscleIds: secondaryMuscleIds,
        stabilizerMuscleIds: stabilizerMuscleIds,
        resistanceModeOverride: resistanceModeSnapshot,
        bodyweightFactorOverride: bodyweightFactorBpsSnapshot != null
            ? bodyweightFactorBpsSnapshot! / 10000.0
            : null,
        resistanceRatioOverride: resistanceRatioBpsSnapshot != null
            ? resistanceRatioBpsSnapshot! / 10000.0
            : null,
        machineBaseWeightGramsOverride: machineBaseWeightGramsSnapshot,
        isUnilateralOverride: isUnilateralSnapshot,
      );

  WorkoutExerciseEntity copyWith({
    String? exerciseId,
    String? exerciseName,
    ExerciseType? exerciseType,
    EquipmentType? equipment,
    String? primaryMuscleId,
    String? primaryMuscleSlug,
    int? sortOrder,
    String? Function()? supersetGroupId,
    int? Function()? supersetOrder,
    int? restSeconds,
    String? notes,
    List<WorkoutSetEntity>? sets,
    int? previousCompletedSetCount,
    int? previousSessionVolumeGramReps,
    int? previousBestWeightGrams,
    ResistanceCalculationMode? resistanceModeSnapshot,
    int? bodyweightFactorBpsSnapshot,
    int? resistanceRatioBpsSnapshot,
    int? machineBaseWeightGramsSnapshot,
    bool? isUnilateralSnapshot,
    LoadInputMode? loadInputMode,
    List<String>? secondaryMuscleIds,
    List<String>? stabilizerMuscleIds,
  }) {
    return WorkoutExerciseEntity(
      id: id,
      workoutId: workoutId,
      exerciseId: exerciseId ?? this.exerciseId,
      exerciseName: exerciseName ?? this.exerciseName,
      exerciseType: exerciseType ?? this.exerciseType,
      equipment: equipment ?? this.equipment,
      primaryMuscleId: primaryMuscleId ?? this.primaryMuscleId,
      primaryMuscleSlug: primaryMuscleSlug ?? this.primaryMuscleSlug,
      sortOrder: sortOrder ?? this.sortOrder,
      supersetGroupId: supersetGroupId != null
          ? supersetGroupId()
          : this.supersetGroupId,
      supersetOrder: supersetOrder != null
          ? supersetOrder()
          : this.supersetOrder,
      restSeconds: restSeconds ?? this.restSeconds,
      notes: notes ?? this.notes,
      sets: sets ?? this.sets,
      previousCompletedSetCount:
          previousCompletedSetCount ?? this.previousCompletedSetCount,
      previousSessionVolumeGramReps:
          previousSessionVolumeGramReps ?? this.previousSessionVolumeGramReps,
      previousBestWeightGrams:
          previousBestWeightGrams ?? this.previousBestWeightGrams,
      resistanceModeSnapshot:
          resistanceModeSnapshot ?? this.resistanceModeSnapshot,
      bodyweightFactorBpsSnapshot:
          bodyweightFactorBpsSnapshot ?? this.bodyweightFactorBpsSnapshot,
      resistanceRatioBpsSnapshot:
          resistanceRatioBpsSnapshot ?? this.resistanceRatioBpsSnapshot,
      machineBaseWeightGramsSnapshot:
          machineBaseWeightGramsSnapshot ?? this.machineBaseWeightGramsSnapshot,
      isUnilateralSnapshot: isUnilateralSnapshot ?? this.isUnilateralSnapshot,
      loadInputMode: loadInputMode ?? this.loadInputMode,
      secondaryMuscleIds: secondaryMuscleIds ?? this.secondaryMuscleIds,
      stabilizerMuscleIds: stabilizerMuscleIds ?? this.stabilizerMuscleIds,
    );
  }
}

@immutable
class WorkoutEntity {
  const WorkoutEntity({
    required this.id,
    this.routineId,
    required this.name,
    required this.startedAtMs,
    this.endedAtMs,
    this.pausedAtMs,
    this.accumulatedPausedMs = 0,
    this.durationSeconds = 0,
    this.warmupMinutes = 0,
    this.cooldownMinutes = 0,
    this.status = WorkoutStatus.inProgress,
    this.notes = '',
    this.activeTimerStartedAtMs,
    this.activeTimerTargetAtMs,
    this.activeTimerDurationSeconds,
    this.activeTimerRemainingSeconds,
    this.activeTimerPaused = false,
    this.activeTimerExerciseId,
    this.bodyweightGramsSnapshot,
    this.lastEntryAtMs,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String? routineId;
  final String name;
  final int startedAtMs;
  final int? endedAtMs;
  final int? pausedAtMs;
  final int accumulatedPausedMs;
  final int durationSeconds;
  final int warmupMinutes;
  final int cooldownMinutes;
  final WorkoutStatus status;
  final String notes;
  final int? activeTimerStartedAtMs;
  final int? activeTimerTargetAtMs;
  final int? activeTimerDurationSeconds;
  final int? activeTimerRemainingSeconds;
  final bool activeTimerPaused;
  final String? activeTimerExerciseId;
  final int? bodyweightGramsSnapshot;

  /// When something was last logged; null in workouts begun with an earlier version.
  final int? lastEntryAtMs;
  final int createdAtMs;
  final int updatedAtMs;

  bool get isPaused => pausedAtMs != null;

  /// Computes elapsed active seconds strictly from persisted timestamps.
  int computeElapsedSeconds(int nowMs) {
    if (status == WorkoutStatus.completed && durationSeconds > 0) {
      return durationSeconds;
    }
    final effectiveEnd = pausedAtMs ?? endedAtMs ?? nowMs;
    final elapsedMs = effectiveEnd - startedAtMs - accumulatedPausedMs;
    return elapsedMs <= 0 ? 0 : elapsedMs ~/ 1000;
  }

  /// Computes remaining rest timer seconds strictly from persisted wall-clock timestamps.
  int computeRestRemainingSeconds(int nowMs) {
    if (activeTimerDurationSeconds == null) return 0;
    if (activeTimerPaused) {
      return (activeTimerRemainingSeconds ?? 0).clamp(0, 86400);
    }
    if (activeTimerTargetAtMs != null) {
      final remMs = activeTimerTargetAtMs! - nowMs;
      if (remMs <= 0) return 0;
      return ((remMs + 999) ~/ 1000).clamp(0, 86400);
    }
    if (activeTimerStartedAtMs == null) return 0;
    final elapsedSec = (nowMs - activeTimerStartedAtMs!) ~/ 1000;
    final remaining = activeTimerDurationSeconds! - elapsedSec;
    return remaining > 0 ? remaining : 0;
  }

  int? computeRestTargetAtMs() {
    if (activeTimerPaused || activeTimerDurationSeconds == null) return null;
    if (activeTimerTargetAtMs != null) return activeTimerTargetAtMs;
    if (activeTimerStartedAtMs != null) {
      return activeTimerStartedAtMs! + activeTimerDurationSeconds! * 1000;
    }
    return null;
  }

  WorkoutEntity copyWith({
    String? Function()? routineId,
    String? name,
    int? startedAtMs,
    int? Function()? endedAtMs,
    int? Function()? pausedAtMs,
    int? accumulatedPausedMs,
    int? durationSeconds,
    int? warmupMinutes,
    int? cooldownMinutes,
    WorkoutStatus? status,
    String? notes,
    int? Function()? bodyweightGramsSnapshot,
    int? updatedAtMs,
  }) {
    return WorkoutEntity(
      id: id,
      routineId: routineId != null ? routineId() : this.routineId,
      name: name ?? this.name,
      startedAtMs: startedAtMs ?? this.startedAtMs,
      endedAtMs: endedAtMs != null ? endedAtMs() : this.endedAtMs,
      pausedAtMs: pausedAtMs != null ? pausedAtMs() : this.pausedAtMs,
      accumulatedPausedMs: accumulatedPausedMs ?? this.accumulatedPausedMs,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      warmupMinutes: warmupMinutes ?? this.warmupMinutes,
      cooldownMinutes: cooldownMinutes ?? this.cooldownMinutes,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      activeTimerStartedAtMs: activeTimerStartedAtMs,
      activeTimerTargetAtMs: activeTimerTargetAtMs,
      activeTimerDurationSeconds: activeTimerDurationSeconds,
      activeTimerRemainingSeconds: activeTimerRemainingSeconds,
      activeTimerPaused: activeTimerPaused,
      activeTimerExerciseId: activeTimerExerciseId,
      bodyweightGramsSnapshot: bodyweightGramsSnapshot != null
          ? bodyweightGramsSnapshot()
          : this.bodyweightGramsSnapshot,
      lastEntryAtMs: lastEntryAtMs,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

@immutable
class PersonalRecordEntity {
  const PersonalRecordEntity({
    required this.id,
    required this.exerciseId,
    required this.workoutId,
    this.workoutSetId,
    required this.recordType,
    required this.valuePrimary,
    this.valueSecondary,
    required this.achievedAtMs,
    required this.createdAtMs,
    this.exerciseName,
  });

  final String id;
  final String exerciseId;
  final String workoutId;
  final String? workoutSetId;
  final PersonalRecordType recordType;
  final int valuePrimary;
  final int? valueSecondary;
  final int achievedAtMs;
  final int createdAtMs;
  final String? exerciseName;
}

/// A workout that was finished because nothing was logged any more.
@immutable
class AutoFinishedWorkout {
  const AutoFinishedWorkout({required this.workoutId, required this.name, required this.endedAtMs});

  final String workoutId;
  final String name;
  final int endedAtMs;

  @override
  bool operator ==(Object other) =>
      other is AutoFinishedWorkout && other.workoutId == workoutId && other.name == name && other.endedAtMs == endedAtMs;

  @override
  int get hashCode => Object.hash(workoutId, name, endedAtMs);
}

@immutable
class WorkoutDetailEntity {
  const WorkoutDetailEntity({
    required this.workout,
    required this.exercises,
    this.personalRecords = const [],
    this.tagIds = const [],
    this.phaseActivities = const [],
  });

  final WorkoutEntity workout;
  final List<WorkoutExerciseEntity> exercises;
  final List<PersonalRecordEntity> personalRecords;
  final List<String> tagIds;

  /// Warm-up and cool-down activities, each in its own order.
  final List<WorkoutPhaseActivityEntity> phaseActivities;

  List<WorkoutPhaseActivityEntity> phase(WorkoutPhase p) => phaseActivities.where((a) => a.phase == p).toList();
  List<WorkoutPhaseActivityEntity> get warmupActivities => phase(WorkoutPhase.warmup);
  List<WorkoutPhaseActivityEntity> get cooldownActivities => phase(WorkoutPhase.cooldown);

  int get completedSetCount => exercises.fold(
    0,
    (sum, ex) => sum + ex.sets.where((s) => s.isCompleted).length,
  );

  /// When something was last logged: stored with the workout, else the latest finished set, else the start.
  int get lastEntryMs {
    var last = max(workout.startedAtMs, workout.lastEntryAtMs ?? 0);
    if (workout.lastEntryAtMs != null) return last;
    for (final exercise in exercises) {
      for (final set in exercise.sets) {
        if (set.isCompleted) last = max(last, set.completedAtMs ?? 0);
      }
    }
    return last;
  }

  int get totalVolumeGramReps => effectiveTotalVolumeGramReps();

  int effectiveTotalVolumeGramReps({int? overrideBodyweightGrams}) =>
      calculateSummary(
        excludeWarmupsFromWorking: false,
        overrideBodyweightGrams: overrideBodyweightGrams,
      ).combinedDisplayVolumeGramReps;

  WorkoutCalculationSummary calculateSummary({
    bool excludeWarmupsFromWorking = true,
    int? overrideBodyweightGrams,
  }) {
    return ExerciseCalculationEngine.calculateWorkout(
      exercises: exercises
          .map(
            (ex) => (
              workoutExerciseId: ex.id,
              profile: ex.calculationProfile,
              sets: ex.sets,
              loadInputMode: ex.loadInputMode,
            ),
          )
          .toList(),
      bodyweightGrams: workout.bodyweightGramsSnapshot ?? overrideBodyweightGrams,
      excludeWarmupsFromWorking: excludeWarmupsFromWorking,
    );
  }
}

@immutable
class ExerciseSummaryLine {
  const ExerciseSummaryLine({
    required this.exerciseId,
    required this.exerciseName,
    required this.exerciseType,
    required this.completedSets,
    required this.totalReps,
    required this.totalVolumeGramReps,
    this.primaryMuscleSlug = '',
    this.primaryMuscleName = '',
    this.secondaryMuscleSlugs = const [],
    this.equipment = EquipmentType.other,
    this.bestWeightGrams,
    this.bestSetReps,
    this.previousVolumeGramReps,
    this.previousBestWeightGrams,
    this.resistanceMode = ResistanceCalculationMode.externalWeight,
    this.externalWorkingVolumeGramReps = 0,
    this.estimatedEffectiveVolumeGramReps = 0,
    this.bodyweightVolumeGramReps = 0,
    this.isometricDurationSeconds = 0,
    this.totalDurationSeconds = 0,
    this.bestDurationSeconds,
    this.workingSets = 0,
    this.peakEffectiveLoadGrams,
    this.isUnilateral = false,
    this.hasUnresolvedBodyweight = false,
    this.requiresConfiguration = false,
  });

  final String exerciseId;
  final String exerciseName;
  final ExerciseType exerciseType;
  final int completedSets;
  final int totalReps;
  final int totalVolumeGramReps;
  final String primaryMuscleSlug;
  final String primaryMuscleName;
  final List<String> secondaryMuscleSlugs;
  final EquipmentType equipment;
  final int? bestWeightGrams;
  final int? bestSetReps;
  final int? previousVolumeGramReps;
  final int? previousBestWeightGrams;
  final ResistanceCalculationMode resistanceMode;
  final int externalWorkingVolumeGramReps;
  final int estimatedEffectiveVolumeGramReps;
  final int bodyweightVolumeGramReps;
  final int isometricDurationSeconds;
  final int totalDurationSeconds;
  final int? bestDurationSeconds;
  final int workingSets;
  final int? peakEffectiveLoadGrams;
  final bool isUnilateral;
  final bool hasUnresolvedBodyweight;
  final bool requiresConfiguration;
}

@immutable
class RoutineSessionComparison {
  const RoutineSessionComparison({
    required this.previousWorkoutId,
    required this.previousWorkoutName,
    required this.previousStartedAtMs,
    required this.previousDurationSeconds,
    required this.previousCompletedSets,
    required this.previousTotalReps,
    required this.previousTotalVolumeGramReps,
  });

  final String previousWorkoutId;
  final String previousWorkoutName;
  final int previousStartedAtMs;
  final int previousDurationSeconds;
  final int previousCompletedSets;
  final int previousTotalReps;
  final int previousTotalVolumeGramReps;
}

@immutable
class WorkoutSummaryResult {
  const WorkoutSummaryResult({
    required this.workout,
    required this.completedSetCount,
    required this.totalVolumeGramReps,
    required this.durationSeconds,
    required this.newRecords,
    this.sourceRoutineId,
    this.totalSessionsCompleted = 1,
    this.previousSessionVolumeGramReps,
    this.bestPriorVolumeGramReps,
    this.totalReps = 0,
    this.exerciseCount = 0,
    this.exercises = const [],
    this.previousSameRoutine,
    this.anatomyProfile = WorkoutAnatomyProfile.empty,
    this.externalWorkingVolumeGramReps = 0,
    this.estimatedEffectiveVolumeGramReps = 0,
    this.bodyweightVolumeGramReps = 0,
    this.isometricDurationSeconds = 0,
    this.isometricSetCount = 0,
    this.totalDurationVolumeSeconds = 0,
    this.durationExerciseSetCount = 0,
    this.hasUnresolvedBodyweight = false,
    this.exercisesWithConfigurationHints = 0,
    this.muscleStimulation = const {},
  });

  final WorkoutEntity workout;
  final int completedSetCount;
  final int totalVolumeGramReps;
  final int durationSeconds;
  final List<PersonalRecordEntity> newRecords;
  final String? sourceRoutineId;
  final int totalSessionsCompleted;
  final int? previousSessionVolumeGramReps;
  final int? bestPriorVolumeGramReps;
  final int totalReps;
  final int exerciseCount;
  final List<ExerciseSummaryLine> exercises;
  final RoutineSessionComparison? previousSameRoutine;
  final WorkoutAnatomyProfile anatomyProfile;
  final int externalWorkingVolumeGramReps;
  final int estimatedEffectiveVolumeGramReps;
  final int bodyweightVolumeGramReps;
  final int isometricDurationSeconds;
  final int isometricSetCount;
  final int totalDurationVolumeSeconds;
  final int durationExerciseSetCount;
  final bool hasUnresolvedBodyweight;
  final int exercisesWithConfigurationHints;
  final Map<String, MuscleStimulationBucket> muscleStimulation;
}

@immutable
class WorkoutHistoryMetrics {
  const WorkoutHistoryMetrics({
    this.completedSetCount = 0,
    this.totalReps = 0,
    this.totalVolumeGramReps = 0,
    this.durationExerciseSeconds = 0,
    this.hasUnresolvedBodyweight = false,
  });

  final int completedSetCount;
  final int totalReps;
  final int totalVolumeGramReps;
  final int durationExerciseSeconds;
  final bool hasUnresolvedBodyweight;
}

@immutable
class WorkoutHistoryFilter {
  const WorkoutHistoryFilter({
    this.query = '',
    this.exerciseId,
    this.routineId,
    this.muscleGroupId,
    this.startDateMs,
    this.endDateMs,
  });

  final String query;
  final String? exerciseId;
  final String? routineId;
  final String? muscleGroupId;
  final int? startDateMs;
  final int? endDateMs;
}
