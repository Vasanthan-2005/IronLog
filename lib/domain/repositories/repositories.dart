import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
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
}

abstract interface class WorkoutRepository {
  Stream<WorkoutDetailEntity?> watchActiveWorkout();
  Future<WorkoutDetailEntity?> getActiveWorkout();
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
  Future<void> togglePauseWorkout(String workoutId);
  Future<void> setRestTimer({
    required String workoutId,
    required int? startedAtMs,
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

  Future<WorkoutSummaryResult> finishWorkout(String workoutId);
  Future<void> discardWorkout(String workoutId);
  Future<void> updateRoutineFromWorkout({
    required String routineId,
    required String workoutId,
  });

  Stream<List<WorkoutEntity>> watchCompletedWorkouts(
    WorkoutHistoryFilter filter,
  );
  Future<WorkoutDetailEntity> getWorkoutDetail(String workoutId);
  Future<void> saveEditedCompletedWorkout(WorkoutDetailEntity detail);
  Future<void> deleteCompletedWorkout(String workoutId);
  Future<WorkoutEntity> duplicateCompletedWorkout(String workoutId);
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
  Future<String> exportMonthlyReportCsv({
    required int year,
    required int month,
  });
  Future<BackupImportResult> importFullJsonBackup(
    String jsonContent, {
    required bool confirmedOverwrite,
  });
}
