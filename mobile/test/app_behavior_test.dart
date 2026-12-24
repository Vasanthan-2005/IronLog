import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/features/home/home_screen.dart';
import 'package:ironlog/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:ironlog/features/workouts/active_workout_screen.dart';

import 'support/open_app.dart';

/// What went wrong before and must not come back.
void main() {
  final bench = ExerciseSeedCatalog.exercises.firstWhere((e) => e.name == 'Barbell Bench Press').id;
  final squat = ExerciseSeedCatalog.exercises.firstWhere((e) => e.name == 'Barbell Back Squat').id;
  late OpenApp app;
  late WorkoutRepositoryImpl workouts;
  late RoutineRepositoryImpl routines;

  setUp(() {
    app = OpenApp();
    workouts = WorkoutRepositoryImpl(app.db, PersonalRecordRepositoryImpl(app.db));
    routines = RoutineRepositoryImpl(app.db);
  });

  Future<int> activeWorkouts() async =>
      (await app.db.select(app.db.workouts).get()).where((w) => w.status == 'in_progress').length;

  /// A routine with one set of 8 to 12 bench presses.
  Future<String> pushRoutine() async {
    final exercise = await ExerciseRepositoryImpl(app.db).getExerciseDetail(bench);
    final routine = await routines.createRoutine(name: 'Push');
    await routines.saveRoutineStructure(
      routineId: routine.id,
      name: 'Push',
      notes: '',
      exercises: [
        RoutineExerciseEntity(
          id: 're',
          routineId: routine.id,
          exerciseId: bench,
          exercise: exercise.exercise,
          sortOrder: 0,
          sets: const [
            RoutineSetEntity(
              id: 's',
              routineExerciseId: 're',
              sortOrder: 0,
              targetWeightGrams: 60000,
              minReps: 8,
              maxReps: 12,
              restSeconds: 150,
            ),
          ],
        ),
      ],
    );
    return routine.id;
  }

  testWidgets('two quick taps start one workout', (tester) async {
    await app.open(tester, '/home');
    final start = find.text('Start Empty Workout');
    await tester.tap(start);
    await tester.tap(start, warnIfMissed: false);
    await app.settle(tester);
    expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
    expect(await app.run(tester, activeWorkouts), 1);
    await app.close(tester);
  });

  testWidgets('the summary without a workout leads home', (tester) async {
    await app.open(tester, '/history');
    app.router.go('/workout/summary');
    await app.settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(HomeScreen), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('an archived routine can be brought back', (tester) async {
    await app.open(
      tester,
      '/workouts',
      size: const Size(400, 1600),
      seed: () async => routines.archiveRoutine(await pushRoutine()),
    );
    expect(find.text('Push'), findsNothing);
    await app.tap(tester, find.text('Archived Routines'));
    await app.tap(tester, find.text('Restore'));
    final shown = await app.run(tester, () => routines.watchRoutines().first);
    expect(shown.map((r) => r.name), contains('Push'));
    await app.close(tester);
  });

  testWidgets('large text cuts no number of a routine or workout', (tester) async {
    await tester.runAsync(loadPhoneFonts);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    void expectWhole(List<String> numbers) {
      final fields = tester.stateList<EditableTextState>(find.byType(EditableText));
      for (final number in numbers) {
        final field = fields.firstWhere((f) => f.textEditingValue.text == number);
        expect(field.renderEditable.maxScrollExtent, 0, reason: '$number is cut off');
      }
    }

    late String id;
    await app.open(
      tester,
      '/home',
      size: const Size(360, 1200),
      seed: () async {
        id = await pushRoutine();
        final routine = await routines.getRoutineDetail(id);
        final exercise = routine.exercises.single;
        await routines.saveRoutineStructure(
          routineId: id,
          name: 'Push',
          notes: '',
          exercises: [
            exercise.copyWith(sets: [exercise.sets.single.copyWith(targetWeightGrams: () => 142500)]),
          ],
        );
      },
    );
    unawaited(app.router.push('/routines/$id/edit'));
    await app.settle(tester);
    expectWhole(['142.5', '8-12']);
    app.router.pop();
    await app.settle(tester);

    unawaited(app.router.push('/routines/$id'));
    await app.settle(tester);
    await app.tap(tester, find.text('Start Workout'));
    expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
    expectWhole(['142.5']);
    await app.close(tester);
  });

  test('updating a routine from a workout keeps its ranges and rests', () async {
    final id = await pushRoutine();
    final started = await workouts.startRoutineWorkout(id);
    await workouts.updateSet(
      started.exercises.single.sets.single.copyWith(weightGrams: () => 65000, reps: () => 11, isCompleted: true),
    );
    await workouts.finishWorkout(started.workout.id);
    await workouts.updateRoutineFromWorkout(routineId: id, workoutId: started.workout.id);
    final set = (await routines.getRoutineDetail(id)).exercises.single.sets.single;
    expect(set.targetWeightGrams, 65000);
    expect((set.minReps, set.maxReps, set.restSeconds), (8, 12, 150));
    await app.db.close();
  });

  test('replacing an exercise leaves the lifted sets where they were lifted', () async {
    final started = await workouts.startEmptyWorkout();
    final entry = await workouts.addExerciseToWorkout(workoutId: started.workout.id, exerciseId: bench);
    await workouts.addSet(entry.id);
    await workouts.updateSet(entry.sets.first.copyWith(weightGrams: () => 80000, reps: () => 5, isCompleted: true));
    await workouts.replaceWorkoutExercise(workoutExerciseId: entry.id, newExerciseId: squat);
    final detail = await workouts.getWorkoutDetail(started.workout.id);
    expect(detail.exercises.map((e) => e.exerciseId), [bench, squat]);
    expect(detail.exercises.first.sets.single.weightGrams, 80000);
    expect(detail.exercises.last.sets.where((s) => s.isCompleted), isEmpty);
    await app.db.close();
  });

  testWidgets('food typed with a comma is saved, and a deleted food comes back', (tester) async {
    final food = NutritionRepositoryImpl(app.db);
    final now = DateTime.now();
    Future<DailyNutritionSummary> today() => food.getDailySummary(nutritionDateKey(now));
    await app.open(tester, '/nutrition', size: const Size(400, 1800));
    expect(find.byType(NutritionDashboardScreen), findsOneWidget);

    await app.tap(tester, find.text('Add Food'));
    await app.tap(tester, find.text('By Hand'));
    Finder field(String label) => find.widgetWithText(TextFormField, label);
    await tester.enterText(field('Name'), 'Soup');
    await tester.enterText(field('Amount'), '1,5');
    await tester.enterText(field('Calories (kcal)'), '210');
    await tester.enterText(field('Protein (g)'), '7,5');
    await app.tap(tester, find.text('Save'));
    var entry = (await app.run(tester, today)).entries.single;
    expect((entry.foodName, entry.quantity, entry.proteinGrams, entry.caloriesKcal), ('Soup', 1.5, 7.5, 210));

    await app.tap(tester, find.byTooltip('Delete Soup'));
    expect((await app.run(tester, today)).entries, isEmpty);
    await tester.tap(find.text('Undo'));
    await app.settle(tester);
    entry = (await app.run(tester, today)).entries.single;
    expect((entry.foodName, entry.proteinGrams), ('Soup', 7.5));
    await app.close(tester);
  });
}
