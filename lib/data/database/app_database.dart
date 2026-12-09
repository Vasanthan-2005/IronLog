import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/data/database/tables/ironlog_tables.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';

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
    WorkoutSplits,
    NutritionTargets,
    CustomFoods,
    FoodEntries,
    AuthSessions,
    SyncQueue,
    SyncMetadata,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? _openDefaultConnection());

  static const String defaultProfileId = 'local-user-profile';
  static const String defaultSettingsId = 'local-user-settings';
  static const String defaultNutritionTargetsId = 'local-nutrition-targets';
  static const String currentSessionId = 'current_session';
  static const String globalSyncMetadataId = 'global';

  @override
  int get schemaVersion => 11;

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
        if (from < 6) {
          await _migrateToV6(m);
        }
        if (from < 7) {
          await _migrateToV7(m);
        }
        if (from < 8) {
          await _migrateToV8(m);
        }
        if (from < 9) {
          await _migrateToV9(m);
        }
        if (from < 10) {
          await _migrateToV10(m);
        }
        if (from < 11) {
          await _migrateToV11(m);
        }
      },
      beforeOpen: (OpeningDetails details) async {
        await customStatement('PRAGMA foreign_keys = ON;');
        await customStatement('PRAGMA journal_mode = WAL;');
        await customStatement('PRAGMA synchronous = NORMAL;');
        await customStatement('PRAGMA temp_store = MEMORY;');
        if (!details.wasCreated) {
          if (details.hadUpgrade) {
            await _ensureSeedIntegrity();
          } else {
            final countRow = await customSelect(
              'SELECT COUNT(*) AS c FROM exercises WHERE is_custom = 0;',
            ).getSingle();
            if (countRow.read<int>('c') !=
                ExerciseSeedCatalog.exercises.length) {
              await _ensureSeedIntegrity();
            }
          }
          final weCols = await customSelect(
            'PRAGMA table_info(workout_exercises);',
          ).get();
          final hasResistanceCol = weCols.any(
            (r) => r.read<String>('name') == 'resistance_mode_snapshot',
          );
          if (hasResistanceCol) {
            final missingSnapshots = await customSelect(
              'SELECT 1 FROM workout_exercises WHERE resistance_mode_snapshot IS NULL LIMIT 1;',
            ).get();
            if (missingSnapshots.isNotEmpty) {
              await backfillHistoricalCalculationData();
            }
          }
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

  Future<void> _migrateToV6(Migrator m) async {
    final settingsCols = await customSelect('PRAGMA table_info(user_settings);')
        .get();
    final hasBetweenRest = settingsCols.any(
      (row) => row.read<String>('name') == 'between_exercises_rest_seconds',
    );
    if (!hasBetweenRest) {
      await m.addColumn(userSettings, userSettings.betweenExercisesRestSeconds);
    }
  }

  Future<void> _migrateToV7(Migrator m) async {
    final settingsCols = await customSelect('PRAGMA table_info(user_settings);')
        .get();
    final existingSettings = settingsCols
        .map((row) => row.read<String>('name'))
        .toSet();

    if (!existingSettings.contains('rest_timer_mode')) {
      await m.addColumn(userSettings, userSettings.restTimerMode);
    }
    if (!existingSettings.contains('body_model')) {
      await m.addColumn(userSettings, userSettings.bodyModel);
    }
    if (!existingSettings.contains('rest_completion_notification')) {
      await m.addColumn(userSettings, userSettings.restCompletionNotification);
    }
    if (!existingSettings.contains('vibration_pattern')) {
      await m.addColumn(userSettings, userSettings.vibrationPattern);
    }
    if (!existingSettings.contains('active_split_id')) {
      await m.addColumn(userSettings, userSettings.activeSplitId);
    }
    if (!existingSettings.contains('active_split_folder_id')) {
      await m.addColumn(userSettings, userSettings.activeSplitFolderId);
    }

    final workoutCols = await customSelect('PRAGMA table_info(workouts);').get();
    final hasTargetAt = workoutCols.any(
      (row) => row.read<String>('name') == 'active_timer_target_at_ms',
    );
    if (!hasTargetAt) {
      await m.addColumn(workouts, workouts.activeTimerTargetAtMs);
    }

    final tables = await customSelect(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='workout_splits';",
    ).get();
    if (tables.isEmpty) {
      await m.createTable(workoutSplits);
    }
  }

  Future<void> _migrateToV8(Migrator m) async {
    final profileCols =
        await customSelect('PRAGMA table_info(user_profiles);').get();
    final hasGender = profileCols.any(
      (row) => row.read<String>('name') == 'gender',
    );
    final hasDob = profileCols.any(
      (row) => row.read<String>('name') == 'dob_ms',
    );
    final hasCurrentWeight = profileCols.any(
      (row) => row.read<String>('name') == 'current_weight_grams',
    );
    if (!hasGender) {
      await m.addColumn(userProfiles, userProfiles.gender);
    }
    if (!hasDob) {
      await m.addColumn(userProfiles, userProfiles.dobMs);
    }
    if (!hasCurrentWeight) {
      await m.addColumn(userProfiles, userProfiles.currentWeightGrams);
    }

    // Carry over any previously chosen anatomical body_model into general profile gender.
    final settingsRow =
        await (select(userSettings)
              ..where((t) => t.id.equals(defaultSettingsId)))
            .getSingleOrNull();
    if (settingsRow != null && settingsRow.bodyModel == 'female') {
      await (update(userProfiles)
            ..where((t) => t.id.equals(defaultProfileId)))
          .write(const UserProfilesCompanion(gender: Value('female')));
    }
  }

  Future<void> _migrateToV9(Migrator m) async {
    Future<void> addIfMissing(
      String tableName,
      TableInfo table,
      GeneratedColumn column,
    ) async {
      final tableCheck = await customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = '$tableName';",
      ).get();
      if (tableCheck.isEmpty) return;
      final cols = await customSelect('PRAGMA table_info($tableName);').get();
      final exists = cols.any((r) => r.read<String>('name') == column.name);
      if (!exists) {
        await m.addColumn(table, column);
      }
    }

    await addIfMissing('exercises', exercises, exercises.resistanceMode);
    await addIfMissing('exercises', exercises, exercises.bodyweightFactorBps);
    await addIfMissing('exercises', exercises, exercises.resistanceRatioBps);
    await addIfMissing(
      'exercises',
      exercises,
      exercises.machineBaseWeightGrams,
    );
    await addIfMissing('exercises', exercises, exercises.isUnilateral);
    await addIfMissing('exercises', exercises, exercises.supportsPerHandPair);
    await addIfMissing(
      'exercises',
      exercises,
      exercises.stabilizerMuscleIdsJson,
    );

    await addIfMissing('workouts', workouts, workouts.bodyweightGramsSnapshot);

    await addIfMissing(
      'workout_exercises',
      workoutExercises,
      workoutExercises.resistanceModeSnapshot,
    );
    await addIfMissing(
      'workout_exercises',
      workoutExercises,
      workoutExercises.bodyweightFactorBpsSnapshot,
    );
    await addIfMissing(
      'workout_exercises',
      workoutExercises,
      workoutExercises.resistanceRatioBpsSnapshot,
    );
    await addIfMissing(
      'workout_exercises',
      workoutExercises,
      workoutExercises.machineBaseWeightGramsSnapshot,
    );
    await addIfMissing(
      'workout_exercises',
      workoutExercises,
      workoutExercises.isUnilateralSnapshot,
    );
    await addIfMissing(
      'workout_exercises',
      workoutExercises,
      workoutExercises.loadInputMode,
    );

    await addIfMissing(
      'workout_sets',
      workoutSets,
      workoutSets.assistanceGrams,
    );
    await addIfMissing(
      'workout_sets',
      workoutSets,
      workoutSets.manualEffectiveLoadGrams,
    );

    await backfillHistoricalCalculationData();
  }

  Future<void> _migrateToV10(Migrator m) async {
    Future<void> createTableIfMissing(String name, TableInfo table) async {
      final check = await customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = '$name';",
      ).get();
      if (check.isEmpty) {
        await m.createTable(table);
      }
    }

    await createTableIfMissing('nutrition_targets', nutritionTargets);
    await createTableIfMissing('custom_foods', customFoods);
    await createTableIfMissing('food_entries', foodEntries);

    final ntCheck = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'nutrition_targets';",
    ).get();
    if (ntCheck.isNotEmpty) {
      await into(nutritionTargets).insert(
        NutritionTargetsCompanion.insert(
          id: defaultNutritionTargetsId,
          updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }

    await backfillHistoricalCalculationData();
  }

  Future<void> _migrateToV11(Migrator m) async {
    Future<void> createTableIfMissing(String name, TableInfo table) async {
      final check = await customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = '$name';",
      ).get();
      if (check.isEmpty) {
        await m.createTable(table);
      }
    }

    await createTableIfMissing('auth_sessions', authSessions);
    await createTableIfMissing('sync_queue', syncQueue);
    await createTableIfMissing('sync_metadata', syncMetadata);

    final smCheck = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sync_metadata';",
    ).get();
    if (smCheck.isNotEmpty) {
      await into(syncMetadata).insert(
        SyncMetadataCompanion.insert(
          id: globalSyncMetadataId,
          updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }
  }

  /// Loads ordered weight measurements and profile bodyweight once for batch fallback resolution.
  Future<({List<BodyMeasurement> measurementsAsc, int? profileBwGrams})>
  loadBodyweightFallbackContext() async {
    final bmTable = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'body_measurements';",
    ).get();
    final measurements = bmTable.isEmpty
        ? const <BodyMeasurement>[]
        : await (select(bodyMeasurements)
                ..where(
                  (t) =>
                      t.bodyWeightGrams.isNotNull() &
                      t.bodyWeightGrams.isBiggerThanValue(0),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.measuredAtMs)]))
              .get();

    final upTable = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'user_profiles';",
    ).get();
    int? profileBw;
    if (upTable.isNotEmpty) {
      final profileRow = await (select(
        userProfiles,
      )..where((t) => t.id.equals(defaultProfileId))).getSingleOrNull();
      if (profileRow?.currentWeightGrams != null &&
          profileRow!.currentWeightGrams! > 0) {
        profileBw = profileRow.currentWeightGrams;
      }
    }
    return (measurementsAsc: measurements, profileBwGrams: profileBw);
  }

  /// Resolves bodyweight for a workout without EVER overwriting an existing non-null snapshot.
  static int? resolveBodyweightForTimestamp({
    required int? snapshotGrams,
    required int startedAtMs,
    required List<BodyMeasurement> measurementsAsc,
    required int? profileBwGrams,
  }) {
    if (snapshotGrams != null && snapshotGrams > 0) return snapshotGrams;
    int? preWorkoutBw;
    for (final m in measurementsAsc) {
      if (m.measuredAtMs <= startedAtMs) {
        preWorkoutBw = m.bodyWeightGrams;
      } else {
        break;
      }
    }
    if (preWorkoutBw != null && preWorkoutBw > 0) return preWorkoutBw;
    if (profileBwGrams != null && profileBwGrams > 0) return profileBwGrams;
    return null;
  }

  /// Resolves a single workout's effective bodyweight on demand without mutating existing snapshots.
  Future<int?> resolveEffectiveWorkoutBodyweight({
    required int? snapshotGrams,
    required int startedAtMs,
  }) async {
    if (snapshotGrams != null && snapshotGrams > 0) return snapshotGrams;
    final ctx = await loadBodyweightFallbackContext();
    return resolveBodyweightForTimestamp(
      snapshotGrams: snapshotGrams,
      startedAtMs: startedAtMs,
      measurementsAsc: ctx.measurementsAsc,
      profileBwGrams: ctx.profileBwGrams,
    );
  }

  /// Idempotently backfills calculation metadata onto built-in exercises and
  /// historical pre-v9 workout records without overwriting any existing user
  /// snapshots or changing historical dates/set inputs.
  Future<int> backfillHistoricalCalculationData() async {
    await _backfillBuiltInCalculationMetadata();

    final weCols = await customSelect(
      'PRAGMA table_info(workout_exercises);',
    ).get();
    final hasWeSnapshotCol = weCols.any(
      (r) => r.read<String>('name') == 'resistance_mode_snapshot',
    );
    if (!hasWeSnapshotCol) return 0;

    var updatedCount = 0;
    await transaction(() async {
      final exRows = await select(exercises).get();
      final exById = {for (final e in exRows) e.id: e};

      final missingWeRows = await customSelect(
        'SELECT id, exercise_id, exercise_name_snapshot, equipment_snapshot, exercise_type_snapshot, primary_muscle_id_snapshot FROM workout_exercises WHERE resistance_mode_snapshot IS NULL;',
      ).get();

      for (final row in missingWeRows) {
        final weId = row.read<String>('id');
        final exId = row.read<String>('exercise_id');
        final meta = exById[exId];
        final profile = ExerciseCalculationEngine.resolveProfile(
          exerciseId: exId,
          exerciseName: meta?.name ?? row.read<String>('exercise_name_snapshot'),
          equipment: EquipmentType.fromDb(
            meta?.equipment ?? row.read<String>('equipment_snapshot'),
          ),
          exerciseType: ExerciseType.fromDb(
            meta?.exerciseType ?? row.read<String>('exercise_type_snapshot'),
          ),
          primaryMuscleId:
              meta?.primaryMuscleId ??
              row.read<String>('primary_muscle_id_snapshot'),
          resistanceModeOverride:
              meta?.resistanceMode != null
                  ? ResistanceCalculationMode.fromDbOrNull(meta!.resistanceMode)
                  : null,
          bodyweightFactorOverride: meta?.bodyweightFactorBps != null
              ? meta!.bodyweightFactorBps! / 10000.0
              : null,
          resistanceRatioOverride: meta?.resistanceRatioBps != null
              ? meta!.resistanceRatioBps! / 10000.0
              : null,
          machineBaseWeightGramsOverride: meta?.machineBaseWeightGrams,
          isUnilateralOverride: meta?.isUnilateral,
          supportsPerHandPairInputOverride: meta?.supportsPerHandPair,
        );

        await (update(workoutExercises)..where((t) => t.id.equals(weId))).write(
          WorkoutExercisesCompanion(
            resistanceModeSnapshot: Value(profile.resistanceMode.dbValue),
            bodyweightFactorBpsSnapshot: Value(
              profile.bodyweightFactor != null
                  ? (profile.bodyweightFactor! * 10000).round()
                  : null,
            ),
            resistanceRatioBpsSnapshot: Value(
              profile.resistanceRatio != null
                  ? (profile.resistanceRatio! * 10000).round()
                  : null,
            ),
            machineBaseWeightGramsSnapshot: Value(
              profile.machineBaseWeightGrams,
            ),
            isUnilateralSnapshot: Value(profile.isUnilateral),
          ),
        );
        updatedCount++;
      }

      // Safely reconstruct null bodyweight_grams_snapshot for legacy workouts
      // strictly from pre-workout body measurements first, falling back to profile weight
      // ONLY if no dated body measurement existed on or before the workout.
      final missingBwWorkouts = await customSelect(
        'SELECT id, started_at_ms FROM workouts WHERE bodyweight_grams_snapshot IS NULL;',
      ).get();
      if (missingBwWorkouts.isNotEmpty) {
        final ctx = await loadBodyweightFallbackContext();
        for (final wRow in missingBwWorkouts) {
          final wId = wRow.read<String>('id');
          final startedAtMs = wRow.read<int>('started_at_ms');
          final historicalBw = resolveBodyweightForTimestamp(
            snapshotGrams: null,
            startedAtMs: startedAtMs,
            measurementsAsc: ctx.measurementsAsc,
            profileBwGrams: ctx.profileBwGrams,
          );
          if (historicalBw != null && historicalBw > 0) {
            await (update(workouts)..where((t) => t.id.equals(wId))).write(
              WorkoutsCompanion(bodyweightGramsSnapshot: Value(historicalBw)),
            );
            updatedCount++;
          }
        }
      }
    });

    return updatedCount;
  }

  Future<void> _backfillBuiltInCalculationMetadata() async {
    final tableCheck = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'exercises';",
    ).get();
    if (tableCheck.isEmpty) return;

    await transaction(() async {
      for (final ex in ExerciseSeedCatalog.exercises) {
        final profile = ExerciseCalculationEngine.resolveProfile(
          exerciseId: ex.id,
          exerciseName: ex.name,
          equipment: ex.equipment,
          exerciseType: ex.exerciseType,
          primaryMuscleId: ex.primaryMuscleId,
          secondaryMuscleIds: ex.secondaryMuscleIds,
        );
        await (update(exercises)
              ..where((t) => t.id.equals(ex.id) & t.isCustom.equals(false)))
            .write(
              ExercisesCompanion(
                resistanceMode: Value(profile.resistanceMode.dbValue),
                bodyweightFactorBps: Value(
                  profile.bodyweightFactor != null
                      ? (profile.bodyweightFactor! * 10000).round()
                      : null,
                ),
                isUnilateral: Value(profile.isUnilateral),
                supportsPerHandPair: Value(profile.supportsPerHandPairInput),
                stabilizerMuscleIdsJson: Value(
                  jsonEncode(profile.stabilizerMuscleIds),
                ),
              ),
            );
        for (final stabId in profile.stabilizerMuscleIds) {
          await into(exerciseMuscles).insert(
            ExerciseMusclesCompanion.insert(
              exerciseId: ex.id,
              muscleGroupId: stabId,
              role: const Value('stabilizer'),
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }
    });
  }

  /// Idempotent seeding for muscle groups, curated built-in exercises, tags, and defaults.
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
          ExerciseSeedCatalog.exercises.map((ex) {
            final profile = ExerciseCalculationEngine.resolveProfile(
              exerciseId: ex.id,
              exerciseName: ex.name,
              equipment: ex.equipment,
              exerciseType: ex.exerciseType,
              primaryMuscleId: ex.primaryMuscleId,
              secondaryMuscleIds: ex.secondaryMuscleIds,
            );
            return ExercisesCompanion.insert(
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
              resistanceMode: Value(profile.resistanceMode.dbValue),
              bodyweightFactorBps: Value(
                profile.bodyweightFactor != null
                    ? (profile.bodyweightFactor! * 10000).round()
                    : null,
              ),
              isUnilateral: Value(profile.isUnilateral),
              supportsPerHandPair: Value(profile.supportsPerHandPairInput),
              stabilizerMuscleIdsJson: Value(
                jsonEncode(profile.stabilizerMuscleIds),
              ),
            );
          }),
          mode: InsertMode.insertOrIgnore,
        );

        final muscleLinks = <ExerciseMusclesCompanion>[];
        final mediaRows = <ExerciseMediaCompanion>[];
        for (final ex in ExerciseSeedCatalog.exercises) {
          final profile = ExerciseCalculationEngine.resolveProfile(
            exerciseId: ex.id,
            exerciseName: ex.name,
            equipment: ex.equipment,
            exerciseType: ex.exerciseType,
            primaryMuscleId: ex.primaryMuscleId,
            secondaryMuscleIds: ex.secondaryMuscleIds,
          );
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
          for (final stabId in profile.stabilizerMuscleIds) {
            muscleLinks.add(
              ExerciseMusclesCompanion.insert(
                exerciseId: ex.id,
                muscleGroupId: stabId,
                role: const Value('stabilizer'),
              ),
            );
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

      await into(nutritionTargets).insert(
        NutritionTargetsCompanion.insert(
          id: defaultNutritionTargetsId,
          updatedAtMs: now,
        ),
        mode: InsertMode.insertOrIgnore,
      );

      await into(syncMetadata).insert(
        SyncMetadataCompanion.insert(
          id: globalSyncMetadataId,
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

    final curatedIds = ExerciseSeedCatalog.exercises.map((e) => e.id).toSet();
    final existingBuiltInRows = await customSelect(
      'SELECT id FROM exercises WHERE is_custom = 0;',
    ).get();
    final existingBuiltInIds = existingBuiltInRows
        .map((r) => r.read<String>('id'))
        .toSet();

    if (curatedIds.difference(existingBuiltInIds).isNotEmpty) {
      await seedInitialData();
    }

    final obsoleteIds = existingBuiltInIds.difference(curatedIds).toList();
    if (obsoleteIds.isNotEmpty) {
      await transaction(() async {
        for (final id in obsoleteIds) {
          final inUseRow = await customSelect(
            '''
            SELECT (
              (SELECT COUNT(*) FROM workout_exercises WHERE exercise_id = ?) +
              (SELECT COUNT(*) FROM routine_exercises WHERE exercise_id = ?) +
              (SELECT COUNT(*) FROM personal_records WHERE exercise_id = ?)
            ) AS refs;
            ''',
            variables: [
              Variable.withString(id),
              Variable.withString(id),
              Variable.withString(id),
            ],
          ).getSingle();
          if (inUseRow.read<int>('refs') == 0) {
            await customStatement(
              'DELETE FROM exercise_muscles WHERE exercise_id = ?;',
              [id],
            );
            await customStatement(
              'DELETE FROM exercise_media WHERE exercise_id = ?;',
              [id],
            );
            await customStatement(
              'DELETE FROM exercise_notes WHERE exercise_id = ?;',
              [id],
            );
            await customStatement('DELETE FROM exercises WHERE id = ?;', [id]);
          }
        }
      });
    }
  }
}
