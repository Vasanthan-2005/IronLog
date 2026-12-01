import 'package:ironlog/domain/entities/analytics_models.dart';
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

/// Pure deterministic utility calculators for Phase 9:
/// - Plate calculator (fixed-precision gram arithmetic)
/// - Warm-up sequence calculator (configurable percentages & rounding)
/// - Progressive overload recommendation engine
abstract final class TrainingCalculators {
  static const List<int> defaultKgPlatesGrams = [
    25000,
    20000,
    15000,
    10000,
    5000,
    2500,
    1250,
  ];

  static const List<int> defaultLbPlatesGrams = [
    20412, // 45 lb
    15876, // 35 lb
    11340, // 25 lb
    4536, // 10 lb
    2268, // 5 lb
    1134, // 2.5 lb
  ];

  static const List<WarmupStage> defaultWarmupStages = [
    WarmupStage(percentOfWorking: 40, reps: 10),
    WarmupStage(percentOfWorking: 60, reps: 6),
    WarmupStage(percentOfWorking: 75, reps: 4),
    WarmupStage(percentOfWorking: 85, reps: 2),
  ];

  /// Computes exact or closest achievable barbell plate breakdown per side.
  ///
  /// Uses bounded dynamic programming / branch-and-bound in integer grams so
  /// greedy edge cases (e.g., loading 15+10 vs 20+5, or odd remaining load)
  /// always find the optimal closest solution.
  static PlateBreakdown calculatePlates({
    required int targetWeightGrams,
    required int barWeightGrams,
    required List<int> availablePlateDenominationsGrams,
    Map<int, int>? maxPairsPerPlateGrams,
  }) {
    if (targetWeightGrams <= barWeightGrams) {
      return PlateBreakdown(
        barWeightGrams: barWeightGrams,
        targetWeightGrams: targetWeightGrams,
        achievedWeightGrams: barWeightGrams,
        differenceGrams: targetWeightGrams - barWeightGrams,
        platesPerSideGrams: const {},
        isExact: targetWeightGrams == barWeightGrams,
      );
    }

    final plates =
        availablePlateDenominationsGrams.where((p) => p > 0).toSet().toList()
          ..sort((a, b) => b.compareTo(a));

    if (plates.isEmpty) {
      return PlateBreakdown(
        barWeightGrams: barWeightGrams,
        targetWeightGrams: targetWeightGrams,
        achievedWeightGrams: barWeightGrams,
        differenceGrams: targetWeightGrams - barWeightGrams,
        platesPerSideGrams: const {},
        isExact: false,
      );
    }

    final targetPerSide = (targetWeightGrams - barWeightGrams) ~/ 2;
    // Scale by GCD or 1g; typically increments are >= 50g so greedy + DP check is ultra fast.
    var bestPerSide = 0;
    var bestPlateCount = 0;
    var bestCounts = <int, int>{};
    var bestDiff = targetPerSide;

    // Limit total plates per side to reasonable gym bar capacity (12 per side).
    void search(int index, int currentSum, int count, Map<int, int> current) {
      final totalLoaded = barWeightGrams + currentSum * 2;
      final diff = (targetWeightGrams - totalLoaded).abs();
      if (diff < bestDiff ||
          (diff == bestDiff && count < bestPlateCount) ||
          (diff == bestDiff &&
              count == bestPlateCount &&
              currentSum > bestPerSide)) {
        bestDiff = diff;
        bestPerSide = currentSum;
        bestPlateCount = count;
        bestCounts = Map<int, int>.from(current)..removeWhere((_, v) => v == 0);
      }
      if (bestDiff == 0 && bestPlateCount <= count) return;
      if (index >= plates.length) return;

      final plate = plates[index];
      final maxForThis = maxPairsPerPlateGrams?[plate] ?? 10;
      final remainingTarget = targetPerSide - currentSum;
      final upper = remainingTarget > 0
          ? ((remainingTarget ~/ plate) + 1).clamp(0, maxForThis)
          : 0;

      for (var qty = upper; qty >= 0; qty--) {
        if (count + qty > 16) continue;
        final nextSum = currentSum + qty * plate;
        if (nextSum - targetPerSide > bestDiff && bestDiff < plate) continue;
        if (qty > 0) current[plate] = qty;
        search(index + 1, nextSum, count + qty, current);
        current.remove(plate);
        if (bestDiff == 0 && qty == upper) {
          // Exact match with largest plates found; keep exploring only if fewer plates possible.
        }
      }
    }

    search(0, 0, 0, {});

    final achieved = barWeightGrams + bestPerSide * 2;
    return PlateBreakdown(
      barWeightGrams: barWeightGrams,
      targetWeightGrams: targetWeightGrams,
      achievedWeightGrams: achieved,
      differenceGrams: targetWeightGrams - achieved,
      platesPerSideGrams: bestCounts,
      isExact: achieved == targetWeightGrams,
    );
  }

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
  static OverloadRecommendation evaluateProgressiveOverload({
    required ExerciseType exerciseType,
    required List<WorkoutSetEntity> previousWorkingSets,
    required int targetSetCount,
    required int minTargetReps,
    required int maxTargetReps,
    required int progressionIncrementGrams,
    double maxAllowableRpe = 9.5,
  }) {
    final completed = previousWorkingSets
        .where((s) => s.isCompleted && s.setType != SetType.warmup)
        .toList();

    if (completed.isEmpty) {
      return const OverloadRecommendation(
        shouldIncrease: false,
        recommendedWeightGrams: 0,
        reason: 'No completed baseline session yet.',
      );
    }

    if (exerciseType != ExerciseType.weightedReps) {
      final allHitTop =
          completed.length >= targetSetCount &&
          completed
              .take(targetSetCount)
              .every((s) => (s.reps ?? 0) >= maxTargetReps);
      return OverloadRecommendation(
        shouldIncrease: allHitTop,
        recommendedWeightGrams: completed.first.weightGrams ?? 0,
        reason: allHitTop
            ? 'All $targetSetCount target sets hit $maxTargetReps+ reps — progress variation or add reps.'
            : 'Aim to hit $maxTargetReps reps across all $targetSetCount working sets.',
      );
    }

    final considered = completed.take(targetSetCount).toList();
    final baselineWeight = considered
        .map((s) => s.weightGrams ?? 0)
        .reduce((a, b) => a > b ? a : b);

    if (considered.length < targetSetCount) {
      return OverloadRecommendation(
        shouldIncrease: false,
        recommendedWeightGrams: baselineWeight,
        reason:
            'Completed ${considered.length}/$targetSetCount sets — maintain weight until all target sets are completed.',
      );
    }

    final allSetsAtTopWeight = considered.every(
      (s) => (s.weightGrams ?? 0) >= baselineWeight,
    );
    final allSetsHitCeiling = considered.every(
      (s) => (s.reps ?? 0) >= maxTargetReps,
    );
    final rpeWithinCap = considered.every(
      (s) => s.rpeTenths == null || (s.rpeTenths! / 10.0) <= maxAllowableRpe,
    );

    if (allSetsAtTopWeight && allSetsHitCeiling && rpeWithinCap) {
      final nextWeight = baselineWeight + progressionIncrementGrams;
      return OverloadRecommendation(
        shouldIncrease: true,
        recommendedWeightGrams: nextWeight,
        reason:
            'All $targetSetCount sets reached $maxTargetReps reps within RPE cap — increase load.',
      );
    }

    final minCompletedReps = considered
        .map((s) => s.reps ?? 0)
        .reduce((a, b) => a < b ? a : b);
    if (minCompletedReps < minTargetReps) {
      return OverloadRecommendation(
        shouldIncrease: false,
        recommendedWeightGrams: baselineWeight,
        reason:
            'Lowest set ($minCompletedReps reps) is below $minTargetReps — maintain weight and build reps.',
      );
    }

    return OverloadRecommendation(
      shouldIncrease: false,
      recommendedWeightGrams: baselineWeight,
      reason:
          'Maintain weight until all $targetSetCount sets reach $maxTargetReps reps.',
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
}
