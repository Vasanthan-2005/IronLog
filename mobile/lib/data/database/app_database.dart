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
    WorkoutPhaseActivities,
    ActivityLogs,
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
  int get schemaVersion => 17;

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(
      name: 'ironlog_db',
      native: DriftNativeOptions(
        shareAcrossIsolates: false,
        // The background upload has a connection of its own: wait for it, do not fail.
        setup: (db) => db.execute('PRAGMA busy_timeout = 5000;'),
      ),
    );
  }

  int? _dataVersion;

  /// The background job writes with a connection of its own, which the screens do not notice.
  /// Call this on the return to the app: it lets them read again if there was such a change.
  Future<void> noticeOtherWrites() async {
    final version = (await customSelect('PRAGMA data_version;').getSingle()).read<int>('data_version');
    if (_dataVersion != null && version != _dataVersion) markTablesUpdated(allTables);
    _dataVersion = version;
  }

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await _ensureV12Schema();
        await _ensureV13Schema();
        await _ensureV14Schema();
        await _ensureV15Schema(m);
        await _ensureV16Schema(m);
        await seedInitialData();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        // Before everything else: the steps below may read workouts.
        if (from < 17) await _ensureV17Schema(m);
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
        if (from < 12) {
          await _ensureV12Schema();
        }
        if (from < 13) {
          await _ensureV13Schema();
        }
        if (from < 14) {
          await _ensureV14Schema();
        }
        if (from < 15) {
          await _ensureV15Schema(m);
        }
        if (from < 16) {
          await _ensureV16Schema(m);
        }
        if (from == 15) {
          // The next sync reads everything once: what version 15 had no place for,
          // logged on a phone with this version, comes in then.
          await customStatement('UPDATE sync_metadata SET pull_cursor_ms = 0;');
        }
      },
      beforeOpen: (OpeningDetails details) async {
        await customStatement('PRAGMA foreign_keys = ON;');
        await customStatement('PRAGMA journal_mode = WAL;');
        await customStatement('PRAGMA synchronous = NORMAL;');
        await customStatement('PRAGMA temp_store = MEMORY;');
        await _ensureV12Schema();
        await _ensureV13Schema();
        await _ensureV14Schema();
        await _ensureV15Schema(createMigrator());
        await _ensureV16Schema(createMigrator());
        await _ensureV17Schema(createMigrator());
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

    // Carry over any previously chosen anatomical body_model into general profile gender
    // using raw SQL so future columns never break historical v6/v7 -> current upgrades.
    final row = await customSelect(
      'SELECT body_model FROM user_settings WHERE id = ? LIMIT 1;',
      variables: [Variable.withString(defaultSettingsId)],
    ).getSingleOrNull();
    if (row != null && row.data['body_model'] == 'female') {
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

  Future<void> _ensureV12Schema() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS deleted_tombstones (
        id TEXT PRIMARY KEY NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        user_id TEXT NOT NULL DEFAULT '',
        deleted_at_ms INTEGER NOT NULL
      );
    ''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_deleted_tombstones_type_id '
      'ON deleted_tombstones (entity_type, entity_id);',
    );
    await customStatement('''
      CREATE TABLE IF NOT EXISTS local_user_vaults (
        user_id TEXT PRIMARY KEY NOT NULL,
        email TEXT NOT NULL DEFAULT '',
        display_name TEXT NOT NULL DEFAULT '',
        snapshot_json TEXT NOT NULL,
        sync_queue_json TEXT NOT NULL DEFAULT '[]',
        deleted_tombstones_json TEXT NOT NULL DEFAULT '[]',
        updated_at_ms INTEGER NOT NULL
      );
    ''');
    final syncMetaCheck = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sync_metadata';",
    ).get();
    if (syncMetaCheck.isNotEmpty) {
      final cols = await customSelect('PRAGMA table_info(sync_metadata);').get();
      final hasLastActive = cols.any(
        (r) => r.read<String>('name') == 'last_active_user_id',
      );
      if (!hasLastActive) {
        await customStatement(
          'ALTER TABLE sync_metadata ADD COLUMN last_active_user_id TEXT;',
        );
      }
    }
  }

  Future<void> _ensureV13Schema() async {
    final wCheck = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'workouts';",
    ).get();
    if (wCheck.isEmpty) return;
    final cols = await customSelect('PRAGMA table_info(workouts);').get();
    final names = cols.map((r) => r.read<String>('name')).toSet();
    if (!names.contains('warmup_minutes')) {
      await customStatement(
        'ALTER TABLE workouts ADD COLUMN warmup_minutes INTEGER NOT NULL DEFAULT 0;',
      );
    }
    if (!names.contains('cooldown_minutes')) {
      await customStatement(
        'ALTER TABLE workouts ADD COLUMN cooldown_minutes INTEGER NOT NULL DEFAULT 0;',
      );
    }
  }

  Future<void> _ensureV14Schema() async {
    final sCheck = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'user_settings';",
    ).get();
    if (sCheck.isEmpty) return;
    final cols = await customSelect('PRAGMA table_info(user_settings);').get();
    final names = cols.map((r) => r.read<String>('name')).toSet();
    if (!names.contains('pr_sound_key')) {
      await customStatement(
        "ALTER TABLE user_settings ADD COLUMN pr_sound_key TEXT NOT NULL DEFAULT 'champion';",
      );
    }
    if (!names.contains('pr_sound_enabled')) {
      await customStatement(
        'ALTER TABLE user_settings ADD COLUMN pr_sound_enabled INTEGER NOT NULL DEFAULT 1;',
      );
    }
    if (!names.contains('pr_sound_volume')) {
      await customStatement(
        'ALTER TABLE user_settings ADD COLUMN pr_sound_volume INTEGER NOT NULL DEFAULT 85;',
      );
    }
  }

  /// Warm-up/cool-down activities, cardio & sports logs, and the bookkeeping that
  /// lets sync prove what the cloud has. Only adds: no existing row is changed.
  Future<void> _ensureV15Schema(Migrator m) async {
    Future<bool> hasTable(String name) async => (await customSelect(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?;",
      variables: [Variable.withString(name)],
    ).get()).isNotEmpty;

    // What the cloud confirmed it holds, per record.
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sync_shadow (
        id TEXT PRIMARY KEY NOT NULL,
        content TEXT NOT NULL,
        updated_at_ms INTEGER NOT NULL
      );
    ''');
    if (await hasTable('sync_metadata')) {
      final cols = (await customSelect('PRAGMA table_info(sync_metadata);').get())
          .map((r) => r.read<String>('name'))
          .toSet();
      for (final col in const ['pull_cursor_ms', 'last_pull_at_ms', 'restore_pending']) {
        if (!cols.contains(col)) {
          await customStatement(
            'ALTER TABLE sync_metadata ADD COLUMN $col INTEGER NOT NULL DEFAULT 0;',
          );
        }
      }
    }
    if (!await hasTable('activity_logs')) {
      await m.createTable(activityLogs);
      await m.createIndex(idxActivityLogsStarted);
    }
    if (!await hasTable('workouts')) return;
    if (!await hasTable('workout_phase_activities')) {
      await m.createTable(workoutPhaseActivities);
      await m.createIndex(idxWorkoutPhaseActivitiesWorkout);
      await convertLegacyPhaseMinutes();
    }
  }

  /// More details for cardio and sports. Only adds empty columns: no row is changed.
  Future<void> _ensureV16Schema(Migrator m) async {
    final existing = (await customSelect('PRAGMA table_info(activity_logs);').get())
        .map((r) => r.read<String>('name'))
        .toSet();
    for (final column in [
      activityLogs.dateOnly,
      activityLogs.elevationGainMm,
      activityLogs.poolLengthMm,
      activityLogs.laps,
      activityLogs.cadencePerMinute,
      activityLogs.maxHeartRateBpm,
    ]) {
      if (!existing.contains(column.name)) await m.addColumn(activityLogs, column);
    }
  }

  /// Schema v17: when something was last logged in a workout.
  Future<void> _ensureV17Schema(Migrator m) async {
    final existing = (await customSelect('PRAGMA table_info(workouts);').get()).map((r) => r.read<String>('name')).toSet();
    if (existing.isEmpty || existing.contains(workouts.lastEntryAtMs.name)) return;
    await m.addColumn(workouts, workouts.lastEntryAtMs);
  }

  /// Older versions stored one number of minutes per phase. Each becomes a single
  /// activity with a fixed id, so every device creates the same one.
  Future<void> convertLegacyPhaseMinutes() async {
    for (final (phase, name) in const [('warmup', 'Warm-up'), ('cooldown', 'Cool-down')]) {
      await customUpdate(
        '''
        INSERT OR IGNORE INTO workout_phase_activities
          (id, workout_id, phase, name, duration_seconds, notes, sort_order, created_at_ms, updated_at_ms)
        SELECT w.id || '-$phase', w.id, '$phase', '$name', w.${phase}_minutes * 60, '', 0, w.created_at_ms, w.updated_at_ms
        FROM workouts w
        WHERE w.${phase}_minutes > 0
          AND NOT EXISTS (SELECT 1 FROM workout_phase_activities a WHERE a.workout_id = w.id AND a.phase = '$phase');
        ''',
        updates: {workoutPhaseActivities},
      );
    }
  }

  Future<({int cursorMs, int lastPullAtMs, bool restorePending})> getPullState() async {
    final row = await customSelect(
      'SELECT pull_cursor_ms, last_pull_at_ms, restore_pending FROM sync_metadata WHERE id = ?;',
      variables: [Variable.withString(globalSyncMetadataId)],
    ).getSingleOrNull();
    return (
      cursorMs: row?.read<int>('pull_cursor_ms') ?? 0,
      lastPullAtMs: row?.read<int>('last_pull_at_ms') ?? 0,
      restorePending: (row?.read<int>('restore_pending') ?? 0) == 1,
    );
  }

  Future<void> setPullState({int? cursorMs, int? lastPullAtMs, bool? restorePending}) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await into(syncMetadata).insert(
      SyncMetadataCompanion.insert(id: globalSyncMetadataId, updatedAtMs: now),
      mode: InsertMode.insertOrIgnore,
    );
    await customUpdate(
      '''
      UPDATE sync_metadata SET pull_cursor_ms = COALESCE(?, pull_cursor_ms),
        last_pull_at_ms = COALESCE(?, last_pull_at_ms),
        restore_pending = COALESCE(?, restore_pending) WHERE id = ?;
      ''',
      variables: [
        Variable<int>(cursorMs),
        Variable<int>(lastPullAtMs),
        Variable<int>(restorePending == null ? null : (restorePending ? 1 : 0)),
        Variable.withString(globalSyncMetadataId),
      ],
      updates: {syncMetadata},
    );
  }

  Future<String?> getLastActiveUserId() async {
    await _ensureV12Schema();
    final rows = await customSelect(
      'SELECT last_active_user_id FROM sync_metadata WHERE id = ? LIMIT 1;',
      variables: [Variable.withString(globalSyncMetadataId)],
    ).get();
    if (rows.isEmpty) return null;
    final val = rows.first.data['last_active_user_id'];
    if (val is String && val.trim().isNotEmpty) return val.trim();
    return null;
  }

  Future<void> setLastActiveUserId(String? userId) async {
    await _ensureV12Schema();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await into(syncMetadata).insert(
      SyncMetadataCompanion.insert(
        id: globalSyncMetadataId,
        updatedAtMs: now,
      ),
      mode: InsertMode.insertOrIgnore,
    );
    await customStatement(
      'UPDATE sync_metadata SET last_active_user_id = ?, updated_at_ms = ? WHERE id = ?;',
      [userId, now, globalSyncMetadataId],
    );
  }

  Future<void> recordDeletedTombstone({
    required String entityType,
    required String entityId,
    String userId = '',
    int? deletedAtMs,
  }) async {
    await _ensureV12Schema();
    final id = '$entityType::$entityId';
    final ts = deletedAtMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    await customStatement(
      '''
      INSERT OR REPLACE INTO deleted_tombstones (
        id, entity_type, entity_id, user_id, deleted_at_ms
      ) VALUES (?, ?, ?, ?, ?);
      ''',
      [id, entityType, entityId, userId, ts],
    );
  }

  Future<Map<String, int>> deletedTombstoneTimes() async => {
    for (final r in await customSelect('SELECT id, deleted_at_ms FROM deleted_tombstones;').get())
      r.read<String>('id'): r.read<int>('deleted_at_ms'),
  };

  Future<bool> hasUnclaimedLocalData() async {
    final row = await customSelect(
      '''
      SELECT (
        (SELECT COUNT(*) FROM workouts) +
        (SELECT COUNT(*) FROM food_entries) +
        (SELECT COUNT(*) FROM body_measurements) +
        (SELECT COUNT(*) FROM activity_logs) +
        (SELECT COUNT(*) FROM routines) +
        (SELECT COUNT(*) FROM exercises WHERE is_custom = 1)
      ) AS cnt;
      ''',
    ).getSingle();
    return row.read<int>('cnt') > 0;
  }

  static const List<String> _vaultInsertOrder = [
    'user_profiles',
    'user_settings',
    'nutrition_targets',
    'exercises',
    'exercise_muscles',
    'exercise_media',
    'exercise_notes',
    'routine_folders',
    'routines',
    'routine_exercises',
    'routine_sets',
    'workout_splits',
    'workouts',
    'workout_exercises',
    'workout_sets',
    'workout_phase_activities',
    'personal_records',
    'workout_tag_links',
    'workout_events',
    'activity_logs',
    'body_measurements',
    'progress_photos',
    'food_entries',
    'custom_foods',
    'sync_shadow',
  ];

  static const List<String> _vaultDeleteOrder = [
    'activity_logs',
    'workout_phase_activities',
    'workout_sets',
    'personal_records',
    'workout_tag_links',
    'workout_events',
    'workout_exercises',
    'workouts',
    'routine_sets',
    'routine_exercises',
    'routines',
    'workout_splits',
    'routine_folders',
    'progress_photos',
    'body_measurements',
    'food_entries',
    'custom_foods',
    'exercise_notes',
    'exercise_muscles',
    'exercise_media',
    'exercises',
    'sync_queue',
    'deleted_tombstones',
    'sync_shadow',
    'backup_metadata',
  ];

  /// What a user can change on a built-in exercise.
  static const List<String> _builtInMarks = [
    'is_favorite',
    'archived_at_ms',
    'resistance_ratio_bps',
    'machine_base_weight_grams',
  ];
  static const String builtInMarkedWhere =
      'is_custom = 0 AND (is_favorite = 1 OR archived_at_ms IS NOT NULL '
      'OR resistance_ratio_bps IS NOT NULL OR machine_base_weight_grams IS NOT NULL)';

  Future<void> resetBuiltInMarks() => customStatement(
    'UPDATE exercises SET is_favorite = 0, archived_at_ms = NULL, '
    'resistance_ratio_bps = NULL, machine_base_weight_grams = NULL WHERE $builtInMarkedWhere;',
  );

  Future<void> deleteUserVault(String userId) => customStatement(
    'DELETE FROM local_user_vaults WHERE user_id = ?;',
    [userId],
  );

  Future<void> saveUserVaultSnapshot({
    required String userId,
    String email = '',
    String displayName = '',
  }) async {
    if (userId.trim().isEmpty) return;
    await _ensureV12Schema();
    final tablesData = <String, List<Map<String, dynamic>>>{};

    for (final table in _vaultInsertOrder) {
      String sql = 'SELECT * FROM $table;';
      if (table == 'exercises') {
        sql = 'SELECT * FROM exercises WHERE is_custom = 1;';
      } else if (table == 'exercise_muscles' || table == 'exercise_media') {
        sql =
            'SELECT * FROM $table WHERE exercise_id IN (SELECT id FROM exercises WHERE is_custom = 1);';
      }
      final rows = await customSelect(sql).get();
      tablesData[table] = rows.map((r) => Map<String, dynamic>.from(r.data)).toList();
    }

    tablesData['built_in_marks'] = (await customSelect(
      'SELECT id, ${_builtInMarks.join(', ')} FROM exercises WHERE $builtInMarkedWhere;',
    ).get()).map((r) => Map<String, dynamic>.from(r.data)).toList();

    final queueRows = await customSelect('SELECT * FROM sync_queue;').get();
    final tombstoneRows =
        await customSelect('SELECT * FROM deleted_tombstones;').get();

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await customStatement(
      '''
      INSERT OR REPLACE INTO local_user_vaults (
        user_id, email, display_name, snapshot_json, sync_queue_json,
        deleted_tombstones_json, updated_at_ms
      ) VALUES (?, ?, ?, ?, ?, ?, ?);
      ''',
      [
        userId,
        email,
        displayName,
        jsonEncode(tablesData),
        jsonEncode(queueRows.map((r) => r.data).toList()),
        jsonEncode(tombstoneRows.map((r) => r.data).toList()),
        now,
      ],
    );
  }

  /// Removes everything that belongs to the current user from this phone. The
  /// record of what the cloud holds goes in the same transaction, so an emptied
  /// phone can never be mistaken for a user who deleted their data.
  Future<void> clearActiveUserDataTables() async {
    await _ensureV12Schema();
    await transaction(() async {
      final serverUrl = (await customSelect(
        'SELECT nutrition_api_base_url AS u FROM nutrition_targets LIMIT 1;',
      ).getSingleOrNull())?.readNullable<String>('u');
      await resetBuiltInMarks();
      await setPullState(cursorMs: 0, lastPullAtMs: 0, restorePending: false);
      await customStatement(
        'UPDATE sync_metadata SET last_sync_attempt_ms = NULL, last_successful_sync_ms = NULL, last_sync_error = NULL;',
      );
      for (final table in _vaultDeleteOrder) {
        if (table == 'exercises') {
          await customStatement('DELETE FROM exercises WHERE is_custom = 1;');
        } else if (table == 'exercise_muscles' || table == 'exercise_media') {
          await customStatement(
            'DELETE FROM $table WHERE exercise_id IN (SELECT id FROM exercises WHERE is_custom = 1);',
          );
        } else {
          await customStatement('DELETE FROM $table;');
        }
      }
      await customStatement('DELETE FROM user_profiles;');
      await customStatement('DELETE FROM user_settings;');
      await customStatement('DELETE FROM nutrition_targets;');

      await _insertDefaultUserRows(serverUrl: serverUrl);
    });
    markTablesUpdated(allTables);
  }

  /// Placeholders until the user (or their cloud copy) says otherwise. Version 0
  /// means "never chosen": such a row is not uploaded and any cloud value wins.
  Future<void> _insertDefaultUserRows({String? serverUrl}) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await into(userSettings).insert(
      UserSettingsCompanion.insert(id: defaultSettingsId, updatedAtMs: 0),
      mode: InsertMode.insertOrIgnore,
    );
    await into(userProfiles).insert(
      UserProfilesCompanion.insert(
        id: defaultProfileId,
        displayName: 'Athlete',
        createdAtMs: now,
        updatedAtMs: 0,
      ),
      mode: InsertMode.insertOrIgnore,
    );
    await into(nutritionTargets).insert(
      NutritionTargetsCompanion.insert(
        id: defaultNutritionTargetsId,
        nutritionApiBaseUrl: Value(serverUrl),
        updatedAtMs: 0,
      ),
      mode: InsertMode.insertOrIgnore,
    );
  }

  Future<bool> restoreUserVaultIfPresent(String userId) async {
    if (userId.trim().isEmpty) return false;
    await _ensureV12Schema();
    final rows = await customSelect(
      'SELECT * FROM local_user_vaults WHERE user_id = ? LIMIT 1;',
      variables: [Variable.withString(userId)],
    ).get();
    if (rows.isEmpty) return false;

    final vault = rows.first.data;
    final snapshotRaw = vault['snapshot_json'] as String? ?? '{}';
    final queueRaw = vault['sync_queue_json'] as String? ?? '[]';
    final tombRaw = vault['deleted_tombstones_json'] as String? ?? '[]';

    final decodedTables = jsonDecode(snapshotRaw);
    if (decodedTables is! Map) return false;

    var skipped = false;
    await clearActiveUserDataTables();
    await transaction(() async {
      Future<void> insertRows(String table, List<dynamic> list) async {
        if (list.isEmpty) return;
        final colInfo = await customSelect('PRAGMA table_info($table);').get();
        final validCols = colInfo.map((r) => r.read<String>('name')).toSet();
        for (final item in list) {
          if (item is! Map) continue;
          final entries = <MapEntry<String, Object?>>[];
          for (final e in item.entries) {
            final k = '${e.key}';
            if (validCols.contains(k)) {
              entries.add(MapEntry(k, e.value));
            }
          }
          if (entries.isEmpty) continue;
          final cols = entries.map((e) => e.key).join(', ');
          final placeholders = List.filled(entries.length, '?').join(', ');
          final sql = 'INSERT OR REPLACE INTO $table ($cols) VALUES ($placeholders);';
          try {
            await customStatement(sql, entries.map((e) => e.value).toList());
          } catch (_) {
            // Skip orphaned child/optional FK rows cleanly rather than failing vault restore,
            // but then keep the locked copy: it still holds something this phone does not.
            skipped = true;
          }
        }
      }

      for (final table in _vaultInsertOrder) {
        final rawList = decodedTables[table];
        if (rawList is List) {
          await insertRows(table, rawList);
        }
      }

      for (final row in decodedTables['built_in_marks'] as List? ?? const []) {
        if (row is! Map) continue;
        await customStatement(
          'UPDATE exercises SET ${_builtInMarks.map((c) => '$c = ?').join(', ')} WHERE id = ? AND is_custom = 0;',
          [for (final c in _builtInMarks) row[c], row['id']],
        );
      }

      final qDecoded = jsonDecode(queueRaw);
      if (qDecoded is List) {
        await insertRows('sync_queue', qDecoded);
      }
      final tDecoded = jsonDecode(tombRaw);
      if (tDecoded is List) {
        await insertRows('deleted_tombstones', tDecoded);
      }
      // Restored: the locked copy has served its purpose and must not outlive it.
      if (!skipped) await deleteUserVault(userId);
    });
    markTablesUpdated(allTables);
    return true;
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

        // Corrected texts reach existing installs too; user data is not in here.
        for (final ex in ExerciseSeedCatalog.exercises) {
          b.update(
            exercises,
            ExercisesCompanion(description: Value(ex.description), instructions: Value(ex.instructions)),
            where: (t) => t.id.equals(ex.id) & t.isCustom.equals(false),
          );
        }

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

      await _insertDefaultUserRows();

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
