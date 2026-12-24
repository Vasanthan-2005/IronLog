import 'package:flutter/foundation.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/widgets/anatomical_3d_viewer.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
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
    this.weeklySetCount = 0,
    this.weeklyVolumeGramReps = 0,
    this.previousPeriodVolumeGramReps = 0,
    this.sessionCount = 0,
    this.directSets = 0.0,
    this.indirectSets = 0.0,
    this.weeklyDirectSets = 0.0,
    this.weeklyIndirectSets = 0.0,
    this.stabilizerExposures = 0,
    this.estimatedEffectiveVolumeGramReps = 0,
    this.weeklyEstimatedEffectiveVolumeGramReps = 0,
    this.isometricDurationSeconds = 0,
  });

  final String muscleId;
  final String muscleName;
  final String muscleSlug;
  final int setCount;
  final int volumeGramReps;
  final int weeklySetCount;
  final int weeklyVolumeGramReps;
  final int previousPeriodVolumeGramReps;
  final int sessionCount;
  final double directSets;
  final double indirectSets;
  final double weeklyDirectSets;
  final double weeklyIndirectSets;
  final int stabilizerExposures;
  final int estimatedEffectiveVolumeGramReps;
  final int weeklyEstimatedEffectiveVolumeGramReps;
  final int isometricDurationSeconds;

  double get effectiveTotalSets => directSets + indirectSets;
  double get weeklyEffectiveTotalSets => weeklyDirectSets + weeklyIndirectSets;
}

@immutable
class RecentPersonalRecord {
  const RecentPersonalRecord({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    required this.recordType,
    required this.valuePrimary,
    this.valueSecondary,
    required this.achievedAtMs,
  });

  final String id;
  final String exerciseId;
  final String exerciseName;
  final PersonalRecordType recordType;
  final int valuePrimary;
  final int? valueSecondary;
  final int achievedAtMs;
}

@immutable
class TopExerciseStat {
  const TopExerciseStat({
    required this.exerciseId,
    required this.exerciseName,
    this.equipment = EquipmentType.other,
    this.exerciseType = ExerciseType.weightedReps,
    this.muscleSlug = '',
    this.resistanceMode = ResistanceCalculationMode.externalWeight,
    this.isUnilateral = false,
    required this.workoutCount,
    required this.setCount,
    required this.totalVolumeGramReps,
    this.estimatedEffectiveVolumeGramReps = 0,
    this.bodyweightVolumeGramReps = 0,
    this.isometricDurationSeconds = 0,
    this.totalDurationSeconds = 0,
    this.bestDurationSeconds,
    this.totalReps = 0,
    this.bestExternalLoadGrams = 0,
    this.bestEffectiveLoadGrams,
    this.progressionNote,
    this.progressionPositive = false,
  });

  final String exerciseId;
  final String exerciseName;
  final EquipmentType equipment;
  final ExerciseType exerciseType;
  final String muscleSlug;
  final ResistanceCalculationMode resistanceMode;
  final bool isUnilateral;
  final int workoutCount;
  final int setCount;
  final int totalVolumeGramReps;
  final int estimatedEffectiveVolumeGramReps;
  final int bodyweightVolumeGramReps;
  final int isometricDurationSeconds;
  final int totalDurationSeconds;
  final int? bestDurationSeconds;
  final int totalReps;
  final int bestExternalLoadGrams;
  final int? bestEffectiveLoadGrams;
  final String? progressionNote;
  final bool progressionPositive;
}

@immutable
class AnalyticsFilter {
  const AnalyticsFilter({
    this.range = TimeFilterRange.thirtyDays,
    this.todayOnly = false,
    this.customStartMs,
    this.customEndMs,
    this.exerciseId,
    this.muscleGroupId,
    this.equipment,
  });

  final TimeFilterRange range;
  final bool todayOnly;
  final int? customStartMs;
  final int? customEndMs;
  final String? exerciseId;
  final String? muscleGroupId;
  final EquipmentType? equipment;

  bool get hasEntityFilter =>
      exerciseId != null || muscleGroupId != null || equipment != null;

  AnalyticsFilter copyWith({
    TimeFilterRange? range,
    bool? todayOnly,
    int? Function()? customStartMs,
    int? Function()? customEndMs,
    String? Function()? exerciseId,
    String? Function()? muscleGroupId,
    EquipmentType? Function()? equipment,
  }) {
    return AnalyticsFilter(
      range: range ?? this.range,
      todayOnly: todayOnly ?? this.todayOnly,
      customStartMs: customStartMs != null ? customStartMs() : this.customStartMs,
      customEndMs: customEndMs != null ? customEndMs() : this.customEndMs,
      exerciseId: exerciseId != null ? exerciseId() : this.exerciseId,
      muscleGroupId:
          muscleGroupId != null ? muscleGroupId() : this.muscleGroupId,
      equipment: equipment != null ? equipment() : this.equipment,
    );
  }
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
    this.anatomyProfile = WorkoutAnatomyProfile.empty,
    this.subMuscleStats = const {},
    this.parentMuscleStats = const {},
    this.prCountInRange = 0,
    this.setsSeries = const [],
    this.repsSeries = const [],
    this.durationSeries = const [],
    this.previousPeriodWorkouts = 0,
    this.previousPeriodVolumeGramReps = 0,
    this.previousPeriodSets = 0,
    this.previousPeriodReps = 0,
    this.weeklyMuscleStats = const [],
    this.frequentlyTrainedMuscles = const [],
    this.undertrainedMuscles = const [],
    this.recentRecords = const [],
    this.externalWorkingVolumeGramReps = 0,
    this.estimatedEffectiveVolumeGramReps = 0,
    this.bodyweightVolumeGramReps = 0,
    this.weeklyEstimatedEffectiveVolumeGramReps = 0,
    this.weeklyWorkingSetCount = 0,
    this.isometricDurationSeconds = 0,
    this.isometricSetCount = 0,
    this.totalDurationVolumeSeconds = 0,
    this.durationExerciseSetCount = 0,
    this.estimatedEffectiveVolumeSeries = const [],
    this.isometricDurationSeries = const [],
    this.hasUnresolvedBodyweightWorkouts = false,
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
  final WorkoutAnatomyProfile anatomyProfile;
  final Map<String, AnatomyMuscleStats> subMuscleStats;
  final Map<String, AnatomyMuscleStats> parentMuscleStats;
  final int prCountInRange;
  final List<AnalyticsTimePoint> setsSeries;
  final List<AnalyticsTimePoint> repsSeries;
  final List<AnalyticsTimePoint> durationSeries;
  final int previousPeriodWorkouts;
  final int previousPeriodVolumeGramReps;
  final int previousPeriodSets;
  final int previousPeriodReps;
  final List<MuscleDistributionEntry> weeklyMuscleStats;
  final List<MuscleDistributionEntry> frequentlyTrainedMuscles;
  final List<MuscleDistributionEntry> undertrainedMuscles;
  final List<RecentPersonalRecord> recentRecords;

  /// Separated calculation-engine metrics:
  /// - External working tonnage (warm-ups excluded).
  final int externalWorkingVolumeGramReps;

  /// - Estimated effective resistance volume (external + bodyweight factors).
  final int estimatedEffectiveVolumeGramReps;

  /// - Portion of estimated effective volume from bodyweight/weighted-BW/assisted exercises.
  final int bodyweightVolumeGramReps;
  final int weeklyEstimatedEffectiveVolumeGramReps;
  final int weeklyWorkingSetCount;
  final int isometricDurationSeconds;
  final int isometricSetCount;
  final int totalDurationVolumeSeconds;
  final int durationExerciseSetCount;
  final List<AnalyticsTimePoint> estimatedEffectiveVolumeSeries;
  final List<AnalyticsTimePoint> isometricDurationSeries;
  final bool hasUnresolvedBodyweightWorkouts;
}

@immutable
class YearMonthBreakdownPoint {
  const YearMonthBreakdownPoint({
    required this.month,
    required this.workouts,
    required this.volumeGramReps,
    required this.completedSets,
    required this.totalReps,
    required this.prCount,
  });

  final int month;
  final int workouts;
  final int volumeGramReps;
  final int completedSets;
  final int totalReps;
  final int prCount;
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
    this.totalReps = 0,
    this.previousMonthSets = 0,
    this.previousMonthReps = 0,
    this.previousMonthPrCount = 0,
    this.volumeSeries = const [],
    this.setsSeries = const [],
    this.repsSeries = const [],
    this.recentRecords = const [],
    this.anatomyProfile = WorkoutAnatomyProfile.empty,
    this.subMuscleStats = const {},
    this.parentMuscleStats = const {},
    this.totalDurationVolumeSeconds = 0,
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
  /// All of the month before are 0 if the records only began in the middle of it.
  final int previousMonthWorkouts;
  final int previousMonthVolumeGramReps;
  final int totalReps;
  final int previousMonthSets;
  final int previousMonthReps;
  final int previousMonthPrCount;
  final List<AnalyticsTimePoint> volumeSeries;
  final List<AnalyticsTimePoint> setsSeries;
  final List<AnalyticsTimePoint> repsSeries;
  final List<RecentPersonalRecord> recentRecords;
  final WorkoutAnatomyProfile anatomyProfile;
  final Map<String, AnatomyMuscleStats> subMuscleStats;
  final Map<String, AnatomyMuscleStats> parentMuscleStats;
  final int totalDurationVolumeSeconds;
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
    this.totalCompletedSets = 0,
    this.activeDaysCount = 0,
    this.previousYearWorkouts = 0,
    this.previousYearVolumeGramReps = 0,
    this.monthlyBreakdown = const [],
    this.recentRecords = const [],
    this.anatomyProfile = WorkoutAnatomyProfile.empty,
    this.subMuscleStats = const {},
    this.parentMuscleStats = const {},
    this.totalDurationVolumeSeconds = 0,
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
  final int totalCompletedSets;
  final int activeDaysCount;
  /// Both of the year before are 0 if the records only began in the middle of it.
  final int previousYearWorkouts;
  final int previousYearVolumeGramReps;
  final List<YearMonthBreakdownPoint> monthlyBreakdown;
  final List<RecentPersonalRecord> recentRecords;
  final WorkoutAnatomyProfile anatomyProfile;
  final Map<String, AnatomyMuscleStats> subMuscleStats;
  final Map<String, AnatomyMuscleStats> parentMuscleStats;
  final int totalDurationVolumeSeconds;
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
    this.modality = OverloadModality.weightedStrength,
    this.recommendedReps,
    this.recommendedDurationSeconds,
    this.recommendedAssistanceGrams,
    this.isUnilateral = false,
  });

  final bool shouldIncrease;
  final int recommendedWeightGrams;
  final String reason;
  final OverloadModality modality;
  final int? recommendedReps;
  final int? recommendedDurationSeconds;
  final int? recommendedAssistanceGrams;
  final bool isUnilateral;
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
