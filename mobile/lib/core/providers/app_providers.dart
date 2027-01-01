import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/today_provider.dart';
import 'package:ironlog/core/services/idle_workout_watcher.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/activity_repository_impl.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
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
import 'package:ironlog/domain/services/achievements.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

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

final personalRecordRepositoryProvider = Provider<PersonalRecordRepository>((ref) {
  return PersonalRecordRepositoryImpl(ref.watch(appDatabaseProvider));
});

final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) {
  return WorkoutRepositoryImpl(ref.watch(appDatabaseProvider), ref.watch(personalRecordRepositoryProvider));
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
final currentUserIdProvider = Provider<String?>((ref) => ref.watch(authSessionProvider).asData?.value?.userId);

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

/// The units chosen in Settings.
final trainingUnitsProvider = Provider<TrainingUnits>(
  (ref) => ref.watch(
    userSettingsProvider.select(
      (settings) => (
        weight: settings.value?.weightUnit ?? defaultUnits.weight,
        distance: settings.value?.distanceUnit ?? defaultUnits.distance,
      ),
    ),
  ),
);

final userProfileProvider = StreamProvider<UserProfileEntity?>((ref) {
  return ref.watch(settingsRepositoryProvider).watchProfile();
});

final muscleGroupsProvider = StreamProvider<List<MuscleGroupEntity>>((ref) {
  return ref.watch(exerciseRepositoryProvider).watchMuscleGroups();
});

final activeWorkoutProvider = StreamProvider<WorkoutDetailEntity?>((ref) {
  return ref.watch(workoutRepositoryProvider).watchActiveWorkout();
});

/// Looks after the workout under way: one that was forgotten is finished.
final idleWorkoutWatcherProvider = Provider<IdleWorkoutWatcher>((ref) {
  final watcher = IdleWorkoutWatcher(ref.watch(workoutRepositoryProvider), ref.watch(feedbackServiceProvider));
  ref.onDispose(watcher.dispose);
  ref.listen(activeWorkoutProvider, (_, active) {
    if (active.hasValue) watcher.follow(active.value);
  }, fireImmediately: true);
  return watcher;
});

/// The workout that was finished automatically, until the user has seen it.
final autoFinishedWorkoutProvider = StreamProvider<AutoFinishedWorkout?>(
  (ref) => ref.watch(workoutRepositoryProvider).watchAutoFinished(),
);

final completedWorkoutsProvider = StreamProvider<List<WorkoutEntity>>((ref) {
  return ref
      .watch(workoutRepositoryProvider)
      .watchCompletedWorkouts(const WorkoutHistoryFilter())
      // The database reports every write to the table, also those to the workout under way.
      .distinct(_sameWorkouts);
});

bool _sameWorkouts(List<WorkoutEntity> a, List<WorkoutEntity> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    final x = a[i], y = b[i];
    if (x.id != y.id ||
        x.updatedAtMs != y.updatedAtMs ||
        x.startedAtMs != y.startedAtMs ||
        x.durationSeconds != y.durationSeconds ||
        x.name != y.name ||
        x.notes != y.notes) {
      return false;
    }
  }
  return true;
}

/// An exercise with its notes and its whole history.
final exerciseDetailProvider = FutureProvider.family<ExerciseDetailEntity, String>((ref, id) async {
  final exercises = ref.watch(exerciseRepositoryProvider);
  // A finished, edited or deleted workout changes the history.
  await ref.watch(trainingRevisionProvider.future);
  return exercises.getExerciseDetail(id);
});

// ---- Statistics

/// Moves on when the statistics have to be worked out again.
final trainingRevisionProvider = StreamProvider<int>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(analyticsServiceProvider).watchTrainingRevision();
});

/// All finished workouts for the statistics, the oldest first. They are read once and kept:
/// another period, filter or chart works with the same list and never goes to the database.
final trainingSessionsProvider = FutureProvider<List<TrainingSession>>((ref) async {
  final analytics = ref.watch(analyticsServiceProvider);
  await ref.watch(trainingRevisionProvider.future);
  return analytics.loadTrainingSessions();
});

/// Every personal record, the latest first.
final personalRecordsProvider = FutureProvider<List<RecentPersonalRecord>>((ref) async {
  final analytics = ref.watch(analyticsServiceProvider);
  await ref.watch(trainingRevisionProvider.future);
  return analytics.loadPersonalRecords();
});

/// What was reached so far, from every finished workout and record.
final achievementsProvider = FutureProvider<Achievements>((ref) async {
  final today = ref.watch(todayProvider);
  final unit = ref.watch(trainingUnitsProvider).weight;
  final (weekStartDay, sessions, records) = await (
    _weekStartDay(ref),
    ref.watch(trainingSessionsProvider.future),
    ref.watch(personalRecordsProvider.future),
  ).wait;
  return Achievements.of(sessions: sessions, records: records, today: today, weekStartDay: weekStartDay, unit: unit);
});

/// The first day of the week, once it is known.
Future<int> _weekStartDay(Ref ref) => ref.watch(userSettingsProvider.selectAsync((settings) => settings.weekStartDay));

final monthlyReportProvider = FutureProvider.autoDispose.family<MonthlyReportSummary, ({int year, int month})>((
  ref,
  at,
) async {
  final analytics = ref.watch(analyticsServiceProvider);
  await ref.watch(trainingRevisionProvider.future);
  return analytics.getMonthlyReport(year: at.year, month: at.month);
});

final yearlyReportProvider = FutureProvider.autoDispose.family<YearlyReportSummary, int>((ref, year) async {
  final analytics = ref.watch(analyticsServiceProvider);
  final (_, weekStartDay) = await (ref.watch(trainingRevisionProvider.future), _weekStartDay(ref)).wait;
  return analytics.getYearlyReport(year, weekStartDay: weekStartDay);
});

final routineFoldersProvider = StreamProvider<List<RoutineFolderEntity>>((ref) {
  return ref.watch(routineRepositoryProvider).watchFolders();
});

final routinesProvider = StreamProvider<List<RoutineEntity>>((ref) {
  return ref.watch(routineRepositoryProvider).watchRoutines();
});

/// Routines that were put away, but can be brought back.
final archivedRoutinesProvider = StreamProvider.autoDispose<List<RoutineEntity>>((ref) {
  return ref
      .watch(routineRepositoryProvider)
      .watchRoutines(includeArchived: true)
      .map(
        (routines) => [
          for (final r in routines)
            if (r.isArchived) r,
        ],
      );
});

final workoutSplitsProvider = StreamProvider<List<WorkoutSplitEntity>>((ref) {
  final repo = ref.watch(routineRepositoryProvider);
  repo.ensureDefaultSplitsSeeded();
  return repo.watchSplits();
});

/// The split the user follows.
final activeSplitProvider = Provider<WorkoutSplitEntity?>((ref) {
  final id = ref.watch(userSettingsProvider.select((s) => s.value?.activeSplitId));
  if (id == null) return null;
  return ref.watch(workoutSplitsProvider).value?.firstWhereOrNull((s) => s.id == id);
});

/// The routines of that split, the one whose turn it is first: it follows the one trained last.
final splitRoutinesProvider = Provider<List<RoutineEntity>>((ref) {
  final folder = ref.watch(activeSplitProvider.select((s) => s?.folderId));
  if (folder == null) return const [];
  final days = (ref.watch(routinesProvider).value ?? const <RoutineEntity>[])
      .where((r) => r.folderId == folder && !r.isArchived)
      .sorted((a, b) => a.sortOrder.compareTo(b.sortOrder));
  final last = ref
      .watch(completedWorkoutsProvider)
      .value
      ?.map((w) => days.indexWhere((r) => r.id == w.routineId))
      .firstWhereOrNull((i) => i >= 0);
  if (last == null) return days;
  return [...days.skip(last + 1), ...days.take(last + 1)];
});

final bodyMeasurementsProvider = StreamProvider<List<BodyMeasurementEntity>>((ref) {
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

final dailyNutritionSummaryProvider = StreamProvider.family<DailyNutritionSummary, String>((ref, dateKey) {
  return ref.watch(nutritionRepositoryProvider).watchDailySummary(dateKey);
});
