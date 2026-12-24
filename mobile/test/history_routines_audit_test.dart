// Editing history and routines in the real app: what is shown is what is saved,
// and saving without a change changes nothing.
import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/history/workout_detail_screen.dart';
import 'package:ironlog/features/workouts/active_workout_screen.dart';
import 'package:ironlog/features/workouts/workout_summary_screen.dart';
import 'package:ironlog/main.dart';

final _bench = ExerciseSeedCatalog.exercises.first.id;
final _running = ExerciseSeedCatalog.exercises
    .firstWhere((e) => e.exerciseType.tracksDistance)
    .id;
final _pushUp = ExerciseSeedCatalog.exercises
    .firstWhere((e) => e.exerciseType == ExerciseType.bodyweightReps)
    .id;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late CloudAuthSyncService sync;
  late GoRouter router;
  late WorkoutRepositoryImpl workouts;
  late RoutineRepositoryImpl routines;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    sync = CloudAuthSyncService(db, enableBackgroundTimers: false);
    workouts = WorkoutRepositoryImpl(db, PersonalRecordRepositoryImpl(db));
    routines = RoutineRepositoryImpl(db);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// Seeds, then opens what [seed] returns.
  Future<void> open(
    WidgetTester tester,
    Future<String> Function() seed, {
    Object? extra,
  }) async {
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final location = (await tester.runAsync(seed))!;
    router = createIronLogRouter(initialLocation: '/history');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          cloudAuthSyncServiceProvider.overrideWithValue(sync),
        ],
        child: IronLogApp(routerOverride: router),
      ),
    );
    await settle(tester);
    unawaited(router.push(location, extra: extra));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
    router.dispose();
  }

  Future<T> run<T>(WidgetTester tester, Future<T> Function() f) async =>
      (await tester.runAsync(f)) as T;

  Future<String> finished(
    String exerciseId,
    WorkoutSetEntity Function(WorkoutSetEntity) edit,
  ) async {
    final w = await workouts.startEmptyWorkout(name: 'Session');
    final we = await workouts.addExerciseToWorkout(
      workoutId: w.workout.id,
      exerciseId: exerciseId,
    );
    await workouts.updateSet(edit(we.sets.first).copyWith(isCompleted: true));
    await workouts.finishWorkout(w.workout.id);
    return w.workout.id;
  }

  Finder labelled(String label) => find.widgetWithText(TextField, label);

  group('editing a finished workout', () {
    testWidgets('saving without touching the duration keeps the seconds', (tester) async {
      late String id;
      await open(tester, () async {
        id = await finished(
          _bench,
          (s) => s.copyWith(weightGrams: () => 80000, reps: () => 5),
        );
        await workouts.updateWorkoutMeta(workoutId: id, durationSeconds: 1234);
        return '/history/$id/edit';
      });
      await tester.enterText(labelled('Name'), 'Renamed');
      await tester.enterText(labelled('kg').first, '82,5');
      await tester.tap(find.text('Save'));
      await settle(tester);
      final d = await run(tester, () => workouts.getWorkoutDetail(id));
      expect((d.workout.name, d.workout.durationSeconds), ('Renamed', 1234));
      expect(d.exercises.single.sets.first.weightGrams, 82500);
      await close(tester);
    });

    testWidgets('a distance can be corrected', (tester) async {
      late String id;
      await open(tester, () async {
        id = await finished(
          _running,
          (s) => s.copyWith(
            distanceMm: () => 5000000,
            durationSeconds: () => 1800,
          ),
        );
        return '/history/$id/edit';
      });
      await tester.enterText(labelled('km').first, '6');
      await tester.tap(find.text('Save'));
      await settle(tester);
      final d = await run(tester, () => workouts.getWorkoutDetail(id));
      expect(d.exercises.single.sets.first.distanceMm, 6000000);
      await close(tester);
    });

    testWidgets('the volume shown uses the bodyweight of that day', (tester) async {
      late String id;
      late int volume;
      await open(tester, () async {
        id = await finished(_pushUp, (s) => s.copyWith(reps: () => 10));
        await workouts.updateWorkoutBodyweightSnapshot(id, 80000);
        await db.customStatement(
          'UPDATE user_profiles SET current_weight_grams = 100000',
        );
        volume = (await workouts.getWorkoutDetail(id)).totalVolumeGramReps;
        return '/history/$id/edit';
      });
      expect(find.textContaining('· ${(volume / 1000).round()} kg'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a workout that is gone says so', (tester) async {
      await open(tester, () async => '/history/missing/edit');
      expect(tester.takeException(), isNull);
      expect(find.text('This workout could not be loaded.'), findsOneWidget);
      await close(tester);
    });
  });

  group('records', () {
    testWidgets('a 1RM is a weight, not a weight times grams', (tester) async {
      await open(tester, () async {
        final id = await finished(
          _bench,
          (s) => s.copyWith(weightGrams: () => 100000, reps: () => 5),
        );
        return '/history/$id';
      });
      expect(find.textContaining('100000'), findsNothing);
      expect(find.textContaining('100 kg × 5'), findsWidgets);
      await close(tester);
    });

    testWidgets('a distance record is shown in kilometres', (tester) async {
      tester.view.physicalSize = const Size(420, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final summary = await run(tester, () async {
        final id = await finished(
          _running,
          (s) => s.copyWith(distanceMm: () => 5000000),
        );
        final s = await workouts.getWorkoutSummary(id);
        s.newRecords.removeWhere(
          (r) => r.recordType != PersonalRecordType.greatestDistance,
        );
        return s;
      });
      expect(summary.newRecords, hasLength(1));
      await open(tester, () async => '/workout/summary', extra: summary);
      expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
      expect(find.textContaining('5000000'), findsNothing);
      await close(tester);
    });

    test('a workout opened again shows what changed meanwhile', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          cloudAuthSyncServiceProvider.overrideWithValue(sync),
        ],
      );
      final id = await finished(
        _bench,
        (s) => s.copyWith(weightGrams: () => 80000, reps: () => 5),
      );
      Future<String> visit() async {
        final sub = container.listen(workoutDetailProvider(id), (_, _) {});
        final d = await container.read(workoutDetailProvider(id).future);
        sub.close();
        await pumpEventQueue();
        return d.workout.name;
      }

      expect(await visit(), 'Session');
      // As another device's edit arrives by sync.
      await db.customStatement("UPDATE workouts SET name = 'From my phone'");
      expect(await visit(), 'From my phone');
      container.dispose();
      await db.close();
    });
  });

  group('routine builder', () {
    Future<String> bench(List<RoutineSetEntity> sets) async {
      final ex = await ExerciseRepositoryImpl(db).getExerciseDetail(_bench);
      final r = await routines.createRoutine(name: 'Push');
      await routines.saveRoutineStructure(
        routineId: r.id,
        name: 'Push',
        notes: '',
        exercises: [
          RoutineExerciseEntity(
            id: 're',
            routineId: r.id,
            exerciseId: _bench,
            exercise: ex.exercise,
            sortOrder: 0,
            sets: sets,
          ),
        ],
      );
      return r.id;
    }

    const sets = [
      RoutineSetEntity(
        id: 's1',
        routineExerciseId: 're',
        sortOrder: 0,
        targetWeightGrams: 60000,
        targetReps: 5,
      ),
      RoutineSetEntity(
        id: 's2',
        routineExerciseId: 're',
        sortOrder: 1,
        targetWeightGrams: 70000,
        targetReps: 5,
      ),
    ];

    testWidgets('an exercise note survives the buttons of its card', (tester) async {
      late String id;
      await open(tester, () async => '/routines/${id = await bench(sets)}/edit');
      await tester.enterText(
        find.widgetWithText(TextField, 'Note, for example "pause at the bottom"'),
        'pause',
      );
      await tester.tap(find.byTooltip('More rest').first);
      await tester.pump();
      await tester.tap(find.text('Save'));
      await settle(tester);
      final d = await run(tester, () => routines.getRoutineDetail(id));
      expect(d.exercises.single.notes, 'pause');
      await close(tester);
    });

    testWidgets('fields stay with their set when one is added above', (tester) async {
      await open(tester, () async => '/routines/${await bench(sets)}/edit');
      List<String> weights() => [
        for (final f in tester.widgetList<TextField>(
          find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'kg'),
        ))
          f.controller!.text,
      ];
      expect(weights(), ['60', '70']);
      await tester.tap(find.text('Warm-up'));
      await tester.pump();
      expect(weights(), ['', '60', '70']);
      await tester.tap(find.byTooltip('Remove set').at(1));
      await tester.pump();
      expect(weights(), ['', '70']);
      await close(tester);
    });
  });

  testWidgets('a split day whose routine was deleted can still be started', (tester) async {
    await open(tester, () async {
      final split = await routines.createCustomSplit(
        name: 'My split',
        description: '',
        goal: '',
        days: [
          SplitDayTemplate(
            dayName: 'Bench day',
            notes: '',
            exercises: [SplitExercisePreset(exerciseId: _bench)],
          ),
        ],
      );
      final active = await routines.activateSplit(split.id);
      await routines.deleteRoutine(active.days.single.linkedRoutineId!);
      return '/splits';
    });
    await tester.dragUntilVisible(
      find.text('My split'),
      find.byType(Scrollable).first,
      const Offset(0, -400),
    );
    await settle(tester);
    await tester.tap(find.text('My split').last);
    await settle(tester);
    final start = find.textContaining(RegExp('Start'));
    await tester.tap(start.last);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('naming a new folder does not break the page', (tester) async {
    await open(tester, () async => '/splits');
    router.go('/workouts');
    await settle(tester);
    await tester.tap(find.byIcon(Icons.create_new_folder_outlined).first);
    await settle(tester);
    await tester.enterText(labelled('Folder Name'), 'Mine');
    await tester.tap(find.text('Create'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    final folders = await run(tester, () => routines.watchFolders().first);
    expect(folders.map((f) => f.name), ['Mine']);
    await close(tester);
  });
}
