// The live workout screen in the real app: what is typed is what is saved.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/features/home/home_screen.dart';
import 'package:ironlog/features/workouts/active_workout_screen.dart';
import 'package:ironlog/main.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late CloudAuthSyncService sync;
  late GoRouter router;
  late WorkoutRepositoryImpl workouts;
  late String workoutId;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    sync = CloudAuthSyncService(db, enableBackgroundTimers: false);
    workouts = WorkoutRepositoryImpl(db, PersonalRecordRepositoryImpl(db));
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// Opens a workout that started [startedMinutesAgo] with one bench press.
  Future<void> open(
    WidgetTester tester, {
    int startedMinutesAgo = 5,
    Future<void> Function()? seed,
  }) async {
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await seed?.call();
      final w = await workouts.startEmptyWorkout(name: 'Push');
      workoutId = w.workout.id;
      await workouts.addExerciseToWorkout(
        workoutId: workoutId,
        exerciseId: ExerciseSeedCatalog.exercises.first.id,
      );
      await workouts.updateWorkoutMeta(
        workoutId: workoutId,
        startedAtMs: DateTime.now()
            .subtract(Duration(minutes: startedMinutesAgo))
            .millisecondsSinceEpoch,
      );
    });
    router = createIronLogRouter(initialLocation: '/workout/active');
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
    expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
    router.dispose();
  }

  Future<WorkoutDetailEntity> detail(WidgetTester tester) async =>
      (await tester.runAsync(() => workouts.getWorkoutDetail(workoutId)))!;

  /// Fields in screen order: the first two are weight and reps of the first set.
  /// The fields of the sets, without the minutes of the warm-up above them.
  Finder field(int i) => find
      .byWidgetPredicate((w) => w is TextField && w.key != const ValueKey('minutes-warmup'))
      .at(i);

  testWidgets('renaming a workout does not freeze its duration', (tester) async {
    await open(tester);
    await tester.tap(find.text('Push'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Push'), 'Push A');
    await tester.tap(find.text('Save'));
    await settle(tester);
    var w = (await detail(tester)).workout;
    expect((w.name, w.durationSeconds), ('Push A', 0));

    // A typed value is an override, and 0 goes back to the clock.
    for (final (minutes, seconds) in [('50', 3000), ('0', 0)]) {
      await tester.tap(find.text('Push A'));
      await settle(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ).at(1),
        minutes,
      );
      await tester.tap(find.text('Save'));
      await settle(tester);
      w = (await detail(tester)).workout;
      expect(w.durationSeconds, seconds);
    }
    await close(tester);
  });

  testWidgets('a decimal comma is a decimal point', (tester) async {
    await open(tester);
    await tester.enterText(field(0), '82,5');
    await settle(tester);
    expect(
      (await detail(tester)).exercises.single.sets.first.weightGrams,
      82500,
    );
    await close(tester);
  });

  testWidgets('ticking a set does not change its weight in pounds', (tester) async {
    await open(
      tester,
      seed: () async {
        await db.customStatement("UPDATE user_settings SET weight_unit = 'lb'");
      },
    );
    await tester.runAsync(() async {
      final d = await workouts.getWorkoutDetail(workoutId);
      await workouts.updateSet(
        d.exercises.single.sets.first.copyWith(
          weightGrams: () => 82501,
          reps: () => 5,
        ),
      );
    });
    await settle(tester);
    await tester.tap(find.byIcon(Icons.check).first);
    await settle(tester);
    final set = (await detail(tester)).exercises.single.sets.first;
    expect((set.isCompleted, set.weightGrams), (true, 82501));
    await close(tester);
  });

  testWidgets('minimising a workout opened directly leads home', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Minimize Workout'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(HomeScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('leaving while a set is being saved is safe', (tester) async {
    await open(
      tester,
      seed: () async {
        final w = await workouts.startEmptyWorkout();
        final we = await workouts.addExerciseToWorkout(
          workoutId: w.workout.id,
          exerciseId: ExerciseSeedCatalog.exercises.first.id,
        );
        await workouts.updateSet(
          we.sets.first.copyWith(
            weightGrams: () => 40000,
            reps: () => 5,
            isCompleted: true,
          ),
        );
        await workouts.finishWorkout(w.workout.id);
      },
    );
    await tester.enterText(field(0), '60');
    await settle(tester);
    // Ticked and left before the database answers.
    await tester.tap(find.byIcon(Icons.check).first);
    router.go('/home');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('a second passing does not rebuild the exercise list', (tester) async {
    await open(tester);
    var fields = 0;
    var total = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      total++;
      if (element.widget is TextField) fields++;
    };
    try {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
    printOnFailure('5 seconds: $total rebuilds, $fields of text fields');
    expect(fields, 0);
    debugPrint('5 seconds: $total widget rebuilds');
    await close(tester);
  });
}
