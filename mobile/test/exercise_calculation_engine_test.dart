import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/backup_repository_impl.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/measurement_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:path/path.dart' as p;

void main() {
  String idByName(String name) =>
      ExerciseSeedCatalog.exercises.firstWhere((e) => e.name == name).id;

  group('Universal Exercise Calculation Engine', () {
    test('covers all built-in exercises with deduplicated muscle roles', () {
      for (final ex in ExerciseSeedCatalog.exercises) {
        final profile = ExerciseCalculationEngine.resolveProfile(
          exerciseId: ex.id,
          exerciseName: ex.name,
          equipment: ex.equipment,
          exerciseType: ex.exerciseType,
          primaryMuscleId: ex.primaryMuscleId,
          secondaryMuscleIds: ex.secondaryMuscleIds,
        );
        expect(
          ExerciseCalculationEngine.builtInProfilesById.containsKey(ex.id),
          isTrue,
          reason: '${ex.name} (${ex.id}) must have explicit catalog profile',
        );
        final allMuscleIds = [
          profile.primaryMuscleId,
          ...profile.secondaryMuscleIds,
          ...profile.stabilizerMuscleIds,
        ];
        expect(
          allMuscleIds.toSet().length,
          allMuscleIds.length,
          reason: '${ex.name} has duplicate muscle role assignments',
        );
      }

      // Machines/cables with unknown mechanical ratios flag optional config
      // rather than fabricating hidden leverage multipliers.
      final legPress = ExerciseCalculationEngine.builtInProfilesById[
        idByName('45-Degree Leg Press')
      ]!;
      expect(legPress.resistanceMode, ResistanceCalculationMode.machineWithRatio);
      expect(legPress.ratioKnown, isFalse);
      expect(legPress.requiresConfiguration, isTrue);
      expect(legPress.resistanceRatio, isNull);
    });

    test('computes barbell, dumbbell pair, and unilateral loads accurately without double-counting', () {
      // 1. Barbell Bench Press: external = effective = 100kg x 5 = 500kg
      final bench = ExerciseCalculationEngine.builtInProfilesById[
        idByName('Barbell Bench Press')
      ]!;
      final benchSet = ExerciseCalculationEngine.calculateSet(
        profile: bench,
        set: const WorkoutSetEntity(
          id: 's1',
          workoutExerciseId: 'we1',
          sortOrder: 0,
          weightGrams: 100000,
          reps: 5,
          isCompleted: true,
        ),
      );
      expect(benchSet.externalLoadGrams, 100000);
      expect(benchSet.estimatedEffectiveLoadGrams, 100000);
      expect(benchSet.externalVolumeGramReps, 500000);
      expect(benchSet.estimatedEffectiveVolumeGramReps, 500000);

      // 2. Dumbbell Bench Press: per-hand 20kg x 2 = 40kg combined; combined mode = 1x
      final dbBench = ExerciseCalculationEngine.builtInProfilesById[
        idByName('Dumbbell Bench Press')
      ]!;
      final dbPerHand = ExerciseCalculationEngine.calculateSet(
        profile: dbBench,
        loadInputMode: LoadInputMode.perHand,
        set: const WorkoutSetEntity(
          id: 's2',
          workoutExerciseId: 'we2',
          sortOrder: 0,
          weightGrams: 20000,
          reps: 10,
          isCompleted: true,
        ),
      );
      expect(dbPerHand.externalLoadGrams, 40000);
      expect(dbPerHand.estimatedEffectiveLoadGrams, 40000);
      expect(dbPerHand.externalVolumeGramReps, 400000);

      // 3. Unilateral Dumbbell Row must NEVER double weight even if perHand mode passed
      final dbRow = ExerciseCalculationEngine.builtInProfilesById[
        idByName('Dumbbell Row')
      ]!;
      expect(dbRow.isUnilateral, isTrue);
      final uniRes = ExerciseCalculationEngine.calculateSet(
        profile: dbRow,
        loadInputMode: LoadInputMode.perHand,
        set: const WorkoutSetEntity(
          id: 's3',
          workoutExerciseId: 'we3',
          sortOrder: 0,
          weightGrams: 25000,
          reps: 12,
          isCompleted: true,
        ),
      );
      expect(uniRes.externalLoadGrams, 25000);
      expect(uniRes.externalVolumeGramReps, 300000);
    });

    test('calculates push-up %, weighted pull-up, assisted pull-up & missing BW safely', () {
      const bw80 = 80000;

      // Standard Push-Up (65% of 80 kg = 52 kg)
      final pushUp = ExerciseCalculationEngine.builtInProfilesById[
        idByName('Push-Up')
      ]!;
      final pushRes = ExerciseCalculationEngine.calculateSet(
        profile: pushUp,
        bodyweightGrams: bw80,
        set: const WorkoutSetEntity(
          id: 'p1',
          workoutExerciseId: 'we',
          sortOrder: 0,
          reps: 15,
          isCompleted: true,
        ),
      );
      expect(pushRes.externalLoadGrams, 0);
      expect(pushRes.estimatedEffectiveLoadGrams, 52000);
      expect(pushRes.externalVolumeGramReps, 0);
      expect(pushRes.estimatedEffectiveVolumeGramReps, 780000);
      expect(pushRes.bodyweightVolumeGramReps, 780000);
      expect(pushRes.isEstimated, isTrue);

      // Custom Incline (45%) & Decline (75%) Push-Ups inferred cleanly
      final incline = ExerciseCalculationEngine.resolveProfile(
        exerciseId: 'custom-incline-pu',
        exerciseName: 'Incline Push-Up',
        equipment: EquipmentType.bodyweight,
        exerciseType: ExerciseType.bodyweightReps,
        primaryMuscleId: ExerciseSeedCatalog.mgChest,
      );
      final decline = ExerciseCalculationEngine.resolveProfile(
        exerciseId: 'custom-decline-pu',
        exerciseName: 'Decline Push-Up',
        equipment: EquipmentType.bodyweight,
        exerciseType: ExerciseType.bodyweightReps,
        primaryMuscleId: ExerciseSeedCatalog.mgChest,
      );
      expect(incline.bodyweightFactor, closeTo(0.45, 0.001));
      expect(decline.bodyweightFactor, closeTo(0.75, 0.001));

      // Pull-Up + 10 kg belt -> external 10 kg, effective 90 kg (no double-count)
      final pullUp = ExerciseCalculationEngine.builtInProfilesById[
        idByName('Pull-Up')
      ]!;
      final weightedPull = ExerciseCalculationEngine.calculateSet(
        profile: pullUp,
        bodyweightGrams: bw80,
        set: const WorkoutSetEntity(
          id: 'pu1',
          workoutExerciseId: 'we',
          sortOrder: 0,
          weightGrams: 10000,
          reps: 8,
          isCompleted: true,
        ),
      );
      expect(weightedPull.externalLoadGrams, 10000);
      expect(weightedPull.estimatedEffectiveLoadGrams, 90000);
      expect(weightedPull.externalVolumeGramReps, 80000);
      expect(weightedPull.estimatedEffectiveVolumeGramReps, 720000);

      // Assisted Pull-Up with 25 kg counterweight -> 55 kg effective; 90 kg assistance -> clamped to 0 + warning
      final assisted = ExerciseCalculationEngine.builtInProfilesById[
        idByName('Assisted Pull-Up')
      ]!;
      final assistedOk = ExerciseCalculationEngine.calculateSet(
        profile: assisted,
        bodyweightGrams: bw80,
        set: const WorkoutSetEntity(
          id: 'a1',
          workoutExerciseId: 'we',
          sortOrder: 0,
          weightGrams: 25000,
          reps: 10,
          isCompleted: true,
        ),
      );
      expect(assistedOk.externalLoadGrams, 0);
      expect(assistedOk.assistanceGrams, 25000);
      expect(assistedOk.estimatedEffectiveLoadGrams, 55000);
      expect(assistedOk.estimatedEffectiveVolumeGramReps, 550000);

      final assistedOver = ExerciseCalculationEngine.calculateSet(
        profile: assisted,
        bodyweightGrams: bw80,
        set: const WorkoutSetEntity(
          id: 'a2',
          workoutExerciseId: 'we',
          sortOrder: 1,
          weightGrams: 95000,
          reps: 10,
          isCompleted: true,
        ),
      );
      expect(assistedOver.estimatedEffectiveLoadGrams, 0);
      expect(assistedOver.warnings, isNotEmpty);

      // Missing bodyweight must NEVER invent a default BW
      final missingBwPull = ExerciseCalculationEngine.calculateSet(
        profile: pullUp,
        bodyweightGrams: null,
        set: const WorkoutSetEntity(
          id: 'pu-missing',
          workoutExerciseId: 'we',
          sortOrder: 0,
          weightGrams: 10000,
          reps: 8,
          isCompleted: true,
        ),
      );
      expect(missingBwPull.externalLoadGrams, 10000);
      expect(missingBwPull.estimatedEffectiveLoadGrams, isNull);
      expect(missingBwPull.requiresBodyweightInput, isTrue);
      expect(missingBwPull.externalVolumeGramReps, 80000);
      expect(missingBwPull.estimatedEffectiveVolumeGramReps, 0);
    });

    test('handles warm-ups, failure/drop/partial sets, isometrics & muscle contributions', () {
      final pushUp = ExerciseCalculationEngine.builtInProfilesById[
        idByName('Push-Up')
      ]!;
      final plank = ExerciseCalculationEngine.builtInProfilesById[
        idByName('Forearm Plank')
      ]!;

      final workoutSummary = ExerciseCalculationEngine.calculateWorkout(
        bodyweightGrams: 70000,
        excludeWarmupsFromWorking: true,
        exercises: [
          (
            workoutExerciseId: 'we-pu',
            profile: pushUp,
            loadInputMode: LoadInputMode.combinedTotal,
            sets: const [
              WorkoutSetEntity(
                id: 'w1',
                workoutExerciseId: 'we-pu',
                sortOrder: 0,
                setType: SetType.warmup,
                reps: 10,
                isCompleted: true,
              ),
              WorkoutSetEntity(
                id: 'w2',
                workoutExerciseId: 'we-pu',
                sortOrder: 1,
                setType: SetType.normal,
                reps: 12,
                isCompleted: true,
              ),
              WorkoutSetEntity(
                id: 'w3',
                workoutExerciseId: 'we-pu',
                sortOrder: 2,
                setType: SetType.failure,
                reps: 10,
                isCompleted: true,
              ),
              WorkoutSetEntity(
                id: 'w4',
                workoutExerciseId: 'we-pu',
                sortOrder: 3,
                setType: SetType.partial,
                reps: 6,
                isCompleted: true,
              ),
            ],
          ),
          (
            workoutExerciseId: 'we-plank',
            profile: plank,
            loadInputMode: LoadInputMode.combinedTotal,
            sets: const [
              WorkoutSetEntity(
                id: 'pl1',
                workoutExerciseId: 'we-plank',
                sortOrder: 0,
                durationSeconds: 60,
                weightGrams: 10000,
                isCompleted: true,
              ),
            ],
          ),
        ],
      );

      // Push-Up: 3 qualifying sets (normal 1.0 + failure 1.0 + partial 0.5 = 2.5 credit), warm-up excluded!
      // Plank: 60s isometric hold, NEVER converted to reps or tonnage!
      final puEx = workoutSummary.exerciseSummaries['we-pu']!;
      expect(puEx.completedSetCount, 4);
      expect(puEx.workingSetCount, 3);
      expect(puEx.totalWorkingSetCredit, closeTo(2.5, 0.001));
      // 70kg * 0.65 = 45.5kg; (12+10+6 = 28 working reps) => 1,274,000 g-reps
      expect(puEx.estimatedEffectiveVolumeGramReps, 45500 * 28);

      final plankEx = workoutSummary.exerciseSummaries['we-plank']!;
      expect(plankEx.externalVolumeGramReps, 0);
      expect(plankEx.estimatedEffectiveVolumeGramReps, 0);
      expect(plankEx.isometricDurationSeconds, 60);
      expect(plankEx.isometricSetCount, 1);

      // Muscle stimulation:
      // Chest (Push-Up primary): 2.5 direct
      // Triceps (Push-Up secondary): 2.5 * 0.5 = 1.25 indirect
      // Shoulders (Push-Up secondary + Plank secondary): 1.25 + 0.5 = 1.75 indirect
      // Core (Plank primary 1.0 direct; Push-Up stabilizer 3 exposures)
      final chestBucket =
          workoutSummary.muscleStimulation[ExerciseSeedCatalog.mgChest]!;
      final tricepsBucket =
          workoutSummary.muscleStimulation[ExerciseSeedCatalog.mgTriceps]!;
      final coreBucket =
          workoutSummary.muscleStimulation[ExerciseSeedCatalog.mgCore]!;
      expect(chestBucket.directSets, closeTo(2.5, 0.001));
      expect(chestBucket.indirectSets, 0.0);
      expect(tricepsBucket.directSets, 0.0);
      expect(tricepsBucket.indirectSets, closeTo(1.25, 0.001));
      expect(coreBucket.directSets, closeTo(1.0, 0.001));
      expect(coreBucket.stabilizerExposures, 3);
    });

    test('validates inputs and evaluates modality-specific progressive overload', () {
      final bench = ExerciseCalculationEngine.builtInProfilesById[
        idByName('Barbell Bench Press')
      ]!;
      final bad = ExerciseCalculationEngine.validateSetInput(
        profile: bench,
        weightGrams: -5000,
        reps: 5,
        isCompleted: true,
      );
      expect(bad.isValid, isFalse);

      // Assisted Pull-Up progression must reduce assistance
      final assistOverload = TrainingCalculators.evaluateProgressiveOverload(
        exerciseType: ExerciseType.assistedBodyweight,
        calculationMode: ResistanceCalculationMode.assistedBodyweight,
        previousWorkingSets: const [
          WorkoutSetEntity(
            id: '1',
            workoutExerciseId: 'we',
            sortOrder: 0,
            assistanceGrams: 20000,
            reps: 10,
            isCompleted: true,
          ),
          WorkoutSetEntity(
            id: '2',
            workoutExerciseId: 'we',
            sortOrder: 1,
            assistanceGrams: 20000,
            reps: 10,
            isCompleted: true,
          ),
        ],
        targetSetCount: 2,
        minTargetReps: 6,
        maxTargetReps: 10,
        progressionIncrementGrams: 5000,
      );
      expect(assistOverload.shouldIncrease, isTrue);
      expect(assistOverload.modality, OverloadModality.assistedBodyweight);
      expect(assistOverload.recommendedAssistanceGrams, 15000);

      // Isometric overload increases hold duration -> weight
      final isoOverload = TrainingCalculators.evaluateProgressiveOverload(
        exerciseType: ExerciseType.duration,
        calculationMode: ResistanceCalculationMode.isometricDuration,
        previousWorkingSets: const [
          WorkoutSetEntity(
            id: 'p1',
            workoutExerciseId: 'we',
            sortOrder: 0,
            durationSeconds: 45,
            isCompleted: true,
          ),
        ],
        targetSetCount: 2,
        minTargetReps: 1,
        maxTargetReps: 1,
        progressionIncrementGrams: 2500,
      );
      expect(isoOverload.modality, OverloadModality.isometricHold);
      expect(isoOverload.recommendedDurationSeconds, 50);
    });
  });

  group('Bodyweight History, Historical Integrity, Filters & Migration v9', () {
    test('bodyweight updates never rewrite historical completed workouts', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final settingsRepo = SettingsRepositoryImpl(db);
      final measurementRepo = MeasurementRepositoryImpl(db);
      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final analytics = AnalyticsService(db);

      final initialProfile = await settingsRepo.ensureProfile();
      await settingsRepo.saveProfile(
        initialProfile.copyWith(currentWeightGrams: 70000),
      );

      // Workout 1 at 70 kg BW -> Push-Up 70 * 0.65 * 10 = 455 kg est. effective
      final pushUpId = idByName('Push-Up');
      final w1 = await workoutRepo.startEmptyWorkout(name: 'Session at 70kg');
      final we1 = await workoutRepo.addExerciseToWorkout(
        workoutId: w1.workout.id,
        exerciseId: pushUpId,
      );
      await workoutRepo.updateSet(
        we1.sets.first.copyWith(reps: () => 10, isCompleted: true),
      );
      final summary1 = await workoutRepo.finishWorkout(w1.workout.id);
      expect(summary1.workout.bodyweightGramsSnapshot, 70000);
      expect(summary1.estimatedEffectiveVolumeGramReps, 455000);

      // Update bodyweight via BodyMeasurements -> syncs Profile to 80 kg
      await measurementRepo.saveMeasurement(
        BodyMeasurementEntity(
          id: '',
          measuredAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          bodyWeightGrams: 80000,
          createdAtMs: 0,
          updatedAtMs: 0,
        ),
      );
      final updatedProfile = await settingsRepo.ensureProfile();
      expect(updatedProfile.currentWeightGrams, 80000);

      // Historical Workout 1 MUST STILL report 70 kg snapshot & 455,000 est. effective!
      final reFetchedSummary1 = await workoutRepo.getWorkoutSummary(w1.workout.id);
      expect(reFetchedSummary1.workout.bodyweightGramsSnapshot, 70000);
      expect(reFetchedSummary1.estimatedEffectiveVolumeGramReps, 455000);

      // Workout 2 uses new 80 kg BW -> 80 * 0.65 * 10 = 520 kg est. effective
      final w2 = await workoutRepo.startEmptyWorkout(name: 'Session at 80kg');
      final we2 = await workoutRepo.addExerciseToWorkout(
        workoutId: w2.workout.id,
        exerciseId: pushUpId,
      );
      await workoutRepo.updateSet(
        we2.sets.first.copyWith(reps: () => 10, isCompleted: true),
      );
      final summary2 = await workoutRepo.finishWorkout(w2.workout.id);
      expect(summary2.workout.bodyweightGramsSnapshot, 80000);
      expect(summary2.estimatedEffectiveVolumeGramReps, 520000);

      // Reject negative weights in repository cleanly
      await expectLater(
        () => workoutRepo.updateSet(
          we2.sets.first.copyWith(weightGrams: () => -1000),
        ),
        throwsA(isA<ValidationFailure>()),
      );

      // Dashboard combined effective volume = 455,000 + 520,000 = 975,000
      final statsAll = await analytics.getDashboardStats(
        range: TimeFilterRange.sevenDays,
        todayOnly: true,
      );
      expect(statsAll.totalWorkouts, 2);
      expect(statsAll.estimatedEffectiveVolumeGramReps, 975000);
      expect(statsAll.externalWorkingVolumeGramReps, 0);
      expect(statsAll.bodyweightVolumeGramReps, 975000);

      // Filtering by Muscle / Equipment / Exercise works accurately
      final statsBarbell = await analytics.getDashboardStats(
        range: TimeFilterRange.sevenDays,
        todayOnly: true,
        equipment: EquipmentType.barbell,
      );
      expect(statsBarbell.totalWorkouts, 0);

      final statsChest = await analytics.getDashboardStats(
        range: TimeFilterRange.sevenDays,
        todayOnly: true,
        muscleGroupId: ExerciseSeedCatalog.mgChest,
      );
      expect(statsChest.totalWorkouts, 2);
    });

    test('migrates cleanly to schema v9 and round-trips JSON backups', () async {
      final tempDir = await Directory.systemTemp.createTemp('ironlog_v9_mig_');
      final dbFile = File(p.join(tempDir.path, 'legacy_v8.sqlite'));

      final raw = NativeDatabase(
        dbFile,
        setup: (rawDb) {
          rawDb.execute('PRAGMA user_version = 8;');
          rawDb.execute('''
            CREATE TABLE user_profiles (
              id TEXT PRIMARY KEY,
              display_name TEXT NOT NULL,
              gender TEXT NOT NULL DEFAULT 'male',
              dob_ms INTEGER,
              height_mm INTEGER,
              current_weight_grams INTEGER,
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
            CREATE TABLE muscle_groups (
              id TEXT PRIMARY KEY,
              slug TEXT NOT NULL,
              name TEXT NOT NULL,
              body_region TEXT NOT NULL,
              sort_order INTEGER NOT NULL
            );
          ''');
          rawDb.execute('''
            CREATE TABLE exercises (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              description TEXT NOT NULL DEFAULT '',
              equipment TEXT NOT NULL,
              primary_muscle_id TEXT NOT NULL,
              exercise_type TEXT NOT NULL,
              instructions TEXT NOT NULL DEFAULT '',
              default_increment_grams INTEGER NOT NULL DEFAULT 2500,
              is_custom INTEGER NOT NULL DEFAULT 0,
              is_favorite INTEGER NOT NULL DEFAULT 0,
              created_at_ms INTEGER NOT NULL,
              updated_at_ms INTEGER NOT NULL,
              archived_at_ms INTEGER
            );
          ''');
          rawDb.execute('''
            CREATE TABLE exercise_muscles (
              exercise_id TEXT NOT NULL,
              muscle_group_id TEXT NOT NULL,
              role TEXT NOT NULL DEFAULT 'secondary',
              PRIMARY KEY (exercise_id, muscle_group_id)
            );
          ''');
          rawDb.execute('''
            CREATE TABLE exercise_media (
              id TEXT PRIMARY KEY,
              exercise_id TEXT NOT NULL,
              media_type TEXT NOT NULL,
              asset_path TEXT NOT NULL,
              caption TEXT NOT NULL DEFAULT '',
              sort_order INTEGER NOT NULL DEFAULT 0
            );
          ''');
          rawDb.execute('''
            CREATE TABLE workout_tags (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              color_hex TEXT NOT NULL DEFAULT '#FF5A2C',
              created_at_ms INTEGER NOT NULL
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
              active_timer_target_at_ms INTEGER,
              active_timer_duration_seconds INTEGER,
              active_timer_remaining_seconds INTEGER,
              active_timer_paused INTEGER NOT NULL DEFAULT 0,
              active_timer_exercise_id TEXT,
              created_at_ms INTEGER NOT NULL,
              updated_at_ms INTEGER NOT NULL
            );
          ''');
          rawDb.execute('''
            CREATE TABLE workout_exercises (
              id TEXT PRIMARY KEY,
              workout_id TEXT NOT NULL,
              exercise_id TEXT NOT NULL,
              exercise_name_snapshot TEXT NOT NULL,
              exercise_type_snapshot TEXT NOT NULL,
              equipment_snapshot TEXT NOT NULL,
              primary_muscle_id_snapshot TEXT NOT NULL,
              sort_order INTEGER NOT NULL,
              superset_group_id TEXT,
              superset_order INTEGER,
              rest_seconds INTEGER NOT NULL DEFAULT 90,
              notes TEXT NOT NULL DEFAULT ''
            );
          ''');
          rawDb.execute('''
            CREATE TABLE workout_sets (
              id TEXT PRIMARY KEY,
              workout_exercise_id TEXT NOT NULL,
              sort_order INTEGER NOT NULL,
              set_type TEXT NOT NULL DEFAULT 'normal',
              weight_grams INTEGER,
              reps INTEGER,
              duration_seconds INTEGER,
              distance_mm INTEGER,
              rpe_tenths INTEGER,
              is_completed INTEGER NOT NULL DEFAULT 0,
              completed_at_ms INTEGER,
              notes TEXT NOT NULL DEFAULT ''
            );
          ''');
        },
      );
      final opener = AppDatabase(raw);
      try {
        await opener.customSelect('SELECT COUNT(*) FROM exercises;').get();
        final exCols = await opener
            .customSelect('PRAGMA table_info(exercises);')
            .get();
        final wsCols = await opener
            .customSelect('PRAGMA table_info(workout_sets);')
            .get();
        expect(
          exCols.any((r) => r.read<String>('name') == 'resistance_mode'),
          isTrue,
        );
        expect(
          wsCols.any((r) => r.read<String>('name') == 'assistance_grams'),
          isTrue,
        );
      } finally {
        await opener.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }

      // Verify v9 backup round-trip cleanly.
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final prRepo = PersonalRecordRepositoryImpl(db);
      final analytics = AnalyticsService(db);
      final backupRepo = BackupRepositoryImpl(db, prRepo, analytics);
      final payload = await backupRepo.exportFullJsonBackup();
      final res = await backupRepo.importFullJsonBackup(
        payload,
        confirmedOverwrite: true,
      );
      expect(res.importedRecords['exercises'], ExerciseSeedCatalog.exercises.length);
    });
  });

  group('Duration Volume, Longest Hold PRs & Historical Bodyweight Fallback', () {
    test('tracks duration volume in seconds across all duration exercises without kg conversion and records longest-hold PRs', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final exRepo = ExerciseRepositoryImpl(db);
      final analytics = AnalyticsService(db);

      final plankId = idByName('Forearm Plank');
      final hangId = idByName('Dead Hang');
      final jumpRopeId = idByName('Jump Rope');

      // Session 1: Plank 45s + 60s (=105s, PR 60s), Dead Hang 30s + 40s (=70s, PR 40s), Jump Rope 120s
      final w1 = await workoutRepo.startEmptyWorkout(name: 'Core & Holds 1');
      final wePlank1 = await workoutRepo.addExerciseToWorkout(
        workoutId: w1.workout.id,
        exerciseId: plankId,
      );
      final sPlank1b = await workoutRepo.addSet(wePlank1.id);
      await workoutRepo.updateSet(
        wePlank1.sets.first.copyWith(durationSeconds: () => 45, isCompleted: true),
      );
      await workoutRepo.updateSet(
        sPlank1b.copyWith(durationSeconds: () => 60, isCompleted: true),
      );

      final weHang1 = await workoutRepo.addExerciseToWorkout(
        workoutId: w1.workout.id,
        exerciseId: hangId,
      );
      final sHang1b = await workoutRepo.addSet(weHang1.id);
      await workoutRepo.updateSet(
        weHang1.sets.first.copyWith(durationSeconds: () => 30, isCompleted: true),
      );
      await workoutRepo.updateSet(
        sHang1b.copyWith(durationSeconds: () => 40, isCompleted: true),
      );

      final weRope1 = await workoutRepo.addExerciseToWorkout(
        workoutId: w1.workout.id,
        exerciseId: jumpRopeId,
      );
      await workoutRepo.updateSet(
        weRope1.sets.first.copyWith(durationSeconds: () => 120, isCompleted: true),
      );

      final summary1 = await workoutRepo.finishWorkout(w1.workout.id);
      // Duration exercises NEVER produce kg tonnage volume
      expect(summary1.totalVolumeGramReps, 0);
      expect(summary1.externalWorkingVolumeGramReps, 0);
      expect(summary1.estimatedEffectiveVolumeGramReps, 0);
      expect(summary1.totalDurationVolumeSeconds, 295);
      expect(summary1.durationExerciseSetCount, 5);

      final plankSummaryLine = summary1.exercises.firstWhere(
        (e) => e.exerciseId == plankId,
      );
      expect(plankSummaryLine.totalDurationSeconds, 105);
      expect(plankSummaryLine.bestDurationSeconds, 60);

      // Longest Duration PRs stored accurately per exercise
      final plankPr1 = summary1.newRecords.firstWhere(
        (r) => r.exerciseId == plankId && r.recordType == PersonalRecordType.longestDuration,
      );
      expect(plankPr1.valuePrimary, 60);
      final ropePr1 = summary1.newRecords.firstWhere(
        (r) => r.exerciseId == jumpRopeId && r.recordType == PersonalRecordType.longestDuration,
      );
      expect(ropePr1.valuePrimary, 120);

      // History metrics reflect duration hold seconds cleanly with 0 kg
      final histMetrics = await workoutRepo.getCompletedWorkoutHistoryMetrics([w1.workout.id]);
      expect(histMetrics[w1.workout.id]!.totalVolumeGramReps, 0);
      expect(histMetrics[w1.workout.id]!.durationExerciseSeconds, 295);

      // Session 2: Forearm Plank 90s set -> updates longestDuration PR to 90s
      final w2 = await workoutRepo.startEmptyWorkout(name: 'Core & Holds 2');
      final wePlank2 = await workoutRepo.addExerciseToWorkout(
        workoutId: w2.workout.id,
        exerciseId: plankId,
      );
      await workoutRepo.updateSet(
        wePlank2.sets.first.copyWith(durationSeconds: () => 90, isCompleted: true),
      );
      final summary2 = await workoutRepo.finishWorkout(w2.workout.id);
      expect(
        summary2.newRecords.singleWhere((r) => r.exerciseId == plankId).valuePrimary,
        90,
      );

      // Exercise Detail & Analytics accumulate duration consistently with 0 kg
      final plankDetail = await exRepo.getExerciseDetail(plankId);
      expect(plankDetail.totalDurationSeconds, 195);
      expect(plankDetail.bestDurationSeconds, 90);
      expect(plankDetail.totalVolumeGramReps, 0);

      final stats = await analytics.getDashboardStats(range: TimeFilterRange.allTime);
      expect(stats.totalDurationVolumeSeconds, 385);
      expect(stats.totalVolumeGramReps, 0);
      final plankStat = stats.topExercises.firstWhere((e) => e.exerciseId == plankId);
      expect(plankStat.totalDurationSeconds, 195);
      expect(plankStat.bestDurationSeconds, 90);

      // Editing historical completed duration set recalculates longest-hold PR
      final w2Detail = await workoutRepo.getWorkoutDetail(w2.workout.id);
      final editedEx = w2Detail.exercises.single.copyWith(
        sets: [
          w2Detail.exercises.single.sets.first.copyWith(
            durationSeconds: () => 110,
            isCompleted: true,
          ),
        ],
      );
      await workoutRepo.saveEditedCompletedWorkout(
        WorkoutDetailEntity(workout: w2Detail.workout, exercises: [editedEx]),
      );
      final updatedPrs = await prRepo.getRecordsForExercise(plankId);
      expect(updatedPrs.first.valuePrimary, 110);
    });

    test('resolves historical bodyweight workout volume when profile weight is added afterwards without duplicating', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final settingsRepo = SettingsRepositoryImpl(db);
      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final exRepo = ExerciseRepositoryImpl(db);
      final analytics = AnalyticsService(db);

      final pushUpId = idByName('Push-Up');

      // Log historical workout BEFORE entering profile bodyweight
      final w = await workoutRepo.startEmptyWorkout(name: 'No-BW Pushups');
      final we = await workoutRepo.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: pushUpId,
      );
      final s2 = await workoutRepo.addSet(we.id);
      await workoutRepo.updateSet(
        we.sets.first.copyWith(reps: () => 10, isCompleted: true),
      );
      await workoutRepo.updateSet(
        s2.copyWith(reps: () => 10, isCompleted: true),
      );
      await workoutRepo.finishWorkout(w.workout.id);

      // Now user adds 75 kg bodyweight in Profile Settings
      final profile = await settingsRepo.ensureProfile();
      await settingsRepo.saveProfile(profile.copyWith(currentWeightGrams: 75000));

      // 75 kg * 0.65 * 20 reps = 975 kg (975,000 g-reps) everywhere without double-counting!
      final detail = await workoutRepo.getWorkoutDetail(w.workout.id);
      expect(detail.workout.bodyweightGramsSnapshot, 75000);
      expect(detail.totalVolumeGramReps, 975000);

      final summary = await workoutRepo.getWorkoutSummary(w.workout.id);
      expect(summary.totalVolumeGramReps, 975000);
      expect(summary.exercises.single.totalVolumeGramReps, 975000);

      final metrics = await workoutRepo.getCompletedWorkoutHistoryMetrics([w.workout.id]);
      expect(metrics[w.workout.id]!.totalVolumeGramReps, 975000);
      expect(metrics[w.workout.id]!.completedSetCount, 2);

      final exDetail = await exRepo.getExerciseDetail(pushUpId);
      expect(exDetail.totalVolumeGramReps, 975000);
      expect(exDetail.totalReps, 20);

      final stats = await analytics.getDashboardStats(range: TimeFilterRange.allTime);
      expect(stats.totalVolumeGramReps, 975000);
      expect(stats.estimatedEffectiveVolumeGramReps, 975000);
    });
  });
}
