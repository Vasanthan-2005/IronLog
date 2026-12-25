import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

abstract interface class ExerciseRepository {
  Stream<List<MuscleGroupEntity>> watchMuscleGroups();
  Stream<List<ExerciseEntity>> watchExercises(ExerciseFilter filter);
  Future<List<ExerciseEntity>> getRecentExercises({int limit = 10});
  Future<ExerciseDetailEntity> getExerciseDetail(String exerciseId);
  Future<ExerciseEntity> createCustomExercise({
    required String name,
    required String description,
    required EquipmentType equipment,
    required String primaryMuscleId,
    required List<String> secondaryMuscleIds,
    required ExerciseType exerciseType,
    required String instructions,
    int defaultIncrementGrams = 2500,
    String? initialNote,
    String? imagePath,
    ResistanceCalculationMode? resistanceMode,
    int? bodyweightFactorBps,
    int? resistanceRatioBps,
    int? machineBaseWeightGrams,
    bool? isUnilateral,
    bool? supportsPerHandPair,
    List<String> stabilizerMuscleIds = const [],
  });
  Future<ExerciseEntity> updateCustomExercise({
    required String exerciseId,
    required String name,
    required String description,
    required EquipmentType equipment,
    required String primaryMuscleId,
    required List<String> secondaryMuscleIds,
    required ExerciseType exerciseType,
    required String instructions,
    int defaultIncrementGrams = 2500,
    String? imagePath,
    bool clearImage = false,
    ResistanceCalculationMode? resistanceMode,
    int? bodyweightFactorBps,
    int? resistanceRatioBps,
    int? machineBaseWeightGrams,
    bool? isUnilateral,
    bool? supportsPerHandPair,
    List<String> stabilizerMuscleIds = const [],
  });
  Future<void> updateExerciseCalculationConfig({
    required String exerciseId,
    ResistanceCalculationMode? resistanceMode,
    int? bodyweightFactorBps,
    int? resistanceRatioBps,
    int? machineBaseWeightGrams,
    bool? isUnilateral,
    bool? supportsPerHandPair,
  });
  Future<void> toggleFavorite(String exerciseId);
  Future<void> archiveExercise(String exerciseId);
  Future<void> unarchiveExercise(String exerciseId);
  Future<void> addExerciseNote({
    required String exerciseId,
    required String note,
    bool isPinned = false,
  });
  Future<void> togglePinExerciseNote(String noteId);
  Future<void> deleteExerciseNote(String noteId);
}

abstract interface class RoutineRepository {
  Stream<List<RoutineFolderEntity>> watchFolders();
  Stream<List<RoutineEntity>> watchRoutines({bool includeArchived = false});
  Stream<RoutineDetailEntity?> watchRoutineDetail(String routineId);
  Future<RoutineDetailEntity> getRoutineDetail(String routineId);
  Future<RoutineFolderEntity> createFolder(String name);
  Future<void> renameFolder(String folderId, String name);
  Future<void> deleteFolder(String folderId);
  Future<void> reorderFolders(List<String> orderedFolderIds);
  Future<RoutineEntity> createRoutine({
    required String name,
    String? folderId,
    String notes = '',
  });
  Future<void> renameRoutine(String routineId, String name);
  Future<void> updateRoutineNotes(String routineId, String notes);
  Future<void> moveRoutineToFolder(String routineId, String? folderId);
  Future<void> reorderRoutines(List<String> orderedRoutineIds);
  Future<RoutineEntity> duplicateRoutine(String routineId);
  Future<void> archiveRoutine(String routineId);

  /// Brings an archived routine back into the list.
  Future<void> unarchiveRoutine(String routineId);
  Future<void> deleteRoutine(String routineId);
  Future<void> saveRoutineStructure({
    required String routineId,
    required String name,
    required String notes,
    required List<RoutineExerciseEntity> exercises,
  });
  Future<RoutineFolderEntity> createSplitProgram({
    required String folderName,
    required List<SplitDayTemplate> days,
  });
  Stream<List<WorkoutSplitEntity>> watchSplits();
  Future<void> ensureDefaultSplitsSeeded();
  Future<WorkoutSplitEntity> saveSplit(WorkoutSplitEntity split);
  Future<WorkoutSplitEntity> createCustomSplit({
    required String name,
    required String description,
    required String goal,
    required List<SplitDayTemplate> days,
  });
  Future<WorkoutSplitEntity> activateSplit(String splitId);
  Future<void> deleteSplit(String splitId);
}

abstract interface class WorkoutRepository {
  Stream<WorkoutDetailEntity?> watchActiveWorkout();
  Future<WorkoutDetailEntity?> getActiveWorkout();

  /// Finishes the workout under way if nothing was logged in it for `WorkoutIdleRule.limit`.
  /// Returns it, or null if there was nothing to finish. A second call does nothing.
  Future<AutoFinishedWorkout?> finishIdleWorkout({int? nowMs});

  /// The latest workout that was finished automatically, until [dismissAutoFinished] is called.
  Stream<AutoFinishedWorkout?> watchAutoFinished();
  Future<void> dismissAutoFinished();
  Future<WorkoutDetailEntity> startEmptyWorkout({String name = 'Workout'});
  Future<WorkoutDetailEntity> startRoutineWorkout(String routineId);
  Future<WorkoutDetailEntity> startFromPreviousWorkout(String workoutId);

  Future<void> updateWorkoutMeta({
    required String workoutId,
    String? name,
    String? notes,
    int? startedAtMs,
    int? durationSeconds,
  });

  /// How long the warm-up or the warm-down took; 0 for none.
  Future<void> setPhaseMinutes(String workoutId, WorkoutPhase phase, int minutes);
  Future<void> togglePauseWorkout(String workoutId);
  Future<void> setRestTimer({
    required String workoutId,
    required int? startedAtMs,
    int? targetAtMs,
    required int? durationSeconds,
    required int? remainingSeconds,
    required bool isPaused,
    String? exerciseId,
  });

  Future<WorkoutExerciseEntity> addExerciseToWorkout({
    required String workoutId,
    required String exerciseId,
  });
  Future<void> replaceWorkoutExercise({
    required String workoutExerciseId,
    required String newExerciseId,
  });
  Future<void> removeWorkoutExercise(String workoutExerciseId);
  Future<void> updateWorkoutExerciseNotes(
    String workoutExerciseId,
    String notes,
  );
  Future<void> updateWorkoutExerciseRest(
    String workoutExerciseId,
    int restSeconds,
  );
  Future<void> updateWorkoutExerciseLoadInputMode(
    String workoutExerciseId,
    LoadInputMode loadInputMode,
  );
  Future<void> updateWorkoutBodyweightSnapshot(
    String workoutId,
    int? bodyweightGrams,
  );
  Future<void> setWorkoutExerciseSuperset({
    required List<String> workoutExerciseIds,
    required String? supersetGroupId,
  });
  Future<void> reorderWorkoutExercises(
    String workoutId,
    List<String> orderedWorkoutExerciseIds,
  );

  Future<WorkoutSetEntity> addSet(String workoutExerciseId);
  Future<WorkoutSetEntity> duplicateSet(String workoutSetId);
  Future<void> deleteSet(String workoutSetId);
  Future<void> reorderSets(
    String workoutExerciseId,
    List<String> orderedSetIds,
  );
  Future<void> updateSet(WorkoutSetEntity set);
  Future<void> updateSetAndCascadeWeight({
    required WorkoutSetEntity editedSet,
    required int? weightGrams,
    int stepGrams = 0,
  });

  Future<WorkoutSummaryResult> finishWorkout(String workoutId);
  Future<WorkoutSummaryResult> getWorkoutSummary(String workoutId);
  Future<void> discardWorkout(String workoutId);
  Future<void> updateRoutineFromWorkout({
    required String routineId,
    required String workoutId,
  });
  Future<RoutineEntity> createRoutineFromWorkout({
    required String workoutId,
    String? name,
    String? folderId,
    String notes = '',
  });

  Stream<List<WorkoutEntity>> watchCompletedWorkouts(
    WorkoutHistoryFilter filter,
  );
  Future<Map<String, WorkoutHistoryMetrics>> getCompletedWorkoutHistoryMetrics(
    List<String> workoutIds,
  );
  Future<WorkoutDetailEntity> getWorkoutDetail(String workoutId);
  Future<void> saveEditedCompletedWorkout(WorkoutDetailEntity detail);
  Future<void> deleteCompletedWorkout(String workoutId);
  Future<WorkoutEntity> duplicateCompletedWorkout(String workoutId);
  Future<int> recalculateHistoricalWorkouts();
}

/// Cardio and sports, logged separately from gym sessions.
abstract interface class ActivityRepository {
  Stream<List<ActivityLogEntity>> watchActivities();
  Future<ActivityLogEntity> saveActivity(ActivityLogEntity activity);
  Future<void> deleteActivity(String id);
}

abstract interface class PersonalRecordRepository {
  Stream<List<PersonalRecordEntity>> watchRecentRecords({int limit = 20});
  Future<List<PersonalRecordEntity>> getRecordsForExercise(String exerciseId);
  Future<List<PersonalRecordEntity>> evaluateAndPersistForWorkout(
    String workoutId,
  );
  Future<void> recalculateAllRecords();
}

abstract interface class MeasurementRepository {
  Stream<List<BodyMeasurementEntity>> watchMeasurements();
  Future<BodyMeasurementEntity> saveMeasurement(BodyMeasurementEntity entity);
  Future<void> deleteMeasurement(String measurementId);
  Stream<List<ProgressPhotoEntity>> watchPhotos();
  Future<ProgressPhotoEntity> savePhoto(ProgressPhotoEntity photo);
  Future<void> replacePhotoFile({
    required String photoId,
    required String newFilePath,
  });
  Future<void> deletePhoto(String photoId);
}

abstract interface class SettingsRepository {
  Stream<UserProfileEntity?> watchProfile();
  Future<UserProfileEntity> ensureProfile();
  Future<void> saveProfile(UserProfileEntity profile);
  Stream<UserSettingsEntity> watchSettings();
  Future<UserSettingsEntity> getSettings();
  Future<void> saveSettings(UserSettingsEntity settings);
}

abstract interface class BackupRepository {
  Future<String> exportFullJsonBackup();
  Future<String> exportWorkoutsCsv();
  Future<String> exportExerciseHistoryCsv();
  Future<String> exportMeasurementsCsv();
  Future<String> exportActivitiesCsv();
  Future<String> exportMonthlyReportCsv({
    required int year,
    required int month,
  });
  Future<BackupImportResult> importFullJsonBackup(
    String jsonContent, {
    required bool confirmedOverwrite,
  });
  Future<void> clearAllData();
}

abstract interface class NutritionRepository {
  Stream<NutritionTargetsEntity> watchNutritionTargets();
  Future<NutritionTargetsEntity> getNutritionTargets();
  Future<void> saveNutritionTargets(NutritionTargetsEntity targets);

  Stream<DailyNutritionSummary> watchDailySummary(String dateKey);
  Future<DailyNutritionSummary> getDailySummary(String dateKey);

  Stream<List<FoodCatalogItem>> watchCustomFoods();
  Future<List<FoodCatalogItem>> searchFoods(String query, {String? category});
  Future<FoodCatalogItem> saveCustomFood(FoodCatalogItem item);
  Future<void> deleteCustomFood(String foodId);

  Future<FoodEntryEntity> addFoodEntry(FoodEntryEntity entry);
  Future<List<FoodEntryEntity>> addVisionEntriesBatch({
    required String requestId,
    required List<FoodEntryEntity> entries,
  });
  Future<FoodEntryEntity> updateFoodEntry(FoodEntryEntity entry);
  Future<void> deleteFoodEntry(String entryId);
}
