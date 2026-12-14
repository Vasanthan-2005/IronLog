import 'dart:convert';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/backup_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';

void main() {
  group('Warm-Up & Progressive Overload Calculators', () {
    test('warm-up calculator honors stage percentages and rounding', () {
      final plan = TrainingCalculators.calculateWarmupSets(
        workingWeightGrams: 100000,
        stages: TrainingCalculators.defaultWarmupStages,
        roundingIncrementGrams: 2500,
        minimumBarWeightGrams: 20000,
      );
      expect(plan.length, 4);
      expect(plan[0].weightGrams, 40000);
      expect(plan[1].weightGrams, 60000);
      expect(plan[2].weightGrams, 75000);
      expect(plan[3].weightGrams, 85000);
    });

    test(
      'progressive overload engine follows deterministic double progression',
      () {
        // Prompt example: 50 kg x 12, 50 kg x 11, 50 kg x 10 -> maintain 50 kg.
        final maintain = TrainingCalculators.evaluateProgressiveOverload(
          exerciseType: ExerciseType.weightedReps,
          previousWorkingSets: const [
            WorkoutSetEntity(
              id: '1',
              workoutExerciseId: 'we',
              sortOrder: 0,
              weightGrams: 50000,
              reps: 12,
              isCompleted: true,
            ),
            WorkoutSetEntity(
              id: '2',
              workoutExerciseId: 'we',
              sortOrder: 1,
              weightGrams: 50000,
              reps: 11,
              isCompleted: true,
            ),
            WorkoutSetEntity(
              id: '3',
              workoutExerciseId: 'we',
              sortOrder: 2,
              weightGrams: 50000,
              reps: 10,
              isCompleted: true,
            ),
          ],
          targetSetCount: 3,
          minTargetReps: 8,
          maxTargetReps: 12,
          progressionIncrementGrams: 2500,
        );
        expect(maintain.shouldIncrease, isFalse);
        expect(maintain.recommendedWeightGrams, 50000);

        // All 3 sets at 12 -> recommend +2.5 kg (52.5 kg).
        final increase = TrainingCalculators.evaluateProgressiveOverload(
          exerciseType: ExerciseType.weightedReps,
          previousWorkingSets: const [
            WorkoutSetEntity(
              id: '1',
              workoutExerciseId: 'we',
              sortOrder: 0,
              weightGrams: 50000,
              reps: 12,
              isCompleted: true,
            ),
            WorkoutSetEntity(
              id: '2',
              workoutExerciseId: 'we',
              sortOrder: 1,
              weightGrams: 50000,
              reps: 12,
              isCompleted: true,
            ),
            WorkoutSetEntity(
              id: '3',
              workoutExerciseId: 'we',
              sortOrder: 2,
              weightGrams: 50000,
              reps: 12,
              isCompleted: true,
            ),
          ],
          targetSetCount: 3,
          minTargetReps: 8,
          maxTargetReps: 12,
          progressionIncrementGrams: 2500,
        );
        expect(increase.shouldIncrease, isTrue);
        expect(increase.recommendedWeightGrams, 52500);
      },
    );

    test('Epley 1RM applies only to valid weighted rep ranges 1..15', () {
      expect(
        UnitConverter.calculateEstimated1RmGrams(
          exerciseType: ExerciseType.weightedReps,
          weightGrams: 100000,
          reps: 10,
        ),
        133333,
      );
      expect(
        UnitConverter.calculateEstimated1RmGrams(
          exerciseType: ExerciseType.weightedReps,
          weightGrams: 100000,
          reps: 20,
        ),
        isNull,
      );
    });
  });

  group('Phase 10 Backup Export & Transactional Restore', () {
    test(
      'round-trip backup/restore matches and rejects invalid payloads',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final analytics = AnalyticsService(db);
        final backupRepo = BackupRepositoryImpl(db, prRepo, analytics);

        final benchId = ExerciseSeedCatalog.exercises[0].id;
        final w = await workoutRepo.startEmptyWorkout(
          name: 'Backup Verification',
        );
        final we = await workoutRepo.addExerciseToWorkout(
          workoutId: w.workout.id,
          exerciseId: benchId,
        );
        await workoutRepo.updateSet(
          we.sets.first.copyWith(
            weightGrams: () => 95000,
            reps: () => 6,
            isCompleted: true,
          ),
        );
        await workoutRepo.finishWorkout(w.workout.id);

        final jsonBackup = await backupRepo.exportFullJsonBackup();
        final csvOut = await backupRepo.exportWorkoutsCsv();
        expect(csvOut, contains('Backup Verification'));

        // Restore into a second clean DB and verify full match.
        final db2 = AppDatabase(NativeDatabase.memory());
        addTearDown(db2.close);
        final prRepo2 = PersonalRecordRepositoryImpl(db2);
        final workoutRepo2 = WorkoutRepositoryImpl(db2, prRepo2);
        final backupRepo2 = BackupRepositoryImpl(
          db2,
          prRepo2,
          AnalyticsService(db2),
        );

        // Must require confirmation.
        await expectLater(
          () => backupRepo2.importFullJsonBackup(
            jsonBackup,
            confirmedOverwrite: false,
          ),
          throwsA(isA<BackupFailure>()),
        );

        final result = await backupRepo2.importFullJsonBackup(
          jsonBackup,
          confirmedOverwrite: true,
        );
        expect(result.importedRecords['workouts'], 1);

        final restoredDetail = await workoutRepo2.getWorkoutDetail(
          w.workout.id,
        );
        expect(restoredDetail.workout.name, 'Backup Verification');
        expect(restoredDetail.exercises.first.sets.first.weightGrams, 95000);

        // Invalid payloads must fail cleanly and leave DB intact.
        await expectLater(
          () => backupRepo2.importFullJsonBackup(
            '{corrupted json',
            confirmedOverwrite: true,
          ),
          throwsA(isA<BackupFailure>()),
        );

        await expectLater(
          () => backupRepo2.importFullJsonBackup(
            '{"backupVersion": 99, "data": {}}',
            confirmedOverwrite: true,
          ),
          throwsA(isA<BackupFailure>()),
        );

        await expectLater(
          () => backupRepo2.importFullJsonBackup(
            '{"backupVersion": 1, "data": {"userProfiles": [{"id": "a"}, {"id": "a"}], "userSettings": [], "muscleGroups": [], "exercises": [], "routines": [], "workouts": []}}',
            confirmedOverwrite: true,
          ),
          throwsA(isA<BackupFailure>()),
        );

        // Restoring legacy backup JSON missing themeVariant and exerciseMedia
        // normalizes v5 defaults and re-seeds anatomical animation media.
        final decoded = jsonDecode(jsonBackup) as Map<String, dynamic>;
        final data = Map<String, dynamic>.from(decoded['data'] as Map);
        final rawSettings = (data['userSettings'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        for (final s in rawSettings) {
          s.remove('themeVariant');
          s.remove('includeWarmupsInPr');
          s.remove('restTimerEnabled');
        }
        data['userSettings'] = rawSettings;
        data.remove('exerciseMedia');
        decoded['data'] = data;

        await backupRepo2.importFullJsonBackup(
          jsonEncode(decoded),
          confirmedOverwrite: true,
        );
        final settingsRows = await db2.select(db2.userSettings).get();
        expect(settingsRows.single.themeVariant, 'obsidian_orange');
        final mediaRows = await db2.select(db2.exerciseMedia).get();
        expect(mediaRows.length, ExerciseSeedCatalog.exercises.length);
      },
    );

    test('analytics computes unweighted average workout duration and yearly breakdowns', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final analytics = AnalyticsService(db);

      final benchId = ExerciseSeedCatalog.exercises.first.id;
      final w1 = await workoutRepo.startEmptyWorkout(name: 'High Set Day');
      final we1 = await workoutRepo.addExerciseToWorkout(
        workoutId: w1.workout.id,
        exerciseId: benchId,
      );
      // Mark all sets completed on workout 1 (600s).
      for (var i = 0; i < we1.sets.length; i++) {
        await workoutRepo.updateSet(
          we1.sets[i].copyWith(
            weightGrams: () => 80000,
            reps: () => 8,
            isCompleted: true,
          ),
        );
      }
      await workoutRepo.finishWorkout(w1.workout.id);
      await db.customUpdate(
        'UPDATE workouts SET duration_seconds = 600 WHERE id = ?;',
        variables: [drift.Variable.withString(w1.workout.id)],
      );

      final w2 = await workoutRepo.startEmptyWorkout(name: 'Quick Day');
      final we2 = await workoutRepo.addExerciseToWorkout(
        workoutId: w2.workout.id,
        exerciseId: benchId,
      );
      await workoutRepo.updateSet(
        we2.sets.first.copyWith(
          weightGrams: () => 90000,
          reps: () => 5,
          isCompleted: true,
        ),
      );
      await workoutRepo.finishWorkout(w2.workout.id);
      await db.customUpdate(
        'UPDATE workouts SET duration_seconds = 1200 WHERE id = ?;',
        variables: [drift.Variable.withString(w2.workout.id)],
      );

      final stats = await analytics.getDashboardStats(
        range: TimeFilterRange.allTime,
      );
      expect(stats.totalWorkouts, 2);
      // Average per workout = (600 + 1200) / 2 = 900, NOT weighted by set rows.
      expect(stats.averageWorkoutDurationSeconds, 900);

      final yearReport = await analytics.getYearlyReport(
        DateTime.now().year,
        weekStartDay: 7,
      );
      expect(yearReport.totalWorkouts, 2);
      expect(yearReport.totalReps, greaterThanOrEqualTo(2));
      expect(yearReport.muscleDistribution, isNotEmpty);
      expect(yearReport.topExercises, isNotEmpty);
    });

    test(
      'clearAllData removes user records while preserving built-in exercises',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final backupRepo = BackupRepositoryImpl(
          db,
          prRepo,
          AnalyticsService(db),
        );

        final w = await workoutRepo.startEmptyWorkout(name: 'Wipe Test');
        final we = await workoutRepo.addExerciseToWorkout(
          workoutId: w.workout.id,
          exerciseId: ExerciseSeedCatalog.exercises.first.id,
        );
        await workoutRepo.updateSet(
          we.sets.first.copyWith(
            weightGrams: () => 60000,
            reps: () => 10,
            isCompleted: true,
          ),
        );
        await workoutRepo.finishWorkout(w.workout.id);
        expect((await db.select(db.workouts).get()).length, 1);

        await backupRepo.clearAllData();

        expect(await db.select(db.workouts).get(), isEmpty);
        expect(await db.select(db.routines).get(), isEmpty);
        expect(await db.select(db.personalRecords).get(), isEmpty);
        expect(
          (await db.select(db.exercises).get()).length,
          ExerciseSeedCatalog.exercises.length,
        );
      },
    );
  });
}
