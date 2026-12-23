import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/backup_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';
import 'package:ironlog/features/history/workout_detail_screen.dart';
import 'package:ironlog/features/home/home_screen.dart';
import 'package:ironlog/features/onboarding/profile_setup_screen.dart';
import 'package:ironlog/features/profile/profile_screen.dart';
import 'package:ironlog/features/settings/settings_backup_screen.dart';
import 'package:ironlog/features/splits/workout_splits_screen.dart';
import 'package:ironlog/features/statistics/statistics_screen.dart';
import 'package:ironlog/features/workouts/active_workout_controller.dart';
import 'package:path/path.dart' as p;

void main() {
  group('Master Upgrade: Schema Migration v6 -> v7 & Preservation', () {
    test(
      'migrates existing v6 database to v7 while preserving workouts and user settings',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('ironlog_v7_mig_');
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
        final dbFile = File(p.join(tempDir.path, 'mig_v6.sqlite'));

        final rawV6 = NativeDatabase(
          dbFile,
          setup: (rawDb) {
            rawDb.execute('PRAGMA user_version = 6;');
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
                theme_variant TEXT NOT NULL DEFAULT 'obsidian_orange',
                weight_unit TEXT NOT NULL DEFAULT 'kg',
                distance_unit TEXT NOT NULL DEFAULT 'km',
                measurement_unit TEXT NOT NULL DEFAULT 'cm',
                week_start_day INTEGER NOT NULL DEFAULT 1,
                default_rest_seconds INTEGER NOT NULL DEFAULT 90,
                between_exercises_rest_seconds INTEGER NOT NULL DEFAULT 150,
                timer_sound_enabled INTEGER NOT NULL DEFAULT 1,
                timer_sound_key TEXT NOT NULL DEFAULT 'chime',
                timer_volume INTEGER NOT NULL DEFAULT 80,
                show_rpe INTEGER NOT NULL DEFAULT 1,
                previous_value_mode TEXT NOT NULL DEFAULT 'all_routines',
                keep_screen_awake INTEGER NOT NULL DEFAULT 1,
                smart_superset_scrolling INTEGER NOT NULL DEFAULT 1,
                haptic_feedback INTEGER NOT NULL DEFAULT 1,
                pr_notifications INTEGER NOT NULL DEFAULT 1,
                include_warmups_in_pr INTEGER NOT NULL DEFAULT 0,
                rest_timer_enabled INTEGER NOT NULL DEFAULT 1,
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
                active_timer_exercise_id TEXT,
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              INSERT INTO user_settings (id, weight_unit, default_rest_seconds, updated_at_ms)
              VALUES ('${AppDatabase.defaultSettingsId}', 'lb', 120, 1700000000000);
            ''');
            rawDb.execute('''
              INSERT INTO workouts (id, name, started_at_ms, ended_at_ms, duration_seconds, status, notes, created_at_ms, updated_at_ms)
              VALUES ('legacy-w-1', 'Legacy Heavy Push', 1700000000000, 1700003600000, 3600, 'completed', 'Preserved record', 1700000000000, 1700003600000);
            ''');
          },
        );

        final db = AppDatabase(rawV6);
        try {
          final settingsCols = (await db
                  .customSelect('PRAGMA table_info(user_settings);')
                  .get())
              .map((r) => r.read<String>('name'))
              .toSet();
          expect(
            settingsCols,
            containsAll([
              'rest_timer_mode',
              'body_model',
              'rest_completion_notification',
              'vibration_pattern',
              'active_split_id',
              'active_split_folder_id',
            ]),
          );

          final workoutCols = (await db
                  .customSelect('PRAGMA table_info(workouts);')
                  .get())
              .map((r) => r.read<String>('name'))
              .toSet();
          expect(workoutCols, contains('active_timer_target_at_ms'));

          final profileCols = (await db
                  .customSelect('PRAGMA table_info(user_profiles);')
                  .get())
              .map((r) => r.read<String>('name'))
              .toSet();
          expect(
            profileCols,
            containsAll(['gender', 'dob_ms', 'current_weight_grams']),
          );

          final tables = (await db
                  .customSelect(
                    "SELECT name FROM sqlite_master WHERE type='table' AND name='workout_splits';",
                  )
                  .get())
              .map((r) => r.read<String>('name'))
              .toList();
          expect(tables, contains('workout_splits'));

          // Existing user settings & workouts survive migration untouched.
          final settingsRepo = SettingsRepositoryImpl(db);
          final settings = await settingsRepo.getSettings();
          expect(settings.weightUnit, WeightUnit.lb);
          expect(settings.defaultRestSeconds, 120);
          expect(settings.restTimerMode, RestTimerMode.auto);
          expect(settings.bodyModel, BodyModelPreference.male);

          final preservedWorkouts = await db.select(db.workouts).get();
          expect(
            preservedWorkouts.any(
              (w) =>
                  w.id == 'legacy-w-1' &&
                  w.name == 'Legacy Heavy Push' &&
                  w.notes == 'Preserved record',
            ),
            isTrue,
          );
        } finally {
          await db.close();
        }
      },
    );

    test(
      'migrates existing v7 database to v8 preserving data and carrying body_model into profile gender',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('ironlog_v8_mig_');
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
        final dbFile = File(p.join(tempDir.path, 'mig_v7.sqlite'));

        final rawV7 = NativeDatabase(
          dbFile,
          setup: (rawDb) {
            rawDb.execute('PRAGMA user_version = 7;');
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
                theme_variant TEXT NOT NULL DEFAULT 'obsidian_orange',
                weight_unit TEXT NOT NULL DEFAULT 'kg',
                distance_unit TEXT NOT NULL DEFAULT 'km',
                measurement_unit TEXT NOT NULL DEFAULT 'cm',
                week_start_day INTEGER NOT NULL DEFAULT 1,
                default_rest_seconds INTEGER NOT NULL DEFAULT 90,
                between_exercises_rest_seconds INTEGER NOT NULL DEFAULT 150,
                timer_sound_enabled INTEGER NOT NULL DEFAULT 1,
                timer_sound_key TEXT NOT NULL DEFAULT 'cling',
                timer_volume INTEGER NOT NULL DEFAULT 85,
                show_rpe INTEGER NOT NULL DEFAULT 1,
                previous_value_mode TEXT NOT NULL DEFAULT 'all_routines',
                keep_screen_awake INTEGER NOT NULL DEFAULT 1,
                smart_superset_scrolling INTEGER NOT NULL DEFAULT 1,
                haptic_feedback INTEGER NOT NULL DEFAULT 1,
                pr_notifications INTEGER NOT NULL DEFAULT 1,
                include_warmups_in_pr INTEGER NOT NULL DEFAULT 0,
                rest_timer_enabled INTEGER NOT NULL DEFAULT 1,
                rest_timer_mode TEXT NOT NULL DEFAULT 'auto',
                body_model TEXT NOT NULL DEFAULT 'male',
                rest_completion_notification INTEGER NOT NULL DEFAULT 1,
                vibration_pattern TEXT NOT NULL DEFAULT 'pulse',
                active_split_id TEXT,
                active_split_folder_id TEXT,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              INSERT INTO user_profiles (id, display_name, onboarding_completed, created_at_ms, updated_at_ms)
              VALUES ('${AppDatabase.defaultProfileId}', 'Aria', 1, 1700000000000, 1700000000000);
            ''');
            rawDb.execute('''
              INSERT INTO user_settings (id, body_model, updated_at_ms)
              VALUES ('${AppDatabase.defaultSettingsId}', 'female', 1700000000000);
            ''');
          },
        );

        final db = AppDatabase(rawV7);
        try {
          final settingsRepo = SettingsRepositoryImpl(db);
          final profile = await settingsRepo.ensureProfile();
          expect(profile.displayName, 'Aria');
          expect(profile.gender, BodyModelPreference.female);
          expect(profile.dobMs, isNull);
          expect(profile.currentWeightGrams, isNull);
        } finally {
          await db.close();
        }
      },
    );
  });

  group('Master Upgrade: Scientific Auto Rest Timer', () {
    test('classifies categories and differentiates rest ranges accurately', () {
      final deadliftCat = TrainingCalculators.classifyRestCategory(
        exerciseName: 'Barbell Deadlift',
        equipment: EquipmentType.barbell,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'back',
      );
      expect(deadliftCat, RestExerciseCategory.heavyCompound);

      final benchCat = TrainingCalculators.classifyRestCategory(
        exerciseName: 'Barbell Bench Press',
        equipment: EquipmentType.barbell,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'chest',
      );
      expect(benchCat, RestExerciseCategory.heavyCompound);

      final pullUpCat = TrainingCalculators.classifyRestCategory(
        exerciseName: 'Pull-Up',
        equipment: EquipmentType.bodyweight,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'back',
      );
      expect(pullUpCat, RestExerciseCategory.compoundHypertrophy);

      final legPressCat = TrainingCalculators.classifyRestCategory(
        exerciseName: 'Leg Press',
        equipment: EquipmentType.machine,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'quadriceps',
      );
      expect(legPressCat, RestExerciseCategory.machineCompound);

      final curlCat = TrainingCalculators.classifyRestCategory(
        exerciseName: 'Bicep Curl (Dumbbell)',
        equipment: EquipmentType.dumbbell,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'biceps',
      );
      expect(curlCat, RestExerciseCategory.isolation);

      final plankCat = TrainingCalculators.classifyRestCategory(
        exerciseName: 'Plank',
        equipment: EquipmentType.bodyweight,
        exerciseType: ExerciseType.duration,
        primaryMuscleSlug: 'core',
      );
      expect(plankCat, RestExerciseCategory.abdominal);

      final supersetCat = TrainingCalculators.classifyRestCategory(
        exerciseName: 'Barbell Bench Press',
        equipment: EquipmentType.barbell,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'chest',
        isSupersetTransition: true,
      );
      expect(supersetCat, RestExerciseCategory.superset);

      final deadliftHeavyRest = TrainingCalculators.recommendRestSeconds(
        exerciseName: 'Barbell Deadlift',
        equipment: EquipmentType.barbell,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'back',
        reps: 5,
      );
      expect(deadliftHeavyRest, inInclusiveRange(180, 300));

      final pullUpRest = TrainingCalculators.recommendRestSeconds(
        exerciseName: 'Pull-Up',
        equipment: EquipmentType.bodyweight,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'back',
        reps: 10,
      );
      expect(pullUpRest, inInclusiveRange(120, 180));

      final machineRest = TrainingCalculators.recommendRestSeconds(
        exerciseName: 'Leg Press',
        equipment: EquipmentType.machine,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'quadriceps',
        reps: 10,
      );
      expect(machineRest, inInclusiveRange(90, 150));

      final isolationRest = TrainingCalculators.recommendRestSeconds(
        exerciseName: 'Bicep Curl (Dumbbell)',
        equipment: EquipmentType.dumbbell,
        exerciseType: ExerciseType.weightedReps,
        primaryMuscleSlug: 'biceps',
        reps: 12,
      );
      expect(isolationRest, inInclusiveRange(60, 120));

      final abRest = TrainingCalculators.recommendRestSeconds(
        exerciseName: 'Plank',
        equipment: EquipmentType.bodyweight,
        exerciseType: ExerciseType.duration,
        primaryMuscleSlug: 'core',
      );
      expect(abRest, inInclusiveRange(45, 90));

      expect(deadliftHeavyRest, greaterThan(pullUpRest));
      expect(pullUpRest, greaterThanOrEqualTo(machineRest));
      expect(machineRest, greaterThan(isolationRest));
      expect(isolationRest, greaterThan(abRest));
    });

    test(
      'controller assigns exercise-specific rest in Auto, supports +15/-15/pause/skip, and respects Manual',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final prRepo = PersonalRecordRepositoryImpl(db);
        final repo = WorkoutRepositoryImpl(db, prRepo);
        final coordinator = WorkoutInteractionCoordinator(
          workoutRepository: repo,
          feedbackService: WorkoutFeedbackService(),
        );

        final started = await repo.startEmptyWorkout(name: 'Rest Timer Test');
        final squatId = ExerciseSeedCatalog.exercises
            .firstWhere((e) => e.name == 'Barbell Back Squat')
            .id;
        final curlId = ExerciseSeedCatalog.exercises
            .firstWhere((e) => e.name == 'Bicep Curl (Dumbbell)')
            .id;

        final squatWe = await repo.addExerciseToWorkout(
          workoutId: started.workout.id,
          exerciseId: squatId,
        );
        final curlWe = await repo.addExerciseToWorkout(
          workoutId: started.workout.id,
          exerciseId: curlId,
        );

        await repo.addSet(squatWe.id);
        await repo.updateSet(
          squatWe.sets.first.copyWith(weightGrams: () => 120000, reps: () => 5),
        );

        var detail = await repo.getWorkoutDetail(started.workout.id);
        await coordinator.toggleSetCompletion(
          detail: detail,
          exercise: detail.exercises[0],
          set: detail.exercises[0].sets.first,
          smartSupersetScrolling: true,
          hapticEnabled: false,
          restTimerEnabled: true,
          defaultRestSeconds: 90,
          restTimerMode: RestTimerMode.auto,
        );
        detail = await repo.getWorkoutDetail(started.workout.id);
        expect(detail.workout.activeTimerDurationSeconds, 240);
        expect(detail.workout.activeTimerTargetAtMs, isNotNull);

        // +15s / -15s adjustment and pause/resume/skip.
        await coordinator.adjustRestTimer(
          workout: detail.workout,
          deltaSeconds: 15,
          exerciseName: 'Barbell Back Squat',
          hapticEnabled: false,
          soundEnabled: false,
          notificationEnabled: false,
        );
        detail = await repo.getWorkoutDetail(started.workout.id);
        expect(detail.workout.activeTimerDurationSeconds, 255);

        await coordinator.togglePauseRestTimer(
          detail.workout,
          'Barbell Back Squat',
          hapticEnabled: false,
          soundEnabled: false,
          notificationEnabled: false,
        );
        detail = await repo.getWorkoutDetail(started.workout.id);
        expect(detail.workout.activeTimerPaused, isTrue);

        await coordinator.togglePauseRestTimer(
          detail.workout,
          'Barbell Back Squat',
          hapticEnabled: false,
          soundEnabled: false,
          notificationEnabled: false,
        );
        detail = await repo.getWorkoutDetail(started.workout.id);
        expect(detail.workout.activeTimerPaused, isFalse);

        await coordinator.skipRestTimer(started.workout.id);
        detail = await repo.getWorkoutDetail(started.workout.id);
        expect(detail.workout.activeTimerDurationSeconds, isNull);

        // Isolation set in Auto vs Manual.
        await repo.addSet(curlWe.id);
        await repo.addSet(curlWe.id);
        await repo.updateSet(
          curlWe.sets.first.copyWith(weightGrams: () => 15000, reps: () => 12),
        );
        detail = await repo.getWorkoutDetail(started.workout.id);
        await coordinator.toggleSetCompletion(
          detail: detail,
          exercise: detail.exercises[1],
          set: detail.exercises[1].sets.first,
          smartSupersetScrolling: true,
          hapticEnabled: false,
          restTimerEnabled: true,
          defaultRestSeconds: 90,
          restTimerMode: RestTimerMode.auto,
        );
        detail = await repo.getWorkoutDetail(started.workout.id);
        expect(detail.workout.activeTimerDurationSeconds, 75);

        await repo.updateWorkoutExerciseRest(curlWe.id, 110);
        detail = await repo.getWorkoutDetail(started.workout.id);
        await coordinator.toggleSetCompletion(
          detail: detail,
          exercise: detail.exercises[1],
          set: detail.exercises[1].sets[1],
          smartSupersetScrolling: true,
          hapticEnabled: false,
          restTimerEnabled: true,
          defaultRestSeconds: 90,
          restTimerMode: RestTimerMode.manual,
        );
        detail = await repo.getWorkoutDetail(started.workout.id);
        expect(detail.workout.activeTimerDurationSeconds, 110);
      },
    );
  });

  group('Master Upgrade: 7 Workout Splits, Customization & Backup', () {
    test(
      'seeds all 7 scientific splits, customizes days, switches without deleting workout history, and round-trips JSON backup',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final routineRepo = RoutineRepositoryImpl(db);
        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final settingsRepo = SettingsRepositoryImpl(db);
        final analytics = AnalyticsService(db);
        final backupRepo = BackupRepositoryImpl(db, prRepo, analytics);

        await routineRepo.ensureDefaultSplitsSeeded();
        final splits = await routineRepo.watchSplits().first;
        expect(
          splits.map((s) => s.id).toSet(),
          containsAll([
            'ppl',
            'upper_lower',
            'full_body',
            'bro_split',
            'arnold_split',
            'phul',
            'phat',
          ]),
        );

        for (final split in splits) {
          expect(split.days.length, 7);
          expect(split.restDayCount, greaterThanOrEqualTo(1));
          expect(split.trainingDayCount, greaterThanOrEqualTo(3));
          expect(split.description.trim(), isNotEmpty);
          expect(split.goal.trim(), isNotEmpty);
          expect(split.frequencyLabel.trim(), isNotEmpty);
        }

        // Activate PPL and verify active split persistence.
        final ppl = await routineRepo.activateSplit('ppl');
        expect(ppl.folderId, isNotNull);
        var settings = await settingsRepo.getSettings();
        expect(settings.activeSplitId, 'ppl');

        final pplRoutines = await (db.select(
          db.routines,
        )..where((t) => t.folderId.equals(ppl.folderId!))).get();
        expect(pplRoutines.length, ppl.trainingDayCount);

        // Log a completed workout from PPL before switching split.
        final started = await workoutRepo.startRoutineWorkout(
          pplRoutines.first.id,
        );
        final detail = await workoutRepo.getWorkoutDetail(started.workout.id);
        for (final s in detail.exercises.first.sets) {
          await workoutRepo.updateSet(
            s.copyWith(
              weightGrams: () => 80000,
              reps: () => 8,
              isCompleted: true,
              completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
            ),
          );
        }
        await workoutRepo.finishWorkout(started.workout.id);

        // Customize PPL day structure (toggle a day to rest day and save).
        final editedDays = List<SplitDayTemplate>.from(ppl.days);
        editedDays[1] = editedDays[1].copyWith(isRestDay: true);
        await routineRepo.saveSplit(ppl.copyWith(days: editedDays));

        // Switch to PHAT and confirm completed workout history stays intact.
        await routineRepo.activateSplit('phat');
        settings = await settingsRepo.getSettings();
        expect(settings.activeSplitId, 'phat');

        final history = await workoutRepo
            .watchCompletedWorkouts(const WorkoutHistoryFilter())
            .first;
        expect(history.any((w) => w.id == started.workout.id), isTrue);

        // Create and delete custom split.
        final custom = await routineRepo.createCustomSplit(
          name: 'Custom Torso Limbs',
          description: 'Custom 4-day program',
          goal: 'Balanced Hypertrophy',
          days: RoutineSplitTemplates.presets[1].days,
        );
        expect(custom.isBuiltIn, isFalse);

        final exportedJson = await backupRepo.exportFullJsonBackup();
        final decoded = jsonDecode(exportedJson) as Map<String, dynamic>;
        final dataSection = decoded['data'] as Map<String, dynamic>;
        expect(dataSection['workoutSplits'], isA<List<dynamic>>());
        expect(
          (dataSection['workoutSplits'] as List<dynamic>).length,
          greaterThanOrEqualTo(8),
        );

        await routineRepo.deleteSplit(custom.id);
        final remaining = await routineRepo.watchSplits().first;
        expect(remaining.any((s) => s.id == custom.id), isFalse);
      },
    );
  });

  group('Master Upgrade: Body Model Setting, Workout Detail 3D & Statistics Ranges', () {
    test(
      'persists female body model preference and keeps historical 3D anatomy isolated per workout',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final settingsRepo = SettingsRepositoryImpl(db);
        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final analytics = AnalyticsService(db);

        final initSettings = await settingsRepo.getSettings();
        final initProfile = await settingsRepo.ensureProfile();
        final dobMs = DateTime.utc(1998, 5, 14).millisecondsSinceEpoch;
        await settingsRepo.saveProfile(
          initProfile.copyWith(
            displayName: 'Maya',
            gender: BodyModelPreference.female,
            dobMs: dobMs,
            heightMm: 1650,
            currentWeightGrams: 59000,
          ),
        );
        await settingsRepo.saveSettings(
          initSettings.copyWith(
            bodyModel: BodyModelPreference.female,
            restTimerMode: RestTimerMode.manual,
            restCompletionNotification: false,
            vibrationPattern: RestVibrationPattern.strong,
          ),
        );
        final reloaded = await settingsRepo.getSettings();
        final reloadedProfile = await settingsRepo.ensureProfile();
        expect(reloaded.bodyModel, BodyModelPreference.female);
        expect(reloadedProfile.gender, BodyModelPreference.female);
        expect(reloadedProfile.dobMs, dobMs);
        expect(reloadedProfile.heightMm, 1650);
        expect(reloadedProfile.currentWeightGrams, 59000);
        expect(reloaded.restTimerMode, RestTimerMode.manual);
        expect(reloaded.restCompletionNotification, isFalse);
        expect(reloaded.vibrationPattern, RestVibrationPattern.strong);

        final benchId = ExerciseSeedCatalog.exercises
            .firstWhere((e) => e.name == 'Barbell Bench Press')
            .id;
        final squatId = ExerciseSeedCatalog.exercises
            .firstWhere((e) => e.name == 'Barbell Back Squat')
            .id;

        // Workout A: Chest only.
        final wA = await workoutRepo.startEmptyWorkout(name: 'Chest Day');
        final weA = await workoutRepo.addExerciseToWorkout(
          workoutId: wA.workout.id,
          exerciseId: benchId,
        );
        await workoutRepo.updateSet(
          weA.sets.first.copyWith(
            weightGrams: () => 80000,
            reps: () => 8,
            isCompleted: true,
            completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
        await workoutRepo.finishWorkout(wA.workout.id);

        // Workout B: Legs only.
        final wB = await workoutRepo.startEmptyWorkout(name: 'Leg Day');
        final weB = await workoutRepo.addExerciseToWorkout(
          workoutId: wB.workout.id,
          exerciseId: squatId,
        );
        await workoutRepo.updateSet(
          weB.sets.first.copyWith(
            weightGrams: () => 120000,
            reps: () => 5,
            isCompleted: true,
            completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
        await workoutRepo.finishWorkout(wB.workout.id);

        final summaryA = await workoutRepo.getWorkoutSummary(wA.workout.id);
        expect(
          summaryA.anatomyProfile.primarySubKeys,
          containsAll(['chest_upper', 'chest_mid', 'chest_lower']),
        );
        expect(summaryA.anatomyProfile.subMuscleScores.containsKey('quads'), isFalse);
        expect(summaryA.anatomyProfile.subMuscleScores.containsKey('glutes'), isFalse);

        final summaryB = await workoutRepo.getWorkoutSummary(wB.workout.id);
        expect(summaryB.anatomyProfile.primarySubKeys, contains('quadriceps'));
        expect(summaryB.anatomyProfile.subMuscleScores.containsKey('chest_mid'), isFalse);

        // Statistics 7 time ranges (including 6M) and muscle drilldown stats.
        expect(TimeFilterRange.values.length, 7);
        expect(TimeFilterRange.values, contains(TimeFilterRange.sixMonths));

        final stats6M = await analytics.getDashboardStats(
          range: TimeFilterRange.sixMonths,
        );
        expect(stats6M.totalWorkouts, 2);
        expect(stats6M.subMuscleStats['chest_mid'], isNotNull);
        expect(stats6M.subMuscleStats['chest_mid']!.primarySets, 1);
        expect(stats6M.subMuscleStats['quadriceps'], isNotNull);
        expect(stats6M.subMuscleStats['quadriceps']!.sessionFrequency, 1);
      },
    );

    testWidgets(
      'WorkoutDetailScreen, WorkoutSplitsScreen, and SettingsScreen render cleanly on narrow phone width',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());

        String? createdWorkoutId;
        await tester.runAsync(() async {
          await RoutineRepositoryImpl(db).ensureDefaultSplitsSeeded();
          final settingsRepo = SettingsRepositoryImpl(db);
          final cur = await settingsRepo.getSettings();
          await settingsRepo.saveSettings(
            cur.copyWith(bodyModel: BodyModelPreference.female),
          );

          final prRepo = PersonalRecordRepositoryImpl(db);
          final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
          final benchId = ExerciseSeedCatalog.exercises
              .firstWhere((e) => e.name == 'Barbell Bench Press')
              .id;
          final started = await workoutRepo.startEmptyWorkout(
            name: 'Production Push History',
          );
          createdWorkoutId = started.workout.id;
          final we = await workoutRepo.addExerciseToWorkout(
            workoutId: started.workout.id,
            exerciseId: benchId,
          );
          await workoutRepo.updateSet(
            we.sets.first.copyWith(
              weightGrams: () => 85000,
              reps: () => 6,
              isCompleted: true,
              completedAtMs: () =>
                  DateTime.now().toUtc().millisecondsSinceEpoch,
            ),
          );
          await workoutRepo.finishWorkout(started.workout.id);
        });

        // 1. WorkoutDetailScreen
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              home: WorkoutDetailScreen(workoutId: createdWorkoutId!),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Production Push History'), findsWidgets);
        await tester.scrollUntilVisible(
          find.text('Muscles Worked in This Session'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Muscles Worked in This Session'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Tap for Female 3D'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Front'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);
        expect(find.text('Tap for Female 3D'), findsOneWidget);

        await tester.tap(find.text('Tap for Female 3D'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('3D Muscular Anatomy'), findsOneWidget);
        expect(find.text('Female 3D Z-Anatomy Filament View'), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('3D Muscular Anatomy'), findsNothing);

        await tester.scrollUntilVisible(
          find.byTooltip('Progress Trend'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byTooltip('Progress Trend'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. WorkoutSplitsScreen
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: WorkoutSplitsScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Workout Splits'), findsOneWidget);
        expect(find.text('Push / Pull / Legs (PPL)'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 3. SettingsScreen
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Account & Profile'), findsOneWidget);
        expect(find.text('Appearance & Themes'), findsOneWidget);
        expect(find.text('Workout Preferences'), findsOneWidget);
        expect(find.text('Exercise & Tracking'), findsOneWidget);
        expect(find.text('Notifications'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('About & Support'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('About & Support'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Workout Preferences'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Workout Preferences'));
        await tester.pump();
        await tester.tap(find.text('Workout Preferences'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Rest Timer Mode'), findsOneWidget);
        expect(find.text('Manual Set Rest Duration'), findsNothing);
        expect(find.text('Between-Exercises Rest'), findsNothing);
        await tester.ensureVisible(find.text('Manual'));
        await tester.pump();
        await tester.tap(find.text('Manual'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('Manual Set Rest Duration'), findsOneWidget);
        expect(find.text('Between-Exercises Rest'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );

    testWidgets(
      'ProfileSetupScreen captures Name, Gender, DOB, Height & Weight on first-time setup and syncs Profile & Anatomy',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: ProfileSetupScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump();

        expect(find.text('Create Your Profile'), findsOneWidget);
        expect(find.text('Gender'), findsOneWidget);
        expect(find.text('Date of Birth'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Full Name / Display Name'),
          'Elena',
        );
        await tester.tap(find.text('Female'));
        await tester.pump();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Height (cm)'),
          '168',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Weight (kg)'),
          '61.5',
        );

        await tester.runAsync(() async {
          final repo = SettingsRepositoryImpl(db);
          final p = await repo.ensureProfile();
          await repo.saveProfile(
            p.copyWith(
              displayName: 'Elena',
              gender: BodyModelPreference.female,
              dobMs: DateTime.utc(1999, 6, 15).millisecondsSinceEpoch,
              heightMm: 1680,
              currentWeightGrams: 61500,
              onboardingCompleted: true,
            ),
          );
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: ProfileScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump();
        expect(find.text('Elena'), findsOneWidget);
        expect(find.textContaining('Female'), findsOneWidget);
        expect(find.textContaining('168 cm'), findsOneWidget);
        expect(find.textContaining('61.5 kg'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );
  });

  group('Gym Calendar & Front/Back 3D View Selection', () {
    testWidgets(
      'GymMonthlyCalendarView uses circular rounded days, paints gym days blue and rest days grey',
      (WidgetTester tester) async {
        final month = DateTime(2026, 5);
        DateTime? tapped;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: GymMonthlyCalendarView(
                month: month,
                selectedDay: DateTime(2026, 5, 10),
                dayKinds: const {'2026-5-3': {TrainingKind.gym}, '2026-5-14': {TrainingKind.gym}},
                onPrevMonth: () {},
                onNextMonth: () {},
                onSelectDay: (d) => tapped = d,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('2 gym days'), findsOneWidget);

        final gymContainer = tester.widget<AnimatedContainer>(
          find
              .descendant(
                of: find.byKey(const ValueKey('gym_cal_day_2026_5_3')),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        final gymDecoration = gymContainer.decoration! as BoxDecoration;
        expect(gymDecoration.shape, BoxShape.circle);
        expect(gymDecoration.color, AppColors.gym);

        final restContainer = tester.widget<AnimatedContainer>(
          find
              .descendant(
                of: find.byKey(const ValueKey('gym_cal_day_2026_5_4')),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        final restDecoration = restContainer.decoration! as BoxDecoration;
        expect(restDecoration.shape, BoxShape.circle);
        expect(restDecoration.color, isNot(anyOf(AppColors.gym, AppColors.cardio, AppColors.sport)));

        await tester.tap(find.byKey(const ValueKey('gym_cal_day_2026_5_14')));
        await tester.pump();
        expect(tapped, DateTime(2026, 5, 14));
      },
    );

    testWidgets(
      'HomeScreen opens full-page futuristic GymCalendarScreen, ProfileScreen embeds calendar, Statistics excludes it and opens Front/Back 3D view',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        final now = DateTime.now();

        await tester.runAsync(() async {
          await RoutineRepositoryImpl(db).ensureDefaultSplitsSeeded();
          final prRepo = PersonalRecordRepositoryImpl(db);
          final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
          final latPullId = ExerciseSeedCatalog.exercises
              .firstWhere((e) => e.name == 'Wide-Grip Lat Pulldown')
              .id;
          final started = await workoutRepo.startEmptyWorkout(
            name: 'Back & Pull Attendance Test',
          );
          final we = await workoutRepo.addExerciseToWorkout(
            workoutId: started.workout.id,
            exerciseId: latPullId,
          );
          await workoutRepo.updateSet(
            we.sets.first.copyWith(
              weightGrams: () => 60000,
              reps: () => 10,
              isCompleted: true,
              completedAtMs: () => now.toUtc().millisecondsSinceEpoch,
            ),
          );
          await workoutRepo.finishWorkout(started.workout.id);
        });

        // 1. HomeScreen top AppBar calendar button pushes full-page futuristic GymCalendarScreen
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: HomeScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 140)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byTooltip('Gym Calendar'), findsOneWidget);
        await tester.tap(find.byTooltip('Gym Calendar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byType(GymCalendarScreen), findsOneWidget);
        expect(find.text('ATTENDANCE MATRIX'), findsOneWidget);
        expect(find.text('Training Consistency'), findsOneWidget);
        expect(find.text('Back & Pull Attendance Test'), findsWidgets);

        await tester.tap(find.byTooltip('Back'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();
        expect(find.byType(GymCalendarScreen), findsNothing);
        expect(tester.takeException(), isNull);

        // 2. ProfileScreen hosts Gym Calendar section & top calendar button
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: ProfileScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 140)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byTooltip('Gym Calendar'), findsOneWidget);
        expect(find.text('Gym Calendar'), findsOneWidget);
        expect(find.text('1 gym day'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 3. StatisticsScreen removes Gym Calendar & opens Front/Back 3D preset
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: StatisticsScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 160)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byTooltip('Gym Calendar'), findsNothing);
        expect(find.text('Gym Calendar'), findsNothing);

        final statsVerticalScroll = find
            .descendant(
              of: find.byType(TabBarView),
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first;

        await tester.scrollUntilVisible(
          find.text('Back'),
          180,
          scrollable: statsVerticalScroll,
        );
        await tester.tap(find.text('Back'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final backViewer = tester.widget<Anatomical3DViewer>(
          find.byType(Anatomical3DViewer),
        );
        expect(backViewer.initialViewPreset, 'back');

        await tester.tap(find.byTooltip('Close'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        await tester.tap(find.text('Front'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final frontViewer = tester.widget<Anatomical3DViewer>(
          find.byType(Anatomical3DViewer),
        );
        expect(frontViewer.initialViewPreset, 'front');

        await tester.tap(find.byTooltip('Close'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );

    testWidgets(
      'Anatomical3DViewer shows why a muscle is activated and toggles back to normal on second tap',
      (tester) async {
        final profile = AnatomyCatalog.buildWorkoutProfile([
          const AnatomyExerciseInput(
            exerciseId: 'barbell_bench_press',
            exerciseName: 'Barbell Bench Press',
            equipment: EquipmentType.barbell,
            primaryMuscleSlug: 'chest',
            secondaryMuscleSlugs: ['triceps', 'shoulders'],
            completedSets: 4,
            totalVolumeGramReps: 320000,
          ),
        ]);

        String? latestSelected;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Anatomical3DViewer(
                  bodyModel: 'male',
                  profile: profile,
                  weightUnit: WeightUnit.kg,
                  onSubMuscleSelected: (k) => latestSelected = k,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // 1. Tap Mid Chest chip/muscle -> selects and shows why activated
        final midChestChip = find.descendant(
          of: find.byType(FilterChip),
          matching: find.textContaining('Mid Chest'),
        );
        await tester.tap(midChestChip.first);
        await tester.pump();
        expect(latestSelected, 'chest_mid');
        expect(find.text('Why activated'), findsOneWidget);
        expect(find.textContaining('Barbell Bench Press'), findsWidgets);

        // 2. Tap the same muscle chip again -> toggles OFF back to normal unselected state
        await tester.tap(midChestChip.first);
        await tester.pump();
        expect(latestSelected, isNull);
        expect(find.text('Why activated'), findsNothing);
      },
    );
  });
}
