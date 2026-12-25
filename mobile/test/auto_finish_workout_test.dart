// A workout nobody finishes ends by itself: 25 minutes after the last entry it is over, and its
// end is that entry plus 5 minutes, whenever and wherever that is found out.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/services/idle_workout_watcher.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/workout_idle_rule.dart';
import 'package:path/path.dart' as p;

import 'support/open_app.dart';
import 'support/training_seed.dart';

const _minute = 60000;

WorkoutRepositoryImpl _repositoryOf(AppDatabase db) => WorkoutRepositoryImpl(db, PersonalRecordRepositoryImpl(db));

Future<Workout> _row(AppDatabase db, String id) =>
    (db.select(db.workouts)..where((t) => t.id.equals(id))).getSingle();

Future<List<WorkoutEvent>> _events(AppDatabase db, String type) =>
    (db.select(db.workoutEvents)..where((t) => t.eventType.equals(type))).get();

Future<List<SyncQueueData>> _queued(AppDatabase db, String id) =>
    (db.select(db.syncQueue)..where((t) => t.entityId.equals(id))).get();

/// Signed in, or changes are not kept for the cloud.
Future<void> _signIn(AppDatabase db) => db
    .into(db.authSessions)
    .insertOnConflictUpdate(
      AuthSessionsCompanion.insert(
        id: AppDatabase.currentSessionId,
        userId: 'user-1',
        email: 'someone@example.com',
        displayName: 'Someone',
        accessToken: 'token',
        refreshToken: 'token',
        expiresAtMs: 1,
        signedInAtMs: 1,
        updatedAtMs: 1,
      ),
    );

/// A workout under way that began at [start], with the last thing logged in it at [lastEntry].
Future<void> _openWorkout(
  AppDatabase db, {
  String id = 'open',
  String name = 'Push Day',
  required DateTime start,
  required DateTime? lastEntry,
}) async {
  final bench = await exerciseIdOf(db, 'Barbell Bench Press');
  await insertWorkout(
    db,
    id: id,
    name: name,
    start: start,
    status: 'in_progress',
    exercises: {
      bench: const [SeedSet(60, 8), SeedSet(62.5, 8), SeedSet(65, 6, isCompleted: false)],
    },
  );
  await (db.update(db.workouts)..where((t) => t.id.equals(id))).write(
    WorkoutsCompanion(
      endedAtMs: const Value(null),
      durationSeconds: const Value(0),
      lastEntryAtMs: Value(lastEntry?.millisecondsSinceEpoch),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Times', () {
    final tenOClock = DateTime(2026, 12, 25, 10).millisecondsSinceEpoch;

    test('the workout is over after 25 minutes, not before', () {
      bool isOver(int minutes, [int ms = 0]) =>
          WorkoutIdleRule.isOver(lastEntryMs: tenOClock, nowMs: tenOClock + minutes * _minute + ms);
      expect(isOver(24, 59999), isFalse);
      expect(isOver(25), isTrue);
      expect(isOver(600), isTrue);
      expect(isOver(-90), isFalse, reason: 'the clock of the phone was set back');
    });

    test('only the part of a pause before the end is taken off', () {
      int seconds({int pausedMs = 0, List<({int fromMs, int toMs})> pauses = const [], int? openPause}) =>
          WorkoutIdleRule.activeSeconds(
            startedAtMs: 0,
            endedAtMs: 60 * _minute,
            pausedMs: pausedMs,
            pauses: pauses,
            openPauseAtMs: openPause,
          );
      expect(seconds(), 3600);
      expect(
        seconds(pausedMs: 10 * _minute, pauses: [(fromMs: 20 * _minute, toMs: 30 * _minute)]),
        50 * 60,
        reason: 'a pause during the workout',
      );
      expect(
        seconds(pausedMs: 10 * _minute, pauses: [(fromMs: 57 * _minute, toMs: 67 * _minute)]),
        57 * 60,
        reason: 'a pause that goes on after the end',
      );
      expect(
        seconds(pausedMs: 10 * _minute, pauses: [(fromMs: 65 * _minute, toMs: 75 * _minute)]),
        3600,
        reason: 'a pause after the end',
      );
      expect(seconds(openPause: 58 * _minute), 58 * 60, reason: 'still paused');
      expect(seconds(pausedMs: 90 * _minute), 1, reason: 'never zero or less');
    });

    test('the text says when it ended, with the day if that is not today', () {
      final ended = AutoFinishedWorkout(
        workoutId: 'w',
        name: 'Push Day',
        endedAtMs: DateTime(2026, 12, 25, 10, 5).millisecondsSinceEpoch,
      );
      String text(DateTime now) => autoFinishedText(ended, now: now).replaceAll('\u202f', ' ');
      expect(text(DateTime(2026, 12, 25, 10, 25)), 'Nothing was logged for 25 minutes, so it ended at 10:05 AM.');
      expect(text(DateTime(2026, 12, 26, 8)), contains('ended at Dec 25, 10:05 AM.'));
    });
  });

  group('Finishing', () {
    late AppDatabase db;
    late WorkoutRepositoryImpl workouts;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      workouts = _repositoryOf(db);
      await db.select(db.exercises).get();
      await _signIn(db);
    });
    tearDown(() => db.close());

    test('last entry at 10:00, found out at 10:25: it ended at 10:05', () async {
      final start = DateTime(2026, 12, 25, 9);
      final last = DateTime(2026, 12, 25, 10);
      await _openWorkout(db, start: start, lastEntry: last);

      final early = await workouts.finishIdleWorkout(nowMs: last.millisecondsSinceEpoch + 25 * _minute - 1);
      expect(early, isNull);
      expect((await _row(db, 'open')).status, 'in_progress');

      final finished = await workouts.finishIdleWorkout(nowMs: DateTime(2026, 12, 25, 10, 25).millisecondsSinceEpoch);
      final end = DateTime(2026, 12, 25, 10, 5).millisecondsSinceEpoch;
      expect(finished, AutoFinishedWorkout(workoutId: 'open', name: 'Push Day', endedAtMs: end));
      final row = await _row(db, 'open');
      expect(row.status, 'completed');
      expect(row.startedAtMs, start.millisecondsSinceEpoch);
      expect(row.endedAtMs, end);
      expect(row.durationSeconds, 65 * 60);
      expect(await workouts.getActiveWorkout(), isNull);
    });

    test('found out two days later, the times are the same', () async {
      final last = DateTime(2026, 12, 23, 10);
      await _openWorkout(db, start: DateTime(2026, 12, 23, 9), lastEntry: last);
      await workouts.finishIdleWorkout(nowMs: DateTime(2026, 12, 25, 18).millisecondsSinceEpoch);
      final row = await _row(db, 'open');
      expect(row.endedAtMs, last.millisecondsSinceEpoch + 5 * _minute);
      expect(row.durationSeconds, 65 * 60);
    });

    test('over midnight it stays a workout of the day it began', () async {
      final start = DateTime(2026, 12, 24, 23, 10);
      await _openWorkout(db, start: start, lastEntry: DateTime(2026, 12, 24, 23, 58));
      await workouts.finishIdleWorkout(nowMs: DateTime(2026, 12, 25, 7).millisecondsSinceEpoch);
      final row = await _row(db, 'open');
      expect(row.endedAtMs, DateTime(2026, 12, 25, 0, 3).millisecondsSinceEpoch);
      expect(row.durationSeconds, 53 * 60);
      expect(DateTime.fromMillisecondsSinceEpoch(row.startedAtMs).day, 24);
    });

    test('it is finished once, sent once and announced once', () async {
      final last = DateTime(2026, 12, 25, 10);
      await _openWorkout(db, start: DateTime(2026, 12, 25, 9), lastEntry: last);
      final now = last.millisecondsSinceEpoch + 40 * _minute;
      final results = await Future.wait([for (var i = 0; i < 4; i++) workouts.finishIdleWorkout(nowMs: now + i)]);
      expect(results.nonNulls, hasLength(1));
      expect(await workouts.finishIdleWorkout(nowMs: now + 60 * _minute), isNull);

      final completed = await _events(db, 'completed');
      expect(completed, hasLength(1));
      expect(jsonDecode(completed.single.payloadJson), containsPair('automatically', true));
      expect(await db.select(db.workouts).get(), hasLength(1));

      final sent = await _queued(db, 'open');
      expect(sent, hasLength(1));
      final payload = jsonDecode(sent.single.payloadJson) as Map<String, dynamic>;
      final workout = (payload['workout'] ?? payload) as Map<String, dynamic>;
      expect(workout['endedAtMs'], last.millisecondsSinceEpoch + 5 * _minute);
      expect(workout['durationSeconds'], 65 * 60);

      expect((await workouts.watchAutoFinished().first)?.workoutId, 'open');
      await workouts.dismissAutoFinished();
      expect(await workouts.watchAutoFinished().first, isNull);
    });

    test('the app and the background job at the same moment finish it once', () async {
      final dir = await Directory.systemTemp.createTemp('ironlog_auto_finish_');
      final file = File(p.join(dir.path, 'db.sqlite'));
      AppDatabase open() => AppDatabase(
        NativeDatabase.createInBackground(file, setup: (db) => db.execute('PRAGMA busy_timeout = 5000;')),
      );
      final app = open();
      await app.select(app.exercises).get();
      await _signIn(app);
      final job = open();
      await job.select(job.exercises).get();
      addTearDown(() async {
        await app.close();
        await job.close();
        await dir.delete(recursive: true);
      });
      final last = DateTime(2026, 12, 25, 10);
      await _openWorkout(app, start: DateTime(2026, 12, 25, 9), lastEntry: last);
      await app.noticeOtherWrites();
      final active = <String?>[];
      final screen = _repositoryOf(app).watchActiveWorkout().listen((w) => active.add(w?.workout.id));
      addTearDown(screen.cancel);

      final now = last.millisecondsSinceEpoch + 30 * _minute;
      Future<AutoFinishedWorkout?> finish(AppDatabase db) =>
          _repositoryOf(db).finishIdleWorkout(nowMs: now).then<AutoFinishedWorkout?>((r) => r, onError: (_) => null);
      final results = await Future.wait([finish(app), finish(job)]);
      expect(results.nonNulls, hasLength(1));
      expect(await _events(app, 'completed'), hasLength(1));
      expect(await _queued(app, 'open'), hasLength(1));

      // Written by the other connection or not, the screen knows it after the return to the app.
      await app.noticeOtherWrites();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(active.first, 'open');
      expect(active.last, isNull);
    });

    test('what counts as an entry moves the end, looking at the workout does not', () async {
      final bench = await exerciseIdOf(db, 'Barbell Bench Press');
      final squat = await exerciseIdOf(db, 'Barbell Back Squat');
      final started = await workouts.startEmptyWorkout();
      final id = started.workout.id;
      expect(started.workout.lastEntryAtMs, started.workout.startedAtMs);

      /// Pretends that everything so far was an hour ago and tells if [work] counted as an entry.
      Future<bool> counts(Future<Object?> Function() work) async {
        const hourAgo = 1000;
        await (db.update(db.workouts)..where((t) => t.id.equals(id)))
            .write(const WorkoutsCompanion(lastEntryAtMs: Value(hourAgo)));
        await work();
        return (await _row(db, id)).lastEntryAtMs! > hourAgo;
      }

      late WorkoutExerciseEntity exercise;
      Future<WorkoutSetEntity> firstSet() async => (await workouts.getWorkoutDetail(id)).exercises.first.sets.first;
      expect(
        await counts(() async => exercise = await workouts.addExerciseToWorkout(workoutId: id, exerciseId: bench)),
        isTrue,
      );
      expect(await counts(() => workouts.addSet(exercise.id)), isTrue);
      expect(await counts(() async => workouts.duplicateSet((await firstSet()).id)), isTrue);
      expect(
        await counts(() async => workouts.updateSet((await firstSet()).copyWith(weightGrams: () => 60000, reps: () => 8))),
        isTrue,
      );
      expect(await counts(() async => workouts.updateSet((await firstSet()).copyWith(isCompleted: true))), isTrue);
      expect(await counts(() => workouts.setPhaseMinutes(id, WorkoutPhase.warmup, 8)), isTrue);
      expect(
        await counts(() => workouts.replaceWorkoutExercise(workoutExerciseId: exercise.id, newExerciseId: squat)),
        isTrue,
      );

      expect(await counts(() => workouts.getWorkoutDetail(id)), isFalse);
      expect(await counts(() => workouts.togglePauseWorkout(id)), isFalse);
      expect(await counts(() => workouts.togglePauseWorkout(id)), isFalse);
      expect(
        await counts(
          () => workouts.setRestTimer(
            workoutId: id,
            startedAtMs: 1,
            durationSeconds: 90,
            remainingSeconds: 90,
            isPaused: false,
          ),
        ),
        isFalse,
      );
    });

    test('a forgotten pause does not keep the workout open and is not training time', () async {
      final start = DateTime(2026, 12, 25, 9);
      final last = DateTime(2026, 12, 25, 10);
      await _openWorkout(db, start: start, lastEntry: last);
      await (db.update(db.workouts)..where((t) => t.id.equals('open')))
          .write(WorkoutsCompanion(pausedAtMs: Value(last.millisecondsSinceEpoch + 2 * _minute)));
      await workouts.finishIdleWorkout(nowMs: last.millisecondsSinceEpoch + 25 * _minute);
      final row = await _row(db, 'open');
      expect(row.endedAtMs, last.millisecondsSinceEpoch + 5 * _minute);
      expect(row.pausedAtMs, isNull);
      expect(row.durationSeconds, 62 * 60);
    });

    test('a time that was typed in is kept', () async {
      final last = DateTime(2026, 12, 25, 10);
      await _openWorkout(db, start: DateTime(2026, 12, 25, 9), lastEntry: last);
      await workouts.updateWorkoutMeta(workoutId: 'open', durationSeconds: 48 * 60);
      await workouts.finishIdleWorkout(nowMs: last.millisecondsSinceEpoch + 25 * _minute);
      expect((await _row(db, 'open')).durationSeconds, 48 * 60);
    });

    test('a workout begun with an earlier version counts from its last finished set', () async {
      final start = DateTime(2026, 12, 25, 9);
      await _openWorkout(db, start: start, lastEntry: null);
      // The second of its two finished sets was ticked six minutes after the start.
      final last = start.millisecondsSinceEpoch + 6 * _minute;
      expect(await workouts.finishIdleWorkout(nowMs: last + 25 * _minute - 1), isNull);
      expect((await workouts.finishIdleWorkout(nowMs: last + 25 * _minute))?.endedAtMs, last + 5 * _minute);
    });

    test('a new workout is a new session; the forgotten one keeps its sets', () async {
      final last = DateTime.now().subtract(const Duration(hours: 3));
      await _openWorkout(db, start: last.subtract(const Duration(hours: 1)), lastEntry: last);
      final next = await workouts.startEmptyWorkout();
      expect(next.workout.id, isNot('open'));
      expect((await workouts.getActiveWorkout())?.workout.id, next.workout.id);
      final old = await workouts.getWorkoutDetail('open');
      expect(old.workout.status, WorkoutStatus.completed);
      expect(old.workout.endedAtMs, last.millisecondsSinceEpoch + 5 * _minute);
      expect(old.exercises.single.sets, hasLength(3));
      expect(old.completedSetCount, 2);
      expect(await db.select(db.workouts).get(), hasLength(2));
    });

    test('one that was logged in just now still blocks a second one', () async {
      final now = DateTime.now();
      await _openWorkout(db, start: now.subtract(const Duration(hours: 1)), lastEntry: now);
      await expectLater(workouts.startEmptyWorkout(), throwsA(anything));
      expect((await _row(db, 'open')).status, 'in_progress');
    });

    test('finished by hand, the end is the moment of the tap and nothing is announced', () async {
      final now = DateTime.now();
      final last = now.subtract(const Duration(minutes: 20));
      await _openWorkout(db, start: now.subtract(const Duration(hours: 1)), lastEntry: last);
      await workouts.finishWorkout('open');
      final row = await _row(db, 'open');
      expect(row.endedAtMs, closeTo(DateTime.now().millisecondsSinceEpoch, 5000));
      expect(row.durationSeconds, closeTo(3600, 5));
      expect(row.lastEntryAtMs, isNull);
      expect(await workouts.finishIdleWorkout(nowMs: now.millisecondsSinceEpoch + 60 * _minute), isNull);
      expect((await _row(db, 'open')).endedAtMs, row.endedAtMs);
      expect(await workouts.watchAutoFinished().first, isNull);
      expect(
        jsonDecode((await _events(db, 'completed')).single.payloadJson),
        isNot(contains('automatically')),
      );
    });

    test('an empty workout that was opened and left is not put into the history', () async {
      final id = (await workouts.startEmptyWorkout()).workout.id;
      expect(await workouts.finishIdleWorkout(nowMs: DateTime.now().millisecondsSinceEpoch + 30 * _minute), isNull);
      expect((await _row(db, id)).status, 'discarded');
      expect(await workouts.getActiveWorkout(), isNull);
      expect(await _queued(db, id), isEmpty);
    });

    test('a set that is saved after the end still reaches the records and the cloud', () async {
      final last = DateTime(2026, 12, 25, 10);
      await _openWorkout(db, start: DateTime(2026, 12, 25, 9), lastEntry: last);
      await workouts.finishIdleWorkout(nowMs: last.millisecondsSinceEpoch + 25 * _minute);
      final end = (await _row(db, 'open')).endedAtMs;
      final open = (await workouts.getWorkoutDetail('open')).exercises.single.sets.last;
      await workouts.updateSet(open.copyWith(weightGrams: () => 90000, reps: () => 5, isCompleted: true));
      expect((await _row(db, 'open')).endedAtMs, end);
      expect((await _queued(db, 'open')).last.payloadJson, contains('90000'));
      expect((await db.select(db.personalRecords).get()).map((r) => r.valuePrimary), contains(90000));
    });

    test('a database of the version before gets the new column and keeps its workouts', () async {
      final dir = await Directory.systemTemp.createTemp('ironlog_v17_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File(p.join(dir.path, 'db.sqlite'));
      var old = AppDatabase(NativeDatabase(file));
      final last = DateTime(2026, 12, 25, 10);
      await _openWorkout(old, start: DateTime(2026, 12, 25, 9), lastEntry: last);
      final bench = await exerciseIdOf(old, 'Barbell Bench Press');
      await insertWorkout(old, id: 'done', start: DateTime(2026, 12, 20, 9), exercises: {bench: const [SeedSet(70, 5)]});
      await old.customStatement('ALTER TABLE workouts DROP COLUMN last_entry_at_ms;');
      await old.customStatement('PRAGMA user_version = 16;');
      await old.close();

      old = AppDatabase(NativeDatabase(file));
      addTearDown(old.close);
      expect((await _row(old, 'done')).durationSeconds, 3600);
      expect((await _row(old, 'open')).lastEntryAtMs, isNull);
      final finished = await _repositoryOf(old).finishIdleWorkout(nowMs: last.millisecondsSinceEpoch);
      expect(finished?.workoutId, 'open');
      expect((await old.select(old.workoutSets).get()), hasLength(4));
    });
  });

  group('Looking at the right moment', () {
    testWidgets('the watcher finishes at the deadline and gives Android a job for it', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final jobs = <int?>[];
      const channel = MethodChannel('com.ironlog.app/daily_sync');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'scheduleWorkoutEnd') jobs.add((call.arguments as Map)['atMs'] as int?);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

      final db = AppDatabase(NativeDatabase.memory());
      final workouts = _repositoryOf(db);
      final last = DateTime(2026, 12, 25, 10).millisecondsSinceEpoch;
      var now = last;
      final watcher = IdleWorkoutWatcher(workouts, WorkoutFeedbackService(), now: () => now);
      final detail = await tester.runAsync(() async {
        await db.select(db.exercises).get();
        await _openWorkout(
          db,
          start: DateTime(2026, 12, 25, 9),
          lastEntry: DateTime.fromMillisecondsSinceEpoch(last),
        );
        return workouts.getActiveWorkout();
      });

      watcher.follow(detail);
      watcher.follow(detail); // Nothing new: no second job.
      expect(jobs, [last + 25 * _minute]);

      now = last + 25 * _minute - 1000;
      await tester.pump(const Duration(minutes: 25) - const Duration(seconds: 1));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      expect((await tester.runAsync(() => _row(db, 'open')))!.status, 'in_progress');

      now = last + 25 * _minute;
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      expect((await tester.runAsync(() => _row(db, 'open')))!.endedAtMs, last + 5 * _minute);

      watcher.follow(null);
      expect(jobs, [last + 25 * _minute, null]);
      watcher.dispose();
      await tester.runAsync(db.close);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('opened again hours later, the app says what it finished and where it is', (tester) async {
      await loadPhoneFonts();
      final app = OpenApp();
      final last = DateTime.now().subtract(const Duration(hours: 5));
      await app.open(
        tester,
        '/home',
        seed: () => _openWorkout(app.db, start: last.subtract(const Duration(hours: 1)), lastEntry: last),
      );
      await app.settle(tester);
      expect(find.text('Push Day finished'), findsOneWidget);
      expect(find.textContaining('Nothing was logged for 25 minutes'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await app.tap(tester, find.text('View'));
      expect(find.text('Push Day'), findsWidgets);
      expect(find.textContaining('Nothing was logged'), findsNothing);
      app.router.pop();
      await app.settle(tester);
      expect(find.text('Push Day finished'), findsNothing);
      await app.close(tester);
    });

    testWidgets('the workout page itself says it when the workout ends under it', (tester) async {
      final app = OpenApp();
      final now = DateTime.now();
      await app.open(
        tester,
        '/workout/active',
        seed: () => _openWorkout(app.db, start: now.subtract(const Duration(hours: 1)), lastEntry: now),
      );
      expect(find.text('Push Day'), findsWidgets);
      await app.run(
        tester,
        () => _repositoryOf(app.db).finishIdleWorkout(nowMs: now.millisecondsSinceEpoch + 26 * _minute),
      );
      await app.settle(tester);
      expect(find.text('Push Day Finished'), findsOneWidget);
      await app.tap(tester, find.text('View Workout'));
      expect(find.text('Push Day Finished'), findsNothing);
      expect(tester.takeException(), isNull);
      await app.close(tester);
    });
  });
}
