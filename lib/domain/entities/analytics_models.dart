import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

@immutable
class AnalyticsTimePoint {
  const AnalyticsTimePoint({
    required this.timestampMs,
    required this.value,
    this.label,
  });

  final int timestampMs;
  final int value;
  final String? label;
}

@immutable
class MuscleDistributionEntry {
  const MuscleDistributionEntry({
    required this.muscleId,
    required this.muscleName,
    this.muscleSlug = '',
    required this.setCount,
    required this.volumeGramReps,
  });

  final String muscleId;
  final String muscleName;
  final String muscleSlug;
  final int setCount;
  final int volumeGramReps;
}

@immutable
class TopExerciseStat {
  const TopExerciseStat({
    required this.exerciseId,
    required this.exerciseName,
    this.equipment = EquipmentType.other,
    this.exerciseType = ExerciseType.weightedReps,
    this.muscleSlug = '',
    required this.workoutCount,
    required this.setCount,
    required this.totalVolumeGramReps,
  });

  final String exerciseId;
  final String exerciseName;
  final EquipmentType equipment;
  final ExerciseType exerciseType;
  final String muscleSlug;
  final int workoutCount;
  final int setCount;
  final int totalVolumeGramReps;
}

@immutable
class TrainingDashboardStats {
  const TrainingDashboardStats({
    required this.totalWorkouts,
    required this.weeklyWorkoutCount,
    required this.weeklyDurationSeconds,
    required this.weeklyVolumeGramReps,
    required this.totalCompletedSets,
    required this.totalReps,
    required this.totalVolumeGramReps,
    required this.averageWorkoutDurationSeconds,
    required this.currentWeeklyStreak,
    required this.longestWeeklyStreak,
    required this.volumeSeries,
    required this.frequencySeries,
    required this.muscleDistribution,
    required this.topExercises,
  });

  final int totalWorkouts;
  final int weeklyWorkoutCount;
  final int weeklyDurationSeconds;
  final int weeklyVolumeGramReps;
  final int totalCompletedSets;
  final int totalReps;
  final int totalVolumeGramReps;
  final int averageWorkoutDurationSeconds;
  final int currentWeeklyStreak;
  final int longestWeeklyStreak;
  final List<AnalyticsTimePoint> volumeSeries;
  final List<AnalyticsTimePoint> frequencySeries;
  final List<MuscleDistributionEntry> muscleDistribution;
  final List<TopExerciseStat> topExercises;
}

@immutable
class MonthlyReportSummary {
  const MonthlyReportSummary({
    required this.year,
    required this.month,
    required this.workoutsCompleted,
    required this.totalDurationSeconds,
    required this.totalVolumeGramReps,
    required this.completedSets,
    required this.prCount,
    required this.activeDays,
    required this.muscleDistribution,
    required this.topExercises,
    required this.previousMonthWorkouts,
    required this.previousMonthVolumeGramReps,
  });

  final int year;
  final int month;
  final int workoutsCompleted;
  final int totalDurationSeconds;
  final int totalVolumeGramReps;
  final int completedSets;
  final int prCount;
  final List<int> activeDays;
  final List<MuscleDistributionEntry> muscleDistribution;
  final List<TopExerciseStat> topExercises;
  final int previousMonthWorkouts;
  final int previousMonthVolumeGramReps;
}

@immutable
class YearlyReportSummary {
  const YearlyReportSummary({
    required this.year,
    required this.totalWorkouts,
    required this.totalVolumeGramReps,
    required this.totalReps,
    required this.totalDurationSeconds,
    this.mostProductiveMonth,
    required this.muscleDistribution,
    required this.topExercises,
    required this.longestWeeklyStreak,
    required this.prCount,
  });

  final int year;
  final int totalWorkouts;
  final int totalVolumeGramReps;
  final int totalReps;
  final int totalDurationSeconds;
  final int? mostProductiveMonth;
  final List<MuscleDistributionEntry> muscleDistribution;
  final List<TopExerciseStat> topExercises;
  final int longestWeeklyStreak;
  final int prCount;
}

@immutable
class PlateBreakdown {
  const PlateBreakdown({
    required this.barWeightGrams,
    required this.targetWeightGrams,
    required this.achievedWeightGrams,
    required this.differenceGrams,
    required this.platesPerSideGrams,
    required this.isExact,
  });

  final int barWeightGrams;
  final int targetWeightGrams;
  final int achievedWeightGrams;
  final int differenceGrams;
  final Map<int, int> platesPerSideGrams;
  final bool isExact;
}

@immutable
class WarmupStage {
  const WarmupStage({required this.percentOfWorking, required this.reps});

  final int percentOfWorking;
  final int reps;
}

@immutable
class WarmupSetPlan {
  const WarmupSetPlan({
    required this.stageIndex,
    required this.weightGrams,
    required this.reps,
    required this.percentOfWorking,
  });

  final int stageIndex;
  final int weightGrams;
  final int reps;
  final int percentOfWorking;
}

@immutable
class OverloadRecommendation {
  const OverloadRecommendation({
    required this.shouldIncrease,
    required this.recommendedWeightGrams,
    required this.reason,
  });

  final bool shouldIncrease;
  final int recommendedWeightGrams;
  final String reason;
}

@immutable
class BackupImportResult {
  const BackupImportResult({
    required this.backupVersion,
    required this.importedRecords,
  });

  final int backupVersion;
  final Map<String, int> importedRecords;
}
