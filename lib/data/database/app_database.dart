import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/data/database/tables/ironlog_tables.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    UserProfiles,
    UserSettings,
    MuscleGroups,
    Exercises,
    ExerciseMuscles,
    ExerciseMedia,
    ExerciseNotes,
    RoutineFolders,
    Routines,
    RoutineExercises,
    RoutineSets,
    Workouts,
    WorkoutExercises,
    WorkoutSets,
    PersonalRecords,
    BodyMeasurements,
    ProgressPhotos,
    WorkoutTags,
    WorkoutTagLinks,
    WorkoutEvents,
    BackupMetadata,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? _openDefaultConnection());

  /// Named constructor for unit and migration tests.
  AppDatabase.forTesting(super.executor);

  static const String defaultProfileId = 'local-user-profile';
  static const String defaultSettingsId = 'local-user-settings';

  @override
  int get schemaVersion => 5;

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(
      name: 'ironlog_db',
      native: const DriftNativeOptions(shareAcrossIsolates: false),
    );
  }

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await seedInitialData();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          await _migrateV1ToV2(m);
        }
        if (from < 3) {
          await _ensureSeedIntegrity();
        }
        if (from < 4) {
          await _migrateToV4(m);
        }
        if (from < 5) {
          await _migrateToV5(m);
        }
      },
      beforeOpen: (OpeningDetails details) async {
        await customStatement('PRAGMA foreign_keys = ON;');
        if (!details.wasCreated) {
          await _ensureSeedIntegrity();
        }
      },
    );
  }

  Future<void> _migrateV1ToV2(Migrator m) async {
    // Handles upgrading an earlier v1 schema cleanly into v2.
    await m.createTable(workoutTags);
    await m.createTable(workoutTagLinks);
    await m.createTable(workoutEvents);
    await m.createTable(backupMetadata);

    final settingsCols = await customSelect('PRAGMA table_info(user_settings);')
        .get();
    final hasWarmupPr = settingsCols.any(
      (row) => row.read<String>('name') == 'include_warmups_in_pr',
    );
    if (!hasWarmupPr) {
      await m.addColumn(userSettings, userSettings.includeWarmupsInPr);
    }

    final workoutCols = await customSelect('PRAGMA table_info(workouts);')
        .get();
    final hasTimerEx = workoutCols.any(
      (row) => row.read<String>('name') == 'active_timer_exercise_id',
    );
    if (!hasTimerEx) {
      await m.addColumn(workouts, workouts.activeTimerExerciseId);
    }
  }

  Future<void> _migrateToV4(Migrator m) async {
    final settingsCols = await customSelect('PRAGMA table_info(user_settings);')
        .get();
    final hasRestEnabled = settingsCols.any(
      (row) => row.read<String>('name') == 'rest_timer_enabled',
    );
    if (!hasRestEnabled) {
      await m.addColumn(userSettings, userSettings.restTimerEnabled);
    }
  }

  Future<void> _migrateToV5(Migrator m) async {
    final settingsCols = await customSelect('PRAGMA table_info(user_settings);')
        .get();
    final hasThemeVariant = settingsCols.any(
      (row) => row.read<String>('name') == 'theme_variant',
    );
    if (!hasThemeVariant) {
      await m.addColumn(userSettings, userSettings.themeVariant);
    }
  }

  /// Idempotent seeding for muscle groups, 230 original exercises, tags, and defaults.
  Future<void> seedInitialData() async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    await transaction(() async {
      await batch((b) {
        b.insertAllOnConflictUpdate(
          muscleGroups,
          ExerciseSeedCatalog.muscleGroups.map(
            (mg) => MuscleGroupsCompanion.insert(
              id: mg.id,
              slug: mg.slug,
              name: mg.name,
              bodyRegion: mg.bodyRegion,
              sortOrder: mg.sortOrder,
            ),
          ),
        );

        b.insertAll(
          exercises,
          ExerciseSeedCatalog.exercises.map(
            (ex) => ExercisesCompanion.insert(
              id: ex.id,
              name: ex.name,
              description: Value(ex.description),
              equipment: ex.equipment.dbValue,
              primaryMuscleId: ex.primaryMuscleId,
              exerciseType: ex.exerciseType.dbValue,
              instructions: Value(ex.instructions),
              defaultIncrementGrams: Value(ex.defaultIncrementGrams),
              isCustom: const Value(false),
              isFavorite: const Value(false),
              createdAtMs: now,
              updatedAtMs: now,
            ),
          ),
          mode: InsertMode.insertOrIgnore,
        );

        final muscleLinks = <ExerciseMusclesCompanion>[];
        final mediaRows = <ExerciseMediaCompanion>[];
        for (final ex in ExerciseSeedCatalog.exercises) {
          muscleLinks.add(
            ExerciseMusclesCompanion.insert(
              exerciseId: ex.id,
              muscleGroupId: ex.primaryMuscleId,
              role: const Value('primary'),
            ),
          );
          for (final secId in ex.secondaryMuscleIds) {
            if (secId != ex.primaryMuscleId) {
              muscleLinks.add(
                ExerciseMusclesCompanion.insert(
                  exerciseId: ex.id,
                  muscleGroupId: secId,
                  role: const Value('secondary'),
                ),
              );
            }
          }
          mediaRows.add(
            ExerciseMediaCompanion.insert(
              id: 'media-${ex.id}',
              exerciseId: ex.id,
              mediaType: 'anatomical_rig',
              assetPath: ExerciseAnimationRegistry.rigUriForExercise(ex.id),
              caption: Value('${ex.name} animated form guide'),
              sortOrder: const Value(0),
            ),
          );
        }

        b.insertAll(
          exerciseMuscles,
          muscleLinks,
          mode: InsertMode.insertOrIgnore,
        );
        b.insertAllOnConflictUpdate(exerciseMedia, mediaRows);

        b.insertAll(
          workoutTags,
          ExerciseSeedCatalog.defaultWorkoutTags.map(
            (t) => WorkoutTagsCompanion.insert(
              id: t.$1,
              name: t.$2,
              colorHex: Value(t.$3),
              createdAtMs: now,
            ),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      });

      await into(userSettings).insert(
        UserSettingsCompanion.insert(id: defaultSettingsId, updatedAtMs: now),
        mode: InsertMode.insertOrIgnore,
      );

      await into(userProfiles).insert(
        UserProfilesCompanion.insert(
          id: defaultProfileId,
          displayName: 'Athlete',
          createdAtMs: now,
          updatedAtMs: now,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  Future<void> _ensureSeedIntegrity() async {
    final tableCheck = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'muscle_groups';",
    ).get();
    if (tableCheck.isEmpty) return;

    final countRow = await customSelect(
      'SELECT COUNT(*) AS cnt FROM exercises WHERE is_custom = 0;',
    ).getSingle();
    if (countRow.read<int>('cnt') < ExerciseSeedCatalog.exercises.length) {
      await seedInitialData();
    }
  }
}
