import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/activity_repository_impl.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/backup_repository_impl.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/measurement_repository_impl.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/data/services/nutrition_vision_service.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/repositories/repositories.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final feedbackServiceProvider = Provider<WorkoutFeedbackService>((ref) {
  final service = WorkoutFeedbackService();
  ref.onDispose(service.dispose);
  return service;
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepositoryImpl(ref.watch(appDatabaseProvider));
});

final exerciseRepositoryProvider = Provider<ExerciseRepository>((ref) {
  return ExerciseRepositoryImpl(ref.watch(appDatabaseProvider));
});

final routineRepositoryProvider = Provider<RoutineRepository>((ref) {
  return RoutineRepositoryImpl(ref.watch(appDatabaseProvider));
});

final personalRecordRepositoryProvider = Provider<PersonalRecordRepository>((
  ref,
) {
  return PersonalRecordRepositoryImpl(ref.watch(appDatabaseProvider));
});

final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) {
  return WorkoutRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(personalRecordRepositoryProvider),
  );
});

final measurementRepositoryProvider = Provider<MeasurementRepository>((ref) {
  return MeasurementRepositoryImpl(ref.watch(appDatabaseProvider));
});

final analyticsServiceProvider = Provider<AnalyticsService>((ref) {
  return AnalyticsService(ref.watch(appDatabaseProvider));
});

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return BackupRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(personalRecordRepositoryProvider),
    ref.watch(analyticsServiceProvider),
  );
});

final nutritionRepositoryProvider = Provider<NutritionRepository>((ref) {
  return NutritionRepositoryImpl(ref.watch(appDatabaseProvider));
});

final nutritionVisionClientProvider = Provider<NutritionVisionClient>((ref) {
  return HttpNutritionVisionService();
});

final cloudAuthSyncServiceProvider = Provider<CloudAuthSyncService>((ref) {
  final service = CloudAuthSyncService(ref.watch(appDatabaseProvider));
  service.startEventDrivenSync();
  ref.onDispose(service.dispose);
  return service;
});

final activityRepositoryProvider = Provider<ActivityRepository>(
  (ref) => ActivityRepositoryImpl(ref.watch(appDatabaseProvider)),
);

final activityLogsProvider = StreamProvider<List<ActivityLogEntity>>(
  (ref) => ref.watch(activityRepositoryProvider).watchActivities(),
);

/// Watched by providers that keep a result, so it never outlives the account.
final currentUserIdProvider = Provider<String?>(
  (ref) => ref.watch(authSessionProvider).asData?.value?.userId,
);

final authSessionProvider = StreamProvider<AuthSessionEntity?>((ref) {
  return ref.watch(cloudAuthSyncServiceProvider).watchCurrentSession();
});

final syncStatusProvider = StreamProvider<SyncStatusSnapshot>((ref) {
  return ref.watch(cloudAuthSyncServiceProvider).watchSyncStatus();
});

final syncQueueItemsProvider = StreamProvider<List<SyncQueueItemInfo>>((ref) {
  return ref.watch(cloudAuthSyncServiceProvider).watchSyncQueueItems();
});

// Core reactive streams
final userSettingsProvider = StreamProvider<UserSettingsEntity>((ref) {
  return ref.watch(settingsRepositoryProvider).watchSettings();
});

final userProfileProvider = StreamProvider<UserProfileEntity?>((ref) {
  return ref.watch(settingsRepositoryProvider).watchProfile();
});

final muscleGroupsProvider = StreamProvider<List<MuscleGroupEntity>>((ref) {
  return ref.watch(exerciseRepositoryProvider).watchMuscleGroups();
});

final activeWorkoutProvider = StreamProvider<WorkoutDetailEntity?>((ref) {
  return ref.watch(workoutRepositoryProvider).watchActiveWorkout();
});

final completedWorkoutsProvider = StreamProvider<List<WorkoutEntity>>((ref) {
  return ref
      .watch(workoutRepositoryProvider)
      .watchCompletedWorkouts(const WorkoutHistoryFilter());
});

final routineFoldersProvider = StreamProvider<List<RoutineFolderEntity>>((ref) {
  return ref.watch(routineRepositoryProvider).watchFolders();
});

final routinesProvider = StreamProvider<List<RoutineEntity>>((ref) {
  return ref.watch(routineRepositoryProvider).watchRoutines();
});

final workoutSplitsProvider = StreamProvider<List<WorkoutSplitEntity>>((ref) {
  final repo = ref.watch(routineRepositoryProvider);
  repo.ensureDefaultSplitsSeeded();
  return repo.watchSplits();
});

final recentPersonalRecordsProvider =
    StreamProvider<List<PersonalRecordEntity>>((ref) {
      return ref.watch(personalRecordRepositoryProvider).watchRecentRecords();
    });

final bodyMeasurementsProvider = StreamProvider<List<BodyMeasurementEntity>>((
  ref,
) {
  return ref.watch(measurementRepositoryProvider).watchMeasurements();
});

final progressPhotosProvider = StreamProvider<List<ProgressPhotoEntity>>((ref) {
  return ref.watch(measurementRepositoryProvider).watchPhotos();
});

final nutritionTargetsProvider = StreamProvider<NutritionTargetsEntity>((ref) {
  return ref.watch(nutritionRepositoryProvider).watchNutritionTargets();
});

final customFoodsProvider = StreamProvider<List<FoodCatalogItem>>((ref) {
  return ref.watch(nutritionRepositoryProvider).watchCustomFoods();
});

final dailyNutritionSummaryProvider =
    StreamProvider.family<DailyNutritionSummary, String>((ref, dateKey) {
      return ref.watch(nutritionRepositoryProvider).watchDailySummary(dateKey);
    });
