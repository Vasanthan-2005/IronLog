import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/measurement_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

void main() {
  group('Phase 6, 7 & 8 PR Recalculation, Analytics & Body Tracking', () {
    test('PR engine excludes warmups, handles edits/deletes transactionally, and avoids duplicate PRs', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final benchId = ExerciseSeedCatalog.exercises[0].id;

      // Workout 1: 80 kg x 5 (80,000 g x 5).
      final w1 = await workoutRepo.startEmptyWorkout(name: 'Day 1');
      final we1 = await workoutRepo.addExerciseToWorkout(
        workoutId: w1.workout.id,
        exerciseId: benchId,
      );
      await workoutRepo.updateSet(
        we1.sets.first.copyWith(
          weightGrams: () => 80000,
          reps: () => 5,
          isCompleted: true,
        ),
      );
      await workoutRepo.finishWorkout(w1.workout.id);

      // Workout 2: warmup 120kg (excluded!) + working 90 kg x 3.
      final w2 = await workoutRepo.startEmptyWorkout(name: 'Day 2');
      final we2 = await workoutRepo.addExerciseToWorkout(
        workoutId: w2.workout.id,
        exerciseId: benchId,
      );
      final w2s2 = await workoutRepo.addSet(we2.id);
      await workoutRepo.updateSet(
        we2.sets.first.copyWith(
          setType: SetType.warmup,
          weightGrams: () => 120000,
          reps: () => 1,
          isCompleted: true,
        ),
      );
      await workoutRepo.updateSet(
        w2s2.copyWith(
          weightGrams: () => 90000,
          reps: () => 3,
          isCompleted: true,
        ),
      );
      await workoutRepo.finishWorkout(w2.workout.id);

      var prs = await prRepo.getRecordsForExercise(benchId);
      final maxWeightBefore = prs
          .where((p) => p.recordType == PersonalRecordType.heaviestWeight)
          .map((p) => p.valuePrimary)
          .reduce((a, b) => a > b ? a : b);
      expect(maxWeightBefore, 90000);

      // Duplicating Day 2 must NOT create duplicate equal PR records.
      final beforeCount = prs.length;
      await workoutRepo.duplicateCompletedWorkout(w2.workout.id);
      prs = await prRepo.getRecordsForExercise(benchId);
      expect(prs.length, beforeCount);

      // Deleting Day 2 & its copy must restore 80,000 g as the top PR.
      final completed = await workoutRepo
          .watchCompletedWorkouts(const WorkoutHistoryFilter())
          .first;
      for (final w in completed.where((w) => w.id != w1.workout.id)) {
        await workoutRepo.deleteCompletedWorkout(w.id);
      }

      prs = await prRepo.getRecordsForExercise(benchId);
      final maxWeightAfterDelete = prs
          .where((p) => p.recordType == PersonalRecordType.heaviestWeight)
          .map((p) => p.valuePrimary)
          .reduce((a, b) => a > b ? a : b);
      expect(maxWeightAfterDelete, 80000);
    });

    test(
      'analytics aggregates match manual calculations and handle empty DB',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        final analytics = AnalyticsService(db);
        final emptyStats = await analytics.getDashboardStats(
          range: TimeFilterRange.allTime,
        );
        expect(emptyStats.totalWorkouts, 0);
        expect(emptyStats.totalVolumeGramReps, 0);

        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final benchId = ExerciseSeedCatalog.exercises[0].id;
        final plankId = ExerciseSeedCatalog.exercises
            .firstWhere((e) => e.exerciseType == ExerciseType.duration)
            .id;

        // Session: Bench 100kg x 5 (500kg = 500,000 g-reps) + Plank 60s (0 tonnage).
        final w = await workoutRepo.startEmptyWorkout(name: 'Calc Check');
        final weBench = await workoutRepo.addExerciseToWorkout(
          workoutId: w.workout.id,
          exerciseId: benchId,
        );
        final wePlank = await workoutRepo.addExerciseToWorkout(
          workoutId: w.workout.id,
          exerciseId: plankId,
        );
        await workoutRepo.updateSet(
          weBench.sets.first.copyWith(
            weightGrams: () => 100000,
            reps: () => 5,
            isCompleted: true,
          ),
        );
        await workoutRepo.updateSet(
          wePlank.sets.first.copyWith(
            durationSeconds: () => 60,
            isCompleted: true,
          ),
        );
        await workoutRepo.updateWorkoutMeta(
          workoutId: w.workout.id,
          durationSeconds: 1800,
        );
        await workoutRepo.finishWorkout(w.workout.id);

        final stats = await analytics.getDashboardStats(
          range: TimeFilterRange.allTime,
        );
        expect(stats.totalWorkouts, 1);
        expect(stats.totalCompletedSets, 2);
        expect(stats.totalReps, 5);
        expect(stats.totalVolumeGramReps, 500000);
        expect(stats.averageWorkoutDurationSeconds, 1800);
      },
    );

    test('partial body measurements persist and deleting measurement preserves progress photos', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final mRepo = MeasurementRepositoryImpl(db);
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final savedM = await mRepo.saveMeasurement(
        BodyMeasurementEntity(
          id: '',
          measuredAtMs: now,
          bodyWeightGrams: 76500,
          createdAtMs: now,
          updatedAtMs: now,
        ),
      );
      expect(savedM.bodyWeightGrams, 76500);
      expect(savedM.waistMm, isNull);

      final photo = await mRepo.savePhoto(
        ProgressPhotoEntity(
          id: '',
          measurementId: savedM.id,
          takenAtMs: now,
          filePath: '/nonexistent/path/photo.jpg',
          createdAtMs: now,
          updatedAtMs: now,
        ),
      );

      await mRepo.deleteMeasurement(savedM.id);
      final photos = await mRepo.watchPhotos().first;
      expect(photos.length, 1);
      expect(photos.first.id, photo.id);
      expect(photos.first.measurementId, isNull);

      // Deleting photo record when file is missing on disk must succeed safely.
      await mRepo.deletePhoto(photo.id);
      expect(await mRepo.watchPhotos().first, isEmpty);
    });
  });
}
