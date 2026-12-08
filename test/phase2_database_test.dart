import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:path/path.dart' as p;

void main() {
  group('Phase 2 Database & Repository Integrity', () {
    test('creates all 21 tables and seeds curated popular exercises across 12 groups', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      // Force initialization.
      final muscles = await db.select(db.muscleGroups).get();
      expect(muscles.length, 12);

      final exercises = await db.select(db.exercises).get();
      expect(exercises.length, greaterThanOrEqualTo(90));
      expect(exercises.length, ExerciseSeedCatalog.exercises.length);
      final names = exercises.map((e) => e.name).toSet();
      expect(
        names,
        containsAll([
          'Dumbbell Row',
          'Bent Over Row (Dumbbell)',
          'Shrug (Dumbbell)',
          'Floor Press (Dumbbell)',
          'Upright Row (Dumbbell)',
          'Triceps Pushdown',
          'Bicep Curl (Dumbbell)',
          'Lateral Raise (Dumbbell)',
          'Chin Up',
          'Warm Up',
          'Walking',
          'Jogging',
          'Jumping Jacks',
        ]),
      );

      final tableRows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",
          )
          .get();
      final tableNames = tableRows.map((r) => r.read<String>('name')).toSet();

      expect(
        tableNames.length,
        greaterThanOrEqualTo(21),
        reason: 'All 21 Drift tables must be created in SQLite.',
      );
      expect(
        tableNames,
        containsAll([
          'user_profiles',
          'user_settings',
          'muscle_groups',
          'exercises',
          'exercise_muscles',
          'exercise_media',
          'exercise_notes',
          'routine_folders',
          'routines',
          'routine_exercises',
          'routine_sets',
          'workouts',
          'workout_exercises',
          'workout_sets',
          'personal_records',
          'body_measurements',
          'progress_photos',
          'workout_tags',
          'workout_tag_links',
          'workout_events',
          'backup_metadata',
        ]),
      );
    });

    test(
      'enforces foreign keys and rolls back failed transactions cleanly',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await db.select(db.muscleGroups).get();

        // Foreign key violation must throw.
        await expectLater(
          () => db
              .into(db.exercises)
              .insert(
                ExercisesCompanion.insert(
                  id: 'bad-fk-ex',
                  name: 'Broken Exercise',
                  equipment: EquipmentType.barbell.dbValue,
                  primaryMuscleId: 'non-existent-muscle',
                  exerciseType: ExerciseType.weightedReps.dbValue,
                  createdAtMs: 1,
                  updatedAtMs: 1,
                ),
              ),
          throwsException,
        );

        // Transaction rollback must leave zero partial records.
        final routineRepo = RoutineRepositoryImpl(db);
        await expectLater(
          () => db.transaction(() async {
            await routineRepo.createFolder('Temp Folder');
            throw const DatabaseFailure('Simulated mid-transaction failure');
          }),
          throwsA(isA<DatabaseFailure>()),
        );

        final folders = await db.select(db.routineFolders).get();
        expect(folders, isEmpty);
      },
    );

    test('migrates cleanly from schema v1 to schema v2', () async {
      final tempDir = await Directory.systemTemp.createTemp('ironlog_mig_');
      final dbFile = File(p.join(tempDir.path, 'mig_v1.sqlite'));

      // Create an explicit v1 SQLite file using drift's NativeDatabase raw setup.
      final raw = NativeDatabase(
        dbFile,
        setup: (rawDb) {
          rawDb.execute('PRAGMA user_version = 1;');
          rawDb.execute('''
            CREATE TABLE user_profiles (
              id TEXT PRIMARY KEY,
              display_name TEXT NOT NULL,
              height_mm INTEGER,
              target_weight_grams INTEGER,
              weekly_workout_goal INTEGER NOT NULL DEFAULT 4,
              onboarding_completed INTEGER NOT NULL DEFAULT 0,
              created_at_ms INTEGER NOT NULL,
              updated_at_ms INTEGER NOT NULL
            );
          ''');
          rawDb.execute('''
            CREATE TABLE user_settings (
              id TEXT PRIMARY KEY,
              theme_mode TEXT NOT NULL DEFAULT 'dark',
              weight_unit TEXT NOT NULL DEFAULT 'kg',
              distance_unit TEXT NOT NULL DEFAULT 'km',
              measurement_unit TEXT NOT NULL DEFAULT 'cm',
              week_start_day INTEGER NOT NULL DEFAULT 1,
              default_rest_seconds INTEGER NOT NULL DEFAULT 90,
              timer_sound_enabled INTEGER NOT NULL DEFAULT 1,
              timer_sound_key TEXT NOT NULL DEFAULT 'chime',
              timer_volume INTEGER NOT NULL DEFAULT 80,
              show_rpe INTEGER NOT NULL DEFAULT 1,
              previous_value_mode TEXT NOT NULL DEFAULT 'all_routines',
              keep_screen_awake INTEGER NOT NULL DEFAULT 1,
              smart_superset_scrolling INTEGER NOT NULL DEFAULT 1,
              haptic_feedback INTEGER NOT NULL DEFAULT 1,
              pr_notifications INTEGER NOT NULL DEFAULT 1,
              updated_at_ms INTEGER NOT NULL
            );
          ''');
          rawDb.execute('''
            CREATE TABLE workouts (
              id TEXT PRIMARY KEY,
              routine_id TEXT,
              name TEXT NOT NULL,
              started_at_ms INTEGER NOT NULL,
              ended_at_ms INTEGER,
              paused_at_ms INTEGER,
              accumulated_paused_ms INTEGER NOT NULL DEFAULT 0,
              duration_seconds INTEGER NOT NULL DEFAULT 0,
              status TEXT NOT NULL DEFAULT 'in_progress',
              notes TEXT NOT NULL DEFAULT '',
              active_timer_started_at_ms INTEGER,
              active_timer_duration_seconds INTEGER,
              active_timer_remaining_seconds INTEGER,
              active_timer_paused INTEGER NOT NULL DEFAULT 0,
              created_at_ms INTEGER NOT NULL,
              updated_at_ms INTEGER NOT NULL
            );
          ''');
        },
      );
      final opener = AppDatabase(raw);
      try {
        await opener.customSelect('SELECT COUNT(*) FROM user_settings;').get();
        final cols = await opener
            .customSelect('PRAGMA table_info(user_settings);')
            .get();
        expect(
          cols.any((r) => r.read<String>('name') == 'include_warmups_in_pr'),
          isTrue,
        );
        expect(
          cols.any((r) => r.read<String>('name') == 'rest_timer_enabled'),
          isTrue,
        );
        expect(
          cols.any((r) => r.read<String>('name') == 'theme_variant'),
          isTrue,
        );
        expect(
          cols.any(
            (r) => r.read<String>('name') == 'between_exercises_rest_seconds',
          ),
          isTrue,
        );
        final wCols = await opener
            .customSelect('PRAGMA table_info(workouts);')
            .get();
        expect(
          wCols.any(
            (r) => r.read<String>('name') == 'active_timer_exercise_id',
          ),
          isTrue,
        );
      } finally {
        await opener.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('preserves historical completed workouts when routine is edited or deleted', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final exRepo = ExerciseRepositoryImpl(db);
      final routineRepo = RoutineRepositoryImpl(db);
      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);

      final benchId = ExerciseSeedCatalog.exercises.first.id;
      final benchDetail = await exRepo.getExerciseDetail(benchId);

      final routine = await routineRepo.createRoutine(name: 'Push A');
      await routineRepo.saveRoutineStructure(
        routineId: routine.id,
        name: 'Push A',
        notes: 'Original notes',
        exercises: [
          RoutineExerciseEntity(
            id: 're-1',
            routineId: routine.id,
            exerciseId: benchId,
            exercise: benchDetail.exercise,
            sortOrder: 0,
            sets: const [
              RoutineSetEntity(
                id: 'rs-1',
                routineExerciseId: 're-1',
                sortOrder: 0,
                targetWeightGrams: 80000,
                targetReps: 8,
              ),
            ],
          ),
        ],
      );

      final active = await workoutRepo.startRoutineWorkout(routine.id);
      await workoutRepo.updateSet(
        active.exercises.first.sets.first.copyWith(isCompleted: true),
      );
      await workoutRepo.finishWorkout(active.workout.id);

      // Now edit and delete the original routine.
      await routineRepo.renameRoutine(routine.id, 'Push Renamed');
      await routineRepo.deleteRoutine(routine.id);

      final historical = await workoutRepo.getWorkoutDetail(active.workout.id);
      expect(historical.workout.name, 'Push A');
      expect(historical.exercises.first.sets.first.weightGrams, 80000);
      expect(historical.exercises.first.sets.first.reps, 8);
    });

    test(
      'custom exercise persists uploaded image path into ExerciseMedia',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final exRepo = ExerciseRepositoryImpl(db);
        final tempDir = await Directory.systemTemp.createTemp('ironlog_img_');
        addTearDown(() => tempDir.delete(recursive: true));
        final fakePhoto = File(p.join(tempDir.path, 'custom_demo.png'));
        await fakePhoto.writeAsBytes([137, 80, 78, 71, 13, 10, 26, 10]);

        final created = await exRepo.createCustomExercise(
          name: 'Landmine Chest Press',
          description: 'Angled barbell pressing pattern',
          equipment: EquipmentType.barbell,
          primaryMuscleId: ExerciseSeedCatalog.mgChest,
          secondaryMuscleIds: const [],
          exerciseType: ExerciseType.weightedReps,
          instructions:
              'Angled barbell pressing pattern from anchored landmine.',
          imagePath: fakePhoto.path,
        );

        expect(created.mediaAssetPath, fakePhoto.path);
        final detail = await exRepo.getExerciseDetail(created.id);
        expect(detail.mediaAssetPath, fakePhoto.path);
        final streamList = await exRepo
            .watchExercises(const ExerciseFilter())
            .first;
        expect(
          streamList.firstWhere((e) => e.id == created.id).mediaAssetPath,
          fakePhoto.path,
        );
      },
    );
  });
}
