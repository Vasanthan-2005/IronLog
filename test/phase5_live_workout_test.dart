import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/workouts/active_workout_controller.dart';
import 'package:path/path.dart' as p;

void main() {
  group('Phase 5 Live Workout Engine & Recovery', () {
    test('full workout lifecycle: 3 exercises, superset, warmup, drop set, default sets, timer & app restart recovery', () async {
      final tempDir = await Directory.systemTemp.createTemp('ironlog_live_');
      addTearDown(() => tempDir.delete(recursive: true));
      final dbFile = File(p.join(tempDir.path, 'ironlog_live.sqlite'));

      // 1. Start session with first DB instance.
      var db = AppDatabase(NativeDatabase(dbFile));
      var prRepo = PersonalRecordRepositoryImpl(db);
      var repo = WorkoutRepositoryImpl(db, prRepo);
      final feedback = WorkoutFeedbackService();
      final coordinator = WorkoutInteractionCoordinator(
        workoutRepository: repo,
        feedbackService: feedback,
      );

      final started = await repo.startEmptyWorkout(name: 'Full Gym Sim');
      final ex1Id = ExerciseSeedCatalog.exercises[0].id; // Bench Press
      final ex2Id = ExerciseSeedCatalog.exercises[16].id; // Barbell Row
      final ex3Id = ExerciseSeedCatalog.exercises[34].id; // Lateral Raise

      final we1 = await repo.addExerciseToWorkout(
        workoutId: started.workout.id,
        exerciseId: ex1Id,
      );
      final we2 = await repo.addExerciseToWorkout(
        workoutId: started.workout.id,
        exerciseId: ex2Id,
      );
      final we3 = await repo.addExerciseToWorkout(
        workoutId: started.workout.id,
        exerciseId: ex3Id,
      );

      // Group ex1 and ex2 into a superset.
      await repo.setWorkoutExerciseSuperset(
        workoutExerciseIds: [we1.id, we2.id],
        supersetGroupId: 'ss-bench-row',
      );

      // Configure ex1 warmup + working set (80kg x 8) and ex3 drop sets using default sets.
      await repo.updateSet(
        we1.sets[0].copyWith(
          setType: SetType.warmup,
          weightGrams: () => 40000,
          reps: () => 10,
        ),
      );
      await repo.updateSet(
        we1.sets[1].copyWith(
          weightGrams: () => 80000,
          reps: () => 8,
        ),
      );

      // Trim 3rd default set on ex3 so completing 2 drop sets tests last-set transition rest timer cleanly.
      await repo.deleteSet(we3.sets[2].id);
      await repo.updateSet(
        we3.sets[0].copyWith(
          setType: SetType.dropSet,
          weightGrams: () => 12000,
          reps: () => 12,
        ),
      );
      await repo.updateSet(
        we3.sets[1].copyWith(
          setType: SetType.dropSet,
          weightGrams: () => 8000,
          reps: () => 15,
        ),
      );

      // Complete warm-up set of ex1 (inside superset with ex2) -> should suggest scrolling to ex2 and NOT start rest timer.
      var detail = await repo.getWorkoutDetail(started.workout.id);
      final toggleResult = await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises[0],
        set: detail.exercises[0].sets[0],
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: true,
        defaultRestSeconds: 90,
      );
      expect(toggleResult.scrollToExerciseId, we2.id);

      detail = await repo.getWorkoutDetail(started.workout.id);
      expect(detail.workout.activeTimerDurationSeconds, isNull);

      // Complete first drop set of ex3 (next set is also drop set) -> must NOT auto-start rest timer.
      await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises[2],
        set: detail.exercises[2].sets[0],
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: true,
        defaultRestSeconds: 90,
      );
      detail = await repo.getWorkoutDetail(started.workout.id);
      expect(detail.workout.activeTimerDurationSeconds, isNull);

      // Complete final drop set -> SHOULD start muscle/exercise transition rest timer (other incomplete exercises remain).
      await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises[2],
        set: detail.exercises[2].sets[1],
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: true,
        defaultRestSeconds: 90,
      );
      detail = await repo.getWorkoutDetail(started.workout.id);
      expect(detail.workout.activeTimerDurationSeconds, 150);

      // Also complete working set on ex1.
      await repo.updateSet(
        detail.exercises[0].sets[1].copyWith(
          isCompleted: true,
          completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      );

      // 2. Simulate full process termination and cold app restart!
      await db.close();

      db = AppDatabase(NativeDatabase(dbFile));
      prRepo = PersonalRecordRepositoryImpl(db);
      repo = WorkoutRepositoryImpl(db, prRepo);

      final recovered = await repo.getActiveWorkout();
      expect(recovered, isNotNull);
      expect(recovered!.workout.name, 'Full Gym Sim');
      expect(recovered.exercises.length, 3);
      expect(recovered.exercises[0].supersetGroupId, 'ss-bench-row');
      expect(recovered.exercises[1].supersetGroupId, 'ss-bench-row');
      expect(recovered.exercises[0].sets.length, 3);
      expect(recovered.exercises[0].sets[0].setType, SetType.warmup);
      expect(recovered.exercises[0].sets[2].reps, 8);
      expect(recovered.exercises[2].sets[0].setType, SetType.dropSet);
      expect(recovered.workout.activeTimerDurationSeconds, 150);
      expect(recovered.completedSetCount, 4);

      // 3. Finish workout and verify summary + PRs + cleared active state.
      final summary = await repo.finishWorkout(recovered.workout.id);
      expect(summary.completedSetCount, 4);
      // Volume: warmup (40*10=400kg) + working (80*8=640kg) + drops (12*12=144kg + 8*15=120kg) = 1,304 kg = 1,304,000 gram-reps.
      expect(summary.totalVolumeGramReps, 1304000);
      expect(summary.newRecords, isNotEmpty);

      final activeAfterFinish = await repo.getActiveWorkout();
      expect(activeAfterFinish, isNull);

      await db.close();
    });

    test('unticking a completed set clears active rest timer and honors restTimerEnabled=false', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final prRepo = PersonalRecordRepositoryImpl(db);
      final repo = WorkoutRepositoryImpl(db, prRepo);
      final coordinator = WorkoutInteractionCoordinator(
        workoutRepository: repo,
        feedbackService: WorkoutFeedbackService(),
      );

      final started = await repo.startEmptyWorkout(name: 'Timer Control Test');
      final benchId = ExerciseSeedCatalog.exercises[0].id;
      final we = await repo.addExerciseToWorkout(
        workoutId: started.workout.id,
        exerciseId: benchId,
      );
      await repo.updateSet(
        we.sets.first.copyWith(weightGrams: () => 50000, reps: () => 10),
      );

      // 1. With restTimerEnabled = false, ticking a set does NOT start a rest timer.
      var detail = await repo.getWorkoutDetail(started.workout.id);
      await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises.first,
        set: detail.exercises.first.sets.first,
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: false,
        defaultRestSeconds: 90,
      );
      detail = await repo.getWorkoutDetail(started.workout.id);
      expect(detail.exercises.first.sets.first.isCompleted, isTrue);
      expect(detail.workout.activeTimerDurationSeconds, isNull);

      // Untick set cleanly.
      await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises.first,
        set: detail.exercises.first.sets.first,
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: false,
        defaultRestSeconds: 90,
      );

      // 2. With restTimerEnabled = true:
      //    - Auto mode assigns scientific heavy-compound rest (180s for Barbell Bench Press @ 10 reps)
      //    - Unticking removes active rest timer
      //    - Manual mode respects user-configured rest duration (90s)
      detail = await repo.getWorkoutDetail(started.workout.id);
      await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises.first,
        set: detail.exercises.first.sets.first,
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: true,
        defaultRestSeconds: 90,
      );
      detail = await repo.getWorkoutDetail(started.workout.id);
      expect(detail.workout.activeTimerDurationSeconds, 180);
      expect(detail.workout.activeTimerStartedAtMs, isNotNull);

      await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises.first,
        set: detail.exercises.first.sets.first,
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: true,
        defaultRestSeconds: 90,
      );
      detail = await repo.getWorkoutDetail(started.workout.id);
      expect(detail.exercises.first.sets.first.isCompleted, isFalse);
      expect(detail.workout.activeTimerDurationSeconds, isNull);
      expect(detail.workout.activeTimerStartedAtMs, isNull);

      await repo.updateWorkoutExerciseRest(we.id, 90);
      detail = await repo.getWorkoutDetail(started.workout.id);
      await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises.first,
        set: detail.exercises.first.sets.first,
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: true,
        defaultRestSeconds: 90,
        restTimerMode: RestTimerMode.manual,
      );
      detail = await repo.getWorkoutDetail(started.workout.id);
      expect(detail.workout.activeTimerDurationSeconds, 90);

      await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises.first,
        set: detail.exercises.first.sets.first,
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: true,
        defaultRestSeconds: 90,
        restTimerMode: RestTimerMode.manual,
      );
      detail = await repo.getWorkoutDetail(started.workout.id);
      expect(detail.exercises.first.sets.first.isCompleted, isFalse);
      expect(detail.workout.activeTimerDurationSeconds, isNull);

      // 3. Completing last set of Exercise 1 transitions to Exercise 2 using muscle transition rest.
      final ex2 = await repo.addExerciseToWorkout(
        workoutId: started.workout.id,
        exerciseId: ExerciseSeedCatalog.exercises[16].id,
      );
      for (var idx = 0; idx < we.sets.length - 1; idx++) {
        await repo.updateSet(we.sets[idx].copyWith(isCompleted: true));
      }
      detail = await repo.getWorkoutDetail(started.workout.id);
      await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises.first,
        set: detail.exercises.first.sets.last,
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: true,
        defaultRestSeconds: 90,
        betweenExercisesRestSeconds: 180,
      );
      detail = await repo.getWorkoutDetail(started.workout.id);
      expect(detail.workout.activeTimerDurationSeconds, 180);
      expect(detail.workout.activeTimerExerciseId, '__muscle_transition__');
      expect(ex2.exerciseName, isNotEmpty);
    });

    test('detects live overload encouragement, compares session volume, and persists exercise reorder', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final prRepo = PersonalRecordRepositoryImpl(db);
      final repo = WorkoutRepositoryImpl(db, prRepo);
      final coordinator = WorkoutInteractionCoordinator(
        workoutRepository: repo,
        feedbackService: WorkoutFeedbackService(),
      );

      final benchId = ExerciseSeedCatalog.exercises[0].id;
      final rowId = ExerciseSeedCatalog.exercises[16].id;
      final curlId = ExerciseSeedCatalog.exercises[34].id;

      // Baseline completed session: 1 working set of 60 kg x 8 = 480,000 gram-reps.
      final session1 = await repo.startEmptyWorkout(name: 'Baseline Push');
      final s1We = await repo.addExerciseToWorkout(
        workoutId: session1.workout.id,
        exerciseId: benchId,
      );
      await repo.updateSet(
        s1We.sets.first.copyWith(
          weightGrams: () => 60000,
          reps: () => 8,
          isCompleted: true,
          completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      );
      final summary1 = await repo.finishWorkout(session1.workout.id);
      expect(summary1.totalSessionsCompleted, 1);
      expect(summary1.previousSessionVolumeGramReps, isNull);

      // Session 2: beat weight (70 kg x 8) and test exercise reordering.
      final session2 = await repo.startEmptyWorkout(name: 'Overload Push');
      final we1 = await repo.addExerciseToWorkout(
        workoutId: session2.workout.id,
        exerciseId: benchId,
      );
      final we2 = await repo.addExerciseToWorkout(
        workoutId: session2.workout.id,
        exerciseId: rowId,
      );
      final we3 = await repo.addExerciseToWorkout(
        workoutId: session2.workout.id,
        exerciseId: curlId,
      );

      await repo.updateSet(
        we1.sets.first.copyWith(weightGrams: () => 70000, reps: () => 8),
      );

      final detail = await repo.getWorkoutDetail(session2.workout.id);
      expect(detail.exercises.first.previousBestWeightGrams, 60000);
      expect(detail.exercises.first.previousCompletedSetCount, 1);
      expect(detail.exercises.first.previousSessionVolumeGramReps, 480000);

      final overloadResult = await coordinator.toggleSetCompletion(
        detail: detail,
        exercise: detail.exercises.first,
        set: detail.exercises.first.sets.first,
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: true,
        defaultRestSeconds: 90,
      );
      expect(overloadResult.encouragementMessage, isNotNull);

      // Persist drag-and-drop reorder across workout exercises.
      await repo.reorderWorkoutExercises(session2.workout.id, [
        we3.id,
        we1.id,
        we2.id,
      ]);
      final reordered = await repo.getWorkoutDetail(session2.workout.id);
      expect(reordered.exercises.map((e) => e.id).toList(), [
        we3.id,
        we1.id,
        we2.id,
      ]);
      expect(reordered.exercises.map((e) => e.sortOrder).toList(), [0, 1, 2]);

      final summary2 = await repo.finishWorkout(session2.workout.id);
      expect(summary2.totalSessionsCompleted, 2);
      expect(summary2.previousSessionVolumeGramReps, 480000);
      expect(summary2.totalVolumeGramReps, 560000);
      expect(summary2.totalReps, 8);
      expect(summary2.exercises.length, 3);
    });

    test('keeps same weight across incomplete sets and compares repeat routine sessions', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final exRepo = ExerciseRepositoryImpl(db);
      final routineRepo = RoutineRepositoryImpl(db);
      final prRepo = PersonalRecordRepositoryImpl(db);
      final repo = WorkoutRepositoryImpl(db, prRepo);

      final benchId = ExerciseSeedCatalog.exercises.first.id;
      final benchDetail = await exRepo.getExerciseDetail(benchId);
      final routine = await routineRepo.createRoutine(name: 'Strength Push');
      await routineRepo.saveRoutineStructure(
        routineId: routine.id,
        name: 'Strength Push',
        notes: '',
        exercises: [
          RoutineExerciseEntity(
            id: 're-cascade',
            routineId: routine.id,
            exerciseId: benchId,
            exercise: benchDetail.exercise,
            sortOrder: 0,
            sets: const [
              RoutineSetEntity(
                id: 'rs-1',
                routineExerciseId: 're-cascade',
                sortOrder: 0,
                targetReps: 8,
              ),
              RoutineSetEntity(
                id: 'rs-2',
                routineExerciseId: 're-cascade',
                sortOrder: 1,
                targetReps: 8,
              ),
              RoutineSetEntity(
                id: 'rs-3',
                routineExerciseId: 're-cascade',
                sortOrder: 2,
                targetReps: 8,
              ),
            ],
          ),
        ],
      );

      // First routine session.
      final run1 = await repo.startRoutineWorkout(routine.id);
      final sets1 = run1.exercises.first.sets;
      await repo.updateSetAndCascadeWeight(
        editedSet: sets1[0],
        weightGrams: 50000,
      );
      final afterCascade = await repo.getWorkoutDetail(run1.workout.id);
      expect(
        afterCascade.exercises.first.sets.map((s) => s.weightGrams).toList(),
        [50000, 50000, 50000],
      );
      final addedSet4 = await repo.addSet(run1.exercises.first.id);
      expect(addedSet4.weightGrams, 50000);

      for (final s in afterCascade.exercises.first.sets) {
        await repo.updateSet(s.copyWith(reps: () => 8, isCompleted: true));
      }
      await repo.finishWorkout(run1.workout.id);

      // Second session of the same routine should show prior last sets and routine comparison.
      final run2 = await repo.startRoutineWorkout(routine.id);
      expect(run2.exercises.first.sets.first.previous?.weightGrams, 50000);
      for (final s in run2.exercises.first.sets) {
        await repo.updateSet(
          s.copyWith(
            weightGrams: () => 60000,
            reps: () => 8,
            isCompleted: true,
          ),
        );
      }
      final summary2 = await repo.finishWorkout(run2.workout.id);
      expect(summary2.previousSameRoutine, isNotNull);
      expect(summary2.previousSameRoutine!.previousCompletedSets, 3);
      expect(summary2.totalReps, 24);
    });
  });
}
