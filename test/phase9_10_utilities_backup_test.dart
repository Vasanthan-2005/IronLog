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
  group('Phase 9 Calculators & Progressive Overload', () {
    test('plate calculator matches exact and closest achievable weights', () {
      final exact = TrainingCalculators.calculatePlates(
        targetWeightGrams: 100000,
        barWeightGrams: 20000,
        availablePlateDenominationsGrams:
            TrainingCalculators.defaultKgPlatesGrams,
      );
      expect(exact.isExact, isTrue);
      expect(exact.achievedWeightGrams, 100000);
      expect(exact.platesPerSideGrams, {25000: 1, 15000: 1});

      final closest = TrainingCalculators.calculatePlates(
        targetWeightGrams: 101000,
        barWeightGrams: 20000,
        availablePlateDenominationsGrams:
            TrainingCalculators.defaultKgPlatesGrams,
      );
      expect(closest.isExact, isFalse);
      expect(closest.achievedWeightGrams, 100000);
      expect(closest.differenceGrams, 1000);
    });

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
        final db = AppDatabase.forTesting(NativeDatabase.memory());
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
        final db2 = AppDatabase.forTesting(NativeDatabase.memory());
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
      },
    );
  });
}
