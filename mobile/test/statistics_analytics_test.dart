import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

void main() {
  group('Hevy-Inspired Statistics & Analytics Suite', () {
    test(
      'AnalyticsService computes PRs, series metrics, previous-period deltas, weekly muscle stats, and undertrained muscles',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final analytics = AnalyticsService(db);

        final bench = ExerciseSeedCatalog.exercises.firstWhere(
          (e) => e.exerciseType == ExerciseType.weightedReps,
        );
        final row = ExerciseSeedCatalog.exercises.firstWhere(
          (e) =>
              e.exerciseType == ExerciseType.weightedReps &&
              e.primaryMuscleId != bench.primaryMuscleId,
        );

        final w1 = await workoutRepo.startEmptyWorkout(name: 'Upper Push');
        final we1 = await workoutRepo.addExerciseToWorkout(
          workoutId: w1.workout.id,
          exerciseId: bench.id,
        );
        final s1b = await workoutRepo.addSet(we1.id);
        await workoutRepo.updateSet(
          we1.sets.first.copyWith(
            weightGrams: () => 80000,
            reps: () => 8,
            isCompleted: true,
          ),
        );
        await workoutRepo.updateSet(
          s1b.copyWith(
            weightGrams: () => 85000,
            reps: () => 6,
            isCompleted: true,
          ),
        );
        await workoutRepo.updateWorkoutMeta(
          workoutId: w1.workout.id,
          durationSeconds: 2400,
        );
        await workoutRepo.finishWorkout(w1.workout.id);

        final w2 = await workoutRepo.startEmptyWorkout(name: 'Upper Pull');
        final we2 = await workoutRepo.addExerciseToWorkout(
          workoutId: w2.workout.id,
          exerciseId: row.id,
        );
        final s2b = await workoutRepo.addSet(we2.id);
        await workoutRepo.updateSet(
          we2.sets.first.copyWith(
            weightGrams: () => 70000,
            reps: () => 10,
            isCompleted: true,
          ),
        );
        await workoutRepo.updateSet(
          s2b.copyWith(
            weightGrams: () => 75000,
            reps: () => 8,
            isCompleted: true,
          ),
        );
        await workoutRepo.updateWorkoutMeta(
          workoutId: w2.workout.id,
          durationSeconds: 2100,
        );
        await workoutRepo.finishWorkout(w2.workout.id);

        final stats = await analytics.getDashboardStats(
          range: TimeFilterRange.thirtyDays,
        );
        expect(stats.totalWorkouts, 2);
        expect(stats.totalCompletedSets, 4);
        expect(stats.totalReps, 32);
        expect(stats.volumeSeries.length, 2);
        expect(stats.setsSeries.length, 2);
        expect(stats.repsSeries.length, 2);
        expect(stats.durationSeries.length, 2);
        expect(stats.prCountInRange, greaterThan(0));
        expect(stats.recentRecords, isNotEmpty);
        expect(stats.weeklyMuscleStats, isNotEmpty);
        expect(stats.frequentlyTrainedMuscles, isNotEmpty);
        // Legs/calves/core weren't trained, so undertrained muscles list is non-empty.
        expect(stats.undertrainedMuscles, isNotEmpty);
        expect(
          stats.undertrainedMuscles.any((m) => m.weeklySetCount == 0),
          isTrue,
        );

        final benchPrs = await (db.select(db.personalRecords)..where((r) => r.exerciseId.equals(bench.id))).get();
        expect(benchPrs, isNotEmpty);
      },
    );
  });
}
