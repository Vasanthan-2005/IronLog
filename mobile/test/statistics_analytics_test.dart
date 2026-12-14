import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/core/widgets/analytics_line_chart.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/statistics/statistics_screen.dart';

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

        final benchPrs = await analytics.getExercisePersonalRecords(bench.id);
        expect(benchPrs, isNotEmpty);
      },
    );

    testWidgets(
      'StatisticsScreen renders 1W..All filters, square-grid line charts, PRs, muscle weekly stats & exercise analytics on 360x740',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final bench = ExerciseSeedCatalog.exercises.firstWhere(
          (e) => e.exerciseType == ExerciseType.weightedReps,
        );

        await tester.runAsync(() async {
          final w = await workoutRepo.startEmptyWorkout(name: 'Bench Test');
          final we = await workoutRepo.addExerciseToWorkout(
            workoutId: w.workout.id,
            exerciseId: bench.id,
          );
          await workoutRepo.updateSet(
            we.sets.first.copyWith(
              weightGrams: () => 90000,
              reps: () => 5,
              isCompleted: true,
            ),
          );
          await workoutRepo.updateWorkoutMeta(
            workoutId: w.workout.id,
            durationSeconds: 1800,
          );
          await workoutRepo.finishWorkout(w.workout.id);
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const StatisticsScreen(),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }

        final verticalScrollable = find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first;

        await tester.scrollUntilVisible(
          find.text('1W'),
          250,
          scrollable: verticalScrollable,
        );

        for (final label in ['1W', '1M', '3M', '6M', '1Y', 'All']) {
          expect(find.text(label), findsOneWidget);
        }

        await tester.scrollUntilVisible(
          find.text('Personal Records (PRs)'),
          250,
          scrollable: verticalScrollable,
        );
        expect(find.text('Personal Records (PRs)'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Workout Progress'),
          250,
          scrollable: verticalScrollable,
        );
        expect(find.text('Workout Progress'), findsOneWidget);
        expect(find.byType(AnalyticsGridLineChart), findsWidgets);

        // Switch metric pill inside Workout Progress card.
        await tester.ensureVisible(find.text('Sets'));
        await tester.pump();
        await tester.tap(find.text('Sets'));
        await tester.pump();
        await tester.ensureVisible(find.text('Reps'));
        await tester.pump();
        await tester.tap(find.text('Reps'));
        await tester.pump();

        await tester.scrollUntilVisible(
          find.text('Muscle Group Analytics'),
          250,
          scrollable: verticalScrollable,
        );
        expect(find.text('Muscle Group Analytics'), findsOneWidget);
        expect(find.text('Weekly Volume by Muscle'), findsOneWidget);
        expect(find.text('Most Trained'), findsOneWidget);
        expect(find.text('Undertrained (7d)'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Exercise Analytics'),
          250,
          scrollable: verticalScrollable,
        );
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text('Exercise Analytics'), findsOneWidget);
        expect(find.text('Best Weight'), findsOneWidget);
        expect(find.text('Est. 1RM'), findsWidgets);
        expect(find.text('Recent Historical Performances'), findsOneWidget);

        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );
  });
}
