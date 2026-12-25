// Warm-up/cool-down, exercise catalogue, cardio and sports, calendar, and the
// upgrade of an existing installation.
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/workout_calendar_widget.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/activity_repository_impl.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/backup_repository_impl.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';
import 'package:ironlog/features/activities/activity_detail_screen.dart';
import 'package:ironlog/features/activities/activity_form_screen.dart';
import 'package:ironlog/features/activities/activity_picker_screen.dart';
import 'package:path/path.dart' as p;

WorkoutRepositoryImpl _workouts(AppDatabase db) => WorkoutRepositoryImpl(db, PersonalRecordRepositoryImpl(db));

BackupRepositoryImpl _backup(AppDatabase db) =>
    BackupRepositoryImpl(db, PersonalRecordRepositoryImpl(db), AnalyticsService(db));

WorkoutPhaseActivityEntity _phase(String workoutId, WorkoutPhase phase, String name, {String id = ''}) =>
    WorkoutPhaseActivityEntity(id: id, workoutId: workoutId, phase: phase, name: name, durationSeconds: 120);

/// Just finished, or some time on [day].
ActivityLogEntity _activity(ActivityType type, {String name = '', DateTime? day, int seconds = 1800, int? meters}) =>
    ActivityLogEntity(
      id: '',
      type: type,
      name: name,
      startedAtMs: DateTime.now().subtract(Duration(seconds: seconds)).millisecondsSinceEpoch,
      hasStartTime: day == null,
      dateKey: day == null ? '' : day.toIso8601String().substring(0, 10),
      durationSeconds: seconds,
      distanceMeters: meters,
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('an installed version 14 upgrades without losing anything', () async {
    final dir = Directory.systemTemp.createTempSync('ironlog_v14_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File(p.join(dir.path, 'db.sqlite'));
    var db = AppDatabase(NativeDatabase(file));
    final id = (await _workouts(db).startEmptyWorkout(name: 'Old one')).workout.id;
    await _workouts(db).addExerciseToWorkout(workoutId: id, exerciseId: ExerciseSeedCatalog.exercises.first.id);
    await _workouts(db).finishWorkout(id);
    await db.customStatement('UPDATE workouts SET warmup_minutes = 8, cooldown_minutes = 5;');
    for (final t in ['workout_phase_activities', 'activity_logs', 'sync_shadow']) {
      await db.customStatement('DROP TABLE $t;');
    }
    for (final c in ['pull_cursor_ms', 'last_pull_at_ms', 'restore_pending']) {
      await db.customStatement('ALTER TABLE sync_metadata DROP COLUMN $c;');
    }
    await db.customStatement(
      "DELETE FROM exercises WHERE id >= '10000000-0000-4000-8000-000000000300' AND is_custom = 0;",
    );
    await db.customStatement('PRAGMA user_version = 14;');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final detail = await _workouts(db).getWorkoutDetail(id);
    expect(detail.workout.name, 'Old one');
    expect(detail.exercises, hasLength(1));
    expect(detail.warmupActivities.single.durationSeconds, 480);
    expect(detail.cooldownActivities.single.durationSeconds, 300);
    expect(await db.select(db.exercises).get(), hasLength(ExerciseSeedCatalog.exercises.length));
    final activities = ActivityRepositoryImpl(db);
    expect(await activities.watchActivities().first, isEmpty);
    await activities.saveActivity(_activity(ActivityType.running, meters: 5000));
    expect((await activities.watchActivities().first).single.distanceMeters, 5000);
  });

  test('warm-up and warm-down are only a time, each on its own', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _workouts(db);
    final id = (await repo.startEmptyWorkout()).workout.id;
    await repo.setPhaseMinutes(id, WorkoutPhase.warmup, 10);
    await repo.setPhaseMinutes(id, WorkoutPhase.cooldown, 5);
    await repo.setPhaseMinutes(id, WorkoutPhase.warmup, 12);
    var d = await repo.getWorkoutDetail(id);
    expect(d.exercises, isEmpty);
    expect((d.workout.warmupMinutes, d.workout.cooldownMinutes), (12, 5));
    expect(d.warmupActivities, hasLength(1));

    await repo.setPhaseMinutes(id, WorkoutPhase.warmup, 0);
    d = await repo.getWorkoutDetail(id);
    expect(d.warmupActivities, isEmpty);
    expect((d.workout.warmupMinutes, d.workout.cooldownMinutes), (0, 5));
  });

  test('named warm-up activities of older workouts count, and a new time keeps their names', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _workouts(db);
    final id = (await repo.startEmptyWorkout()).workout.id;
    for (final name in ['Bike', 'Rowing', 'Arms']) {
      await repo.savePhaseActivity(_phase(id, WorkoutPhase.warmup, name)); // two minutes each
    }
    var d = await repo.getWorkoutDetail(id);
    expect(d.warmupActivities.map((a) => a.name), ['Bike', 'Rowing', 'Arms']);
    expect(d.workout.warmupMinutes, 6);

    final first = d.warmupActivities.first.id;
    await repo.setPhaseMinutes(id, WorkoutPhase.warmup, 8);
    d = await repo.getWorkoutDetail(id);
    expect(d.workout.warmupMinutes, 8);
    expect(d.warmupActivities.single.id, first);
    expect(d.warmupActivities.single.name, 'Warm-up');
    expect(d.warmupActivities.single.notes, 'Bike, Rowing, Arms');
    await repo.setPhaseMinutes(id, WorkoutPhase.warmup, 9);
    expect((await repo.getWorkoutDetail(id)).warmupActivities.single.notes, 'Bike, Rowing, Arms');
  });

  group('exercise catalogue', () {
    test('has no duplicates, and a calculation for every entry', () {
      final names = [
        for (final e in ExerciseSeedCatalog.exercises) e.name.toLowerCase().replaceAll(RegExp('[^a-z]'), ''),
      ];
      expect(names.toSet(), hasLength(names.length));
      expect({for (final e in ExerciseSeedCatalog.exercises) e.id}, hasLength(names.length));
      for (final e in ExerciseSeedCatalog.exercises) {
        expect(ExerciseCalculationEngine.builtInProfilesById.containsKey(e.id), isTrue, reason: e.name);
      }
    });

    test('finds every requested exercise by its usual name', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = ExerciseRepositoryImpl(db);
      for (final q in [
        'barbell bench press',
        'incline dumbbell press',
        'decline bench press',
        'cable fly',
        'pec deck',
        'chest press machine',
        'lat pulldown',
        'seated cable row',
        'chest supported row',
        't-bar row',
        'hyperextension',
        'back extension',
        'straight arm pulldown',
        'shoulder press machine',
        'dumbbell shoulder press',
        'lateral raises',
        'front raises',
        'reverse pec deck',
        'face pulls',
        'preacher curls',
        'hammer curls',
        'cable curls',
        'concentration curls',
        'triceps pushdown',
        'overhead cable triceps extension',
        'skull crushers',
        'wrist curls',
        'reverse wrist curls',
        'behind the back wrist curls',
        'reverse curls',
        'forearm roller',
        'forearm training machine',
        'wrist curl machine',
        'leg press',
        'hack squat',
        'leg extension',
        'leg curl',
        'seated leg curl',
        'standing calf raises',
        'seated calf raises',
        'hip thrust',
        'glute kickback',
        'cable crunch',
        'hanging leg raises',
        'ab crunch machine',
        'planks',
        'russian twists',
        'ab wheel',
      ]) {
        final found = await repo.watchExercises(ExerciseFilter(query: q)).first;
        expect(found, isNotEmpty, reason: q);
      }
      expect(
        (await repo.watchExercises(const ExerciseFilter(query: 'wrist curl machine')).first).first.name,
        'Wrist Curl Machine',
      );
      final all = await repo.watchExercises(const ExerciseFilter()).first;
      expect(all.where((e) => e.name == 'Warm Up' || e.name == 'Walking'), isEmpty);
    });
  });

  test('cardio and sports are validated and keep only fitting fields', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = ActivityRepositoryImpl(db);
    final run = await repo.saveActivity(_activity(ActivityType.running, meters: 5000));
    expect((run.name, run.paceSecondsPerKm), ('Running', 360));
    expect((await repo.saveActivity(_activity(ActivityType.badminton, meters: 900))).distanceMeters, isNull);
    await expectLater(repo.saveActivity(_activity(ActivityType.otherSport)), throwsA(isA<ValidationFailure>()));
    await expectLater(
      repo.saveActivity(_activity(ActivityType.running, seconds: 0)),
      throwsA(isA<ValidationFailure>()),
    );
    expect((await repo.saveActivity(_activity(ActivityType.otherSport, name: 'Kabaddi'))).kind, ActivityKind.sport);
    await repo.deleteActivity(run.id);
    expect(await repo.watchActivities().first, hasLength(2));
    expect(await _workouts(db).getActiveWorkout(), isNull);
  });

  test('a backup file contains activities and both workout sections', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = _workouts(db);
    final id = (await repo.startEmptyWorkout()).workout.id;
    await repo.savePhaseActivity(_phase(id, WorkoutPhase.warmup, 'Bike'));
    await repo.addExerciseToWorkout(workoutId: id, exerciseId: ExerciseSeedCatalog.exercises.first.id);
    await repo.finishWorkout(id);
    await ActivityRepositoryImpl(db).saveActivity(_activity(ActivityType.tennis));
    final json = await _backup(db).exportFullJsonBackup();
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await _backup(other).importFullJsonBackup(json, confirmedOverwrite: true);
    expect((await _workouts(other).getWorkoutDetail(id)).warmupActivities.single.name, 'Bike');
    expect((await ActivityRepositoryImpl(other).watchActivities().first).single.type, ActivityType.tennis);
  });

  group('screens', () {
    late AppDatabase db;
    late CloudAuthSyncService sync;

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    Future<void> open(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => home),
          GoRoute(path: '/activities/log', builder: (_, _) => const ActivityPickerScreen()),
          GoRoute(
            path: '/activities/log/:type',
            builder: (_, s) => ActivityFormScreen(type: ActivityType.byId(s.pathParameters['type']!)!),
          ),
          GoRoute(
            path: '/activities/:id',
            builder: (_, s) => ActivityDetailScreen(activityId: s.pathParameters['id']!),
          ),
          GoRoute(
            path: '/history/:id',
            builder: (_, s) => Scaffold(body: Text('workout ${s.pathParameters['id']}')),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db), cloudAuthSyncServiceProvider.overrideWithValue(sync)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await settle(tester);
    }

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      sync = CloudAuthSyncService(db, enableBackgroundTimers: false);
    });

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(db.close);
    }

    testWidgets('the form offers fields that fit the activity and saves it', (tester) async {
      await open(
        tester,
        Builder(
          builder: (context) => TextButton(onPressed: () => context.push('/activities/log'), child: const Text('log')),
        ),
      );
      await tester.tap(find.text('log'));
      await settle(tester);
      await tester.tap(find.widgetWithText(InkWell, 'Running'));
      await settle(tester);
      expect(find.byKey(const ValueKey('activity-distance')), findsOneWidget);
      expect(find.textContaining('Reps'), findsNothing);
      await tester.tap(find.text('Change'));
      await settle(tester);
      await tester.enterText(find.byKey(const ValueKey('activity-search')), 'badminton');
      await settle(tester);
      await tester.tap(find.widgetWithText(InkWell, 'Badminton'));
      await settle(tester);
      expect(find.byKey(const ValueKey('activity-distance')), findsNothing);
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      expect(find.text('Enter how long it took.'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('activity-minutes')), '45');
      await tester.tap(find.byKey(const ValueKey('activity-more')));
      await settle(tester);
      await tester.enterText(find.byKey(const ValueKey('activity-calories')), '300');
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      expect(find.byType(ActivityFormScreen), findsNothing);
      final saved = await tester.runAsync(() => ActivityRepositoryImpl(db).watchActivities().first);
      expect(
        (saved!.single.type, saved.single.durationSeconds, saved.single.caloriesKcal),
        (ActivityType.badminton, 2700, 300),
      );
      await close(tester);
    });

    testWidgets('the calendar colours each kind, shows all of a day, and opens an entry', (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      late String workoutId;
      await tester.runAsync(() async {
        final repo = _workouts(db);
        workoutId = (await repo.startEmptyWorkout(name: 'Leg day')).workout.id;
        await repo.addExerciseToWorkout(workoutId: workoutId, exerciseId: ExerciseSeedCatalog.exercises.first.id);
        await repo.finishWorkout(workoutId);
        final activities = ActivityRepositoryImpl(db);
        await activities.saveActivity(_activity(ActivityType.running, name: 'Lunch run', day: today));
        await activities.saveActivity(_activity(ActivityType.badminton, name: 'Club night', day: today));
      });
      await open(tester, const GymCalendarScreen());
      for (final label in ['1 gym day', '1 cardio day', '1 sport day']) {
        expect(find.text(label), findsWidgets, reason: 'legend: $label');
      }
      final cell = find.byKey(ValueKey('gym_cal_day_${now.year}_${now.month}_${now.day}'));
      await tester.ensureVisible(cell);
      final box =
          tester
                  .widget<AnimatedContainer>(find.descendant(of: cell, matching: find.byType(AnimatedContainer)).first)
                  .decoration!
              as BoxDecoration;
      expect(box.gradient!.colors.toSet(), {AppColors.gym, AppColors.cardio, AppColors.sport});
      // Today is selected when the calendar opens; tapping it closes and opens the day.
      await tester.tap(cell);
      await settle(tester);
      expect(find.byType(TrainingDayCard), findsNothing);
      await tester.tap(cell);
      await settle(tester);
      for (final name in ['Leg day', 'Lunch run', 'Club night']) {
        expect(find.text(name), findsWidgets, reason: name);
      }
      final icons = tester
          .widgetList<Icon>(find.descendant(of: find.byType(TrainingDayCard), matching: find.byType(Icon)))
          .map((i) => i.color)
          .toSet();
      expect(icons, containsAll([AppColors.gym, AppColors.cardio, AppColors.sport]));

      final entry = find.descendant(of: find.byType(TrainingDayCard), matching: find.text('Club night'));
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await settle(tester);
      expect(find.byType(ActivityDetailScreen), findsOneWidget);
      expect(find.text('Club night'), findsWidgets);
      await tester.pageBack();
      await settle(tester);
      await tester.tap(find.descendant(of: find.byType(TrainingDayCard), matching: find.text('Leg day')));
      await settle(tester);
      expect(find.text('workout $workoutId'), findsOneWidget);
      await close(tester);
    });
  });
}
