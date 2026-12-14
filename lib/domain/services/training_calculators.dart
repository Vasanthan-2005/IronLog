import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class ExercisePrescription {
  const ExercisePrescription({
    required this.setsLabel,
    required this.repsLabel,
    required this.restLabel,
    required this.focusTag,
  });

  final String setsLabel;
  final String repsLabel;
  final String restLabel;
  final String focusTag;
}

/// Pure deterministic utility calculators:
/// - Warm-up sequence calculator (configurable percentages & rounding)
/// - Progressive overload recommendation engine
abstract final class TrainingCalculators {
  static const List<WarmupStage> defaultWarmupStages = [
    WarmupStage(percentOfWorking: 40, reps: 10),
    WarmupStage(percentOfWorking: 60, reps: 6),
    WarmupStage(percentOfWorking: 75, reps: 4),
    WarmupStage(percentOfWorking: 85, reps: 2),
  ];

  /// Generates warm-up sets honoring configurable stages, bar floor, and increment rounding.
  static List<WarmupSetPlan> calculateWarmupSets({
    required int workingWeightGrams,
    required List<WarmupStage> stages,
    required int roundingIncrementGrams,
    int minimumBarWeightGrams = 0,
  }) {
    if (workingWeightGrams <= 0 || stages.isEmpty) return const [];
    final step = roundingIncrementGrams > 0 ? roundingIncrementGrams : 2500;
    final plans = <WarmupSetPlan>[];

    for (var i = 0; i < stages.length; i++) {
      final stage = stages[i];
      final raw = (workingWeightGrams * stage.percentOfWorking) / 100.0;
      final rounded = ((raw / step).round() * step).clamp(
        minimumBarWeightGrams,
        workingWeightGrams,
      );
      plans.add(
        WarmupSetPlan(
          stageIndex: i + 1,
          weightGrams: rounded,
          reps: stage.reps,
          percentOfWorking: stage.percentOfWorking,
        ),
      );
    }
    return plans;
  }

  /// Deterministic progressive overload advisor.
  ///
  /// Never mutates historical sets; strictly produces a recommendation.
  /// Modality-aware progressive overload evaluator supporting:
  /// - Weighted strength & hypertrophy (weight + reps)
  /// - Bodyweight exercises (reps, sets & added belt/vest weight)
  /// - Assisted bodyweight (reduced assistance & reps)
  /// - Isometric holds (duration & added external resistance)
  /// - Unilateral movements (per-side progression without volume confusion)
  static OverloadRecommendation evaluateProgressiveOverload({
    required ExerciseType exerciseType,
    required List<WorkoutSetEntity> previousWorkingSets,
    required int targetSetCount,
    required int minTargetReps,
    required int maxTargetReps,
    required int progressionIncrementGrams,
    ResistanceCalculationMode? calculationMode,
    bool isUnilateral = false,
    int minTargetDurationSeconds = 30,
    int maxTargetDurationSeconds = 60,
    int durationIncrementSeconds = 5,
  }) {
    final completed = previousWorkingSets
        .where((s) => s.isCompleted && s.setType != SetType.warmup)
        .toList();

    final modality = switch (calculationMode) {
      ResistanceCalculationMode.assistedBodyweight =>
        OverloadModality.assistedBodyweight,
      ResistanceCalculationMode.isometricDuration => OverloadModality.isometricHold,
      ResistanceCalculationMode.bodyweightPercent ||
      ResistanceCalculationMode.bodyweightPlusExternal =>
        OverloadModality.bodyweightRepsAndLoad,
      ResistanceCalculationMode.cardioOrDistance => OverloadModality.cardioDistance,
      _ when exerciseType == ExerciseType.assistedBodyweight =>
        OverloadModality.assistedBodyweight,
      _ when exerciseType == ExerciseType.duration =>
        OverloadModality.isometricHold,
      _ when exerciseType == ExerciseType.bodyweightReps =>
        OverloadModality.bodyweightRepsAndLoad,
      _ when isUnilateral => OverloadModality.unilateralPerSide,
      _ => OverloadModality.weightedStrength,
    };

    if (completed.isEmpty) {
      return OverloadRecommendation(
        shouldIncrease: false,
        recommendedWeightGrams: 0,
        reason: 'No completed baseline session yet.',
        modality: modality,
        isUnilateral: isUnilateral,
      );
    }

    final considered = completed.take(targetSetCount).toList();

    // 1. Isometric progression -> Duration & Added Resistance
    if (modality == OverloadModality.isometricHold) {
      final bestHold = considered
          .map((s) => s.durationSeconds ?? 0)
          .reduce((a, b) => a > b ? a : b);
      final baseLoad = considered
          .map((s) => s.weightGrams ?? 0)
          .reduce((a, b) => a > b ? a : b);
      final hitDurationTarget =
          considered.length >= targetSetCount &&
          considered.every((s) => (s.durationSeconds ?? 0) >= maxTargetDurationSeconds);
      if (hitDurationTarget) {
        final nextWeight = baseLoad + progressionIncrementGrams;
        return OverloadRecommendation(
          shouldIncrease: true,
          recommendedWeightGrams: nextWeight,
          recommendedDurationSeconds: minTargetDurationSeconds,
          modality: modality,
          isUnilateral: isUnilateral,
          reason:
              'All $targetSetCount isometric holds reached ${maxTargetDurationSeconds}s — add load or restart at ${minTargetDurationSeconds}s.',
        );
      }
      final nextDur = bestHold + durationIncrementSeconds;
      return OverloadRecommendation(
        shouldIncrease: considered.length >= targetSetCount,
        recommendedWeightGrams: baseLoad,
        recommendedDurationSeconds: nextDur,
        modality: modality,
        isUnilateral: isUnilateral,
        reason: isUnilateral
            ? 'Aim for ${nextDur}s per side cleanly across $targetSetCount sets.'
            : 'Build hold time toward ${maxTargetDurationSeconds}s (+${durationIncrementSeconds}s step).',
      );
    }

    // 2. Assisted bodyweight progression -> Reduced Assistance & Reps
    if (modality == OverloadModality.assistedBodyweight) {
      final baselineAssist = considered
          .map((s) => s.assistanceGrams ?? s.weightGrams ?? 0)
          .reduce((a, b) => a < b ? a : b);
      final hitRepTarget =
          considered.length >= targetSetCount &&
          considered.every((s) => (s.reps ?? 0) >= maxTargetReps);
      if (hitRepTarget && baselineAssist > 0) {
        final nextAssist =
            (baselineAssist - progressionIncrementGrams) < 0
                ? 0
                : baselineAssist - progressionIncrementGrams;
        return OverloadRecommendation(
          shouldIncrease: true,
          recommendedWeightGrams: nextAssist,
          recommendedAssistanceGrams: nextAssist,
          recommendedReps: minTargetReps,
          modality: modality,
          isUnilateral: isUnilateral,
          reason: nextAssist == 0
              ? 'All $targetSetCount sets reached $maxTargetReps reps — ready to transition to unassisted bodyweight reps!'
              : 'All $targetSetCount sets reached $maxTargetReps reps — reduce assistance.',
        );
      }
      return OverloadRecommendation(
        shouldIncrease: false,
        recommendedWeightGrams: baselineAssist,
        recommendedAssistanceGrams: baselineAssist,
        recommendedReps: maxTargetReps,
        modality: modality,
        isUnilateral: isUnilateral,
        reason:
            'Maintain assistance level until all $targetSetCount sets reach $maxTargetReps reps before reducing assistance.',
      );
    }

    // 3. Bodyweight reps & optional added load
    if (modality == OverloadModality.bodyweightRepsAndLoad ||
        exerciseType != ExerciseType.weightedReps) {
      final baselineAdded = considered
          .map((s) => s.weightGrams ?? 0)
          .reduce((a, b) => a > b ? a : b);
      final allHitTop =
          completed.length >= targetSetCount &&
          considered.every((s) => (s.reps ?? 0) >= maxTargetReps);
      return OverloadRecommendation(
        shouldIncrease: allHitTop,
        recommendedWeightGrams:
            allHitTop
                ? baselineAdded + progressionIncrementGrams
                : baselineAdded,
        recommendedReps: allHitTop ? minTargetReps : maxTargetReps,
        modality: modality,
        isUnilateral: isUnilateral,
        reason: allHitTop
            ? 'All $targetSetCount sets hit $maxTargetReps+ reps — add external load or advance variation.'
            : 'Aim to hit $maxTargetReps reps across all $targetSetCount working sets.',
      );
    }

    // 4. Weighted strength / Unilateral per-side
    final baselineWeight = considered
        .map((s) => s.weightGrams ?? 0)
        .reduce((a, b) => a > b ? a : b);
    final sideNote = isUnilateral ? ' (per side)' : '';

    if (considered.length < targetSetCount) {
      return OverloadRecommendation(
        shouldIncrease: false,
        recommendedWeightGrams: baselineWeight,
        modality: modality,
        isUnilateral: isUnilateral,
        reason:
            'Completed ${considered.length}/$targetSetCount sets — maintain weight$sideNote until all target sets are completed.',
      );
    }

    final allSetsAtTopWeight = considered.every(
      (s) => (s.weightGrams ?? 0) >= baselineWeight,
    );
    final allSetsHitCeiling = considered.every(
      (s) => (s.reps ?? 0) >= maxTargetReps,
    );

    if (allSetsAtTopWeight && allSetsHitCeiling) {
      final nextWeight = baselineWeight + progressionIncrementGrams;
      return OverloadRecommendation(
        shouldIncrease: true,
        recommendedWeightGrams: nextWeight,
        recommendedReps: minTargetReps,
        modality: modality,
        isUnilateral: isUnilateral,
        reason:
            'All $targetSetCount sets reached $maxTargetReps reps — increase load$sideNote.',
      );
    }

    final minCompletedReps = considered
        .map((s) => s.reps ?? 0)
        .reduce((a, b) => a < b ? a : b);
    if (minCompletedReps < minTargetReps) {
      return OverloadRecommendation(
        shouldIncrease: false,
        recommendedWeightGrams: baselineWeight,
        recommendedReps: minTargetReps,
        modality: modality,
        isUnilateral: isUnilateral,
        reason:
            'Lowest set ($minCompletedReps reps) is below $minTargetReps — maintain weight$sideNote and build reps.',
      );
    }

    return OverloadRecommendation(
      shouldIncrease: false,
      recommendedWeightGrams: baselineWeight,
      recommendedReps: maxTargetReps,
      modality: modality,
      isUnilateral: isUnilateral,
      reason:
          'Maintain weight$sideNote until all $targetSetCount sets reach $maxTargetReps reps.',
    );
  }

  /// Computes evidence-based recommended sets, reps/duration, and rest interval
  /// for the Exercise Showcase screen.
  static ExercisePrescription recommendExercisePrescription(ExerciseEntity ex) {
    final lower = ex.name.toLowerCase();
    final isMajorCompound =
        lower.contains('squat') ||
        lower.contains('deadlift') ||
        lower.contains('bench press') ||
        lower.contains('overhead press') ||
        lower.contains('row') ||
        lower.contains('pull-up') ||
        lower.contains('chin up') ||
        lower.contains('chin-up') ||
        lower.contains('hip thrust') ||
        lower.contains('leg press');

    return switch (ex.exerciseType) {
      ExerciseType.weightedReps when isMajorCompound =>
        const ExercisePrescription(
          setsLabel: '3–4 sets',
          repsLabel: '6–10 reps',
          restLabel: '120–180s rest',
          focusTag: 'Primary Strength & Hypertrophy',
        ),
      ExerciseType.weightedReps => const ExercisePrescription(
        setsLabel: '3–4 sets',
        repsLabel: '10–15 reps',
        restLabel: '60–90s rest',
        focusTag: 'Controlled Hypertrophy',
      ),
      ExerciseType.bodyweightReps ||
      ExerciseType.assistedBodyweight => const ExercisePrescription(
        setsLabel: '3–4 sets',
        repsLabel: '8–15 reps',
        restLabel: '90–120s rest',
        focusTag: 'Relative Strength',
      ),
      ExerciseType.duration => const ExercisePrescription(
        setsLabel: '3–4 sets',
        repsLabel: '30–60 sec',
        restLabel: '45–60s rest',
        focusTag: 'Isometric & Core Endurance',
      ),
      ExerciseType.distance => const ExercisePrescription(
        setsLabel: '3–5 intervals',
        repsLabel: '20–50 m / 400 m',
        restLabel: '60–90s rest',
        focusTag: 'Power & Distance Output',
      ),
      ExerciseType.cardio => const ExercisePrescription(
        setsLabel: '1–4 bouts',
        repsLabel: '10–30 min steady or HIIT',
        restLabel: '60s between intervals',
        focusTag: 'Aerobic Conditioning',
      ),
    };
  }

  /// Research-backed rest category classification based on ACSM position stands,
  /// Schoenfeld et al. (2016), and Grgic et al. (2018) recovery meta-analyses.
  static RestExerciseCategory classifyRestCategory({
    required String exerciseName,
    required EquipmentType equipment,
    required ExerciseType exerciseType,
    String? primaryMuscleSlug,
    int? reps,
    bool isSupersetTransition = false,
  }) {
    if (isSupersetTransition) {
      return RestExerciseCategory.superset;
    }

    final lower = exerciseName.toLowerCase();
    final slug = (primaryMuscleSlug ?? '').toLowerCase();

    if (slug == 'core' ||
        exerciseType == ExerciseType.duration ||
        lower.contains('crunch') ||
        lower.contains('plank') ||
        lower.contains('leg raise') ||
        lower.contains('knee raise') ||
        lower.contains('russian twist') ||
        lower.contains('ab wheel') ||
        lower.contains('oblique')) {
      return RestExerciseCategory.abdominal;
    }

    if (exerciseType == ExerciseType.cardio ||
        exerciseType == ExerciseType.distance) {
      return RestExerciseCategory.isolation;
    }

    final isIsolationMove =
        lower.contains('curl') ||
        lower.contains('extension') ||
        lower.contains('pushdown') ||
        lower.contains('kickback') ||
        lower.contains('skullcrusher') ||
        lower.contains('skull crusher') ||
        lower.contains('lateral raise') ||
        lower.contains('front raise') ||
        lower.contains('rear delt') ||
        lower.contains('reverse fly') ||
        lower.contains('face pull') ||
        lower.contains('fly') ||
        lower.contains('crossover') ||
        lower.contains('shrug') ||
        lower.contains('calf') ||
        lower.contains('wrist') ||
        lower.contains('abduction') ||
        lower.contains('adduction') ||
        lower.contains('pullover') ||
        slug == 'biceps' ||
        slug == 'triceps' ||
        slug == 'forearms' ||
        slug == 'calves';
    if (isIsolationMove) {
      return RestExerciseCategory.isolation;
    }

    final isHeavySpinalOrBilateralBarbell =
        (lower.contains('deadlift') && !lower.contains('curl')) ||
        lower.contains('squat') &&
            (equipment == EquipmentType.barbell ||
                equipment == EquipmentType.trapBar ||
                lower.contains('barbell')) ||
        (lower.contains('bench press') &&
            equipment == EquipmentType.barbell) ||
        (lower.contains('overhead press') &&
            equipment == EquipmentType.barbell) ||
        (lower.contains('military press') &&
            equipment == EquipmentType.barbell) ||
        (lower.contains('bent over row') &&
            equipment == EquipmentType.barbell) ||
        lower.contains('pendlay') ||
        lower.contains('t-bar row') ||
        lower.contains('rack pull') ||
        lower.contains('good morning') ||
        lower.contains('hip thrust') && equipment == EquipmentType.barbell;

    if (isHeavySpinalOrBilateralBarbell) {
      return RestExerciseCategory.heavyCompound;
    }

    if (equipment == EquipmentType.machine ||
        equipment == EquipmentType.cable ||
        equipment == EquipmentType.smithMachine ||
        lower.contains('leg press') ||
        lower.contains('hack squat') ||
        lower.contains('chest press') ||
        lower.contains('shoulder press machine') ||
        lower.contains('smith')) {
      if (lower.contains('pulldown') || lower.contains('seated row')) {
        return RestExerciseCategory.machineCompound;
      }
      return RestExerciseCategory.machineCompound;
    }

    return RestExerciseCategory.compoundHypertrophy;
  }

  /// Automatically assigns evidence-based rest durations differentiated by
  /// exercise demand, mechanical tension, load/rep intensity, and muscle size.
  static int recommendRestSeconds({
    required String exerciseName,
    required EquipmentType equipment,
    required ExerciseType exerciseType,
    String? primaryMuscleSlug,
    int? reps,
    bool isSupersetTransition = false,
  }) {
    final category = classifyRestCategory(
      exerciseName: exerciseName,
      equipment: equipment,
      exerciseType: exerciseType,
      primaryMuscleSlug: primaryMuscleSlug,
      reps: reps,
      isSupersetTransition: isSupersetTransition,
    );

    final lower = exerciseName.toLowerCase();
    final isStrengthReps = reps != null && reps > 0 && reps <= 6;
    final isMetabolicReps = reps != null && reps >= 13;

    var seconds = switch (category) {
      RestExerciseCategory.heavyCompound => switch (true) {
        _ when lower.contains('deadlift') && !lower.contains('romanian') =>
          isStrengthReps ? 270 : 240,
        _ when lower.contains('squat') => isStrengthReps ? 240 : 210,
        _ when isStrengthReps => 210,
        _ => 180,
      },
      RestExerciseCategory.compoundHypertrophy => switch (true) {
        _ when lower.contains('lunge') || lower.contains('split squat') => 150,
        _ when lower.contains('pull-up') ||
            lower.contains('pull up') ||
            lower.contains('chin-up') ||
            lower.contains('chin up') ||
            lower.contains('dip') => 150,
        _ when isStrengthReps => 165,
        _ => 135,
      },
      RestExerciseCategory.machineCompound => switch (true) {
        _ when lower.contains('leg press') || lower.contains('hack squat') =>
          135,
        _ when lower.contains('smith') => 120,
        _ => 105,
      },
      RestExerciseCategory.isolation => switch (true) {
        _ when (primaryMuscleSlug ?? '').toLowerCase() == 'calves' ||
            (primaryMuscleSlug ?? '').toLowerCase() == 'forearms' => 60,
        _ when lower.contains('lateral raise') ||
            lower.contains('face pull') ||
            lower.contains('reverse fly') => 65,
        _ when lower.contains('leg curl') ||
            lower.contains('leg extension') ||
            lower.contains('fly') => 90,
        _ => 75,
      },
      RestExerciseCategory.abdominal =>
        (lower.contains('plank') || exerciseType == ExerciseType.duration)
            ? 50
            : 60,
      RestExerciseCategory.superset => 30,
    };

    if (isMetabolicReps &&
        (category == RestExerciseCategory.heavyCompound ||
            category == RestExerciseCategory.compoundHypertrophy)) {
      seconds -= 15;
    }

    return seconds.clamp(category.minSeconds, category.maxSeconds);
  }

  /// Centralized default set specification for newly added exercises.
  /// - Every exercise defaults to 3 structured sets.
  /// - Weighted and bodyweight rep exercises default to 12, 10, 8 reps.
  /// - Timed/isometric exercises default to 3 sets of 30s (never forced onto 12/10/8 reps).
  static List<({int? reps, int? durationSeconds})> buildDefaultSetSpecs(
    ExerciseType exerciseType,
  ) {
    if (exerciseType == ExerciseType.duration) {
      return const [
        (reps: null, durationSeconds: 30),
        (reps: null, durationSeconds: 30),
        (reps: null, durationSeconds: 30),
      ];
    }
    if (exerciseType.tracksReps) {
      return const [
        (reps: 12, durationSeconds: null),
        (reps: 10, durationSeconds: null),
        (reps: 8, durationSeconds: null),
      ];
    }
    if (exerciseType.tracksDuration) {
      return const [
        (reps: null, durationSeconds: 300),
        (reps: null, durationSeconds: 300),
        (reps: null, durationSeconds: 300),
      ];
    }
    return const [
      (reps: 12, durationSeconds: null),
      (reps: 10, durationSeconds: null),
      (reps: 8, durationSeconds: null),
    ];
  }
}
