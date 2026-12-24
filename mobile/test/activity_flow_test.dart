// Cardio and sports as the user meets them, in the real app with its real router and
// database: choose, log, find again, change, delete, filter, statistics and layouts.
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/core/widgets/workout_calendar_widget.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/activity_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/activities/activity_detail_screen.dart';
import 'package:ironlog/features/activities/activity_picker_screen.dart';
import 'package:ironlog/features/activities/activity_progress_screen.dart';
import 'package:ironlog/features/activities/activity_tile.dart';
import 'package:ironlog/features/home/home_screen.dart';
import 'package:ironlog/main.dart';
import 'package:path/path.dart' as p;

/// High enough to have everything on the screen.
const _phone = Size(400, 2400);

DateTime _day(int back) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - back);
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// Texts keep "5 km" on one line with a non-breaking space; here it is a space.
String _plain(Widget w) =>
    ((w as Text).data ?? w.textSpan!.toPlainText(includePlaceholders: false)).replaceAll('\u00A0', ' ').trim();
Finder _text(String text) => find.byWidgetPredicate((w) => w is Text && _plain(w) == text, description: '"$text"');
Finder _containing(String text) =>
    find.byWidgetPredicate((w) => w is Text && _plain(w).contains(text), description: 'text with "$text"');
Finder _tile(String label) => find.widgetWithText(InkWell, label);

/// The Roboto that belongs to this Flutter, so that widths are those of a phone.
Future<void> _loadFonts() async {
  final dir = p.join(p.dirname(Platform.resolvedExecutable), '..', '..', 'material_fonts');
  final roboto = FontLoader('Roboto');
  for (final name in ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf', 'roboto-black.ttf']) {
    final file = File(p.join(dir, name));
    if (file.existsSync()) roboto.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await roboto.load();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late CloudAuthSyncService sync;
  late GoRouter router;
  late ActivityRepositoryImpl repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    sync = CloudAuthSyncService(db, enableBackgroundTimers: false);
    repo = ActivityRepositoryImpl(db);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<ActivityLogEntity> add(
    ActivityType type, {
    int back = 0,
    int? hour,
    int minutes = 30,
    int? meters,
    String name = '',
    int? climb,
    int? pool,
    int? laps,
    int? kcal,
  }) => repo.saveActivity(
    ActivityLogEntity(
      id: '',
      type: type,
      name: name,
      startedAtMs: _day(back).add(Duration(hours: hour ?? 12)).millisecondsSinceEpoch,
      hasStartTime: hour != null,
      dateKey: nutritionDateKey(_day(back)),
      durationSeconds: minutes * 60,
      distanceMeters: meters,
      elevationGainMm: climb,
      poolLengthMm: pool,
      laps: laps,
      caloriesKcal: kcal,
    ),
  );

  Future<void> addWorkout(String name, {int back = 0}) async {
    final workouts = WorkoutRepositoryImpl(db, PersonalRecordRepositoryImpl(db));
    final id = (await workouts.startEmptyWorkout(name: name)).workout.id;
    await workouts.addExerciseToWorkout(workoutId: id, exerciseId: ExerciseSeedCatalog.exercises.first.id);
    await workouts.finishWorkout(id);
    final start = _day(back).add(const Duration(hours: 1)).millisecondsSinceEpoch;
    await db.customStatement(
      'UPDATE workouts SET started_at_ms = ?, ended_at_ms = ?, duration_seconds = 3600 WHERE id = ?;',
      [start, start + 3600000, id],
    );
  }

  Future<void> open(
    WidgetTester tester,
    String location, {
    Size size = _phone,
    double textScale = 1,
    Future<void> Function()? seed,
    Stream<List<ActivityLogEntity>> Function()? activities,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() async {
      await db.select(db.muscleGroups).get();
      await seed?.call();
    });
    // Everything but the tabs is opened from somewhere.
    final isPushed = location.startsWith('/activities');
    router = createIronLogRouter(initialLocation: isPushed ? '/home' : location);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          cloudAuthSyncServiceProvider.overrideWithValue(sync),
          if (activities != null) activityLogsProvider.overrideWith((_) => activities()),
        ],
        child: IronLogApp(routerOverride: router),
      ),
    );
    await settle(tester);
    if (!isPushed) return;
    unawaited(router.push(location));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(db.close);
    router.dispose();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  /// Types into a field, scrolled into view first.
  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.ensureVisible(_key(key));
    await tester.enterText(_key(key), text);
    await tester.pump();
  }

  String field(WidgetTester tester, String key) => tester.widget<TextField>(_key(key)).controller!.text;
  Future<List<ActivityLogEntity>> saved(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.watchActivities().first))!;

  group('logging', () {
    testWidgets('yesterday 5 km in 30 minutes: chosen, logged, found, corrected and deleted', (tester) async {
      await open(tester, '/home');
      expect(_text('Recently used'), findsNothing);
      await tap(tester, find.text('Log Cardio or Sport'));
      expect(find.byType(ActivityPickerScreen), findsOneWidget);
      for (final group in ActivityGroup.values.take(3)) {
        expect(find.text(group.label), findsWidgets);
      }
      await tap(tester, _tile('Running'));

      await type(tester, 'activity-minutes', '30');
      await type(tester, 'activity-distance', '5');
      expect((field(tester, 'activity-pace-minutes'), field(tester, 'activity-pace-seconds')), ('6', '00'));
      expect(_text('10 km/h · Calculated from duration and distance'), findsOneWidget);
      await tap(tester, find.text('Yesterday'));
      expect(find.text('Not set'), findsOneWidget, reason: 'the start time is optional');
      await tester.tap(find.text('Save Activity'));
      await settle(tester);

      // Back where it started, and already part of the week.
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Running saved.'), findsOneWidget);
      final run = (await saved(tester)).single;
      expect((run.type, run.distanceMeters, run.durationSeconds), (ActivityType.running, 5000, 1800));
      expect((run.day, run.hasStartTime), (_day(1), false));
      final day = DateFormat.MMMd().format(_day(1));
      expect(_containing('Cardio · $day'), findsOneWidget);
      expect(find.widgetWithText(InkWell, 'Running'), findsWidgets, reason: 'one tap to log it again');

      await tester.tap(find.text('History').last);
      await settle(tester);
      final entry = find.byType(ActivityTile);
      expect(entry, findsOneWidget);
      expect(find.descendant(of: entry, matching: _text('5 km · 6:00 min/km')), findsOneWidget);
      expect(
        find.descendant(of: entry, matching: _text('Cardio · $day')),
        findsOneWidget,
        reason: 'no invented time',
      );

      await tester.tap(entry);
      await settle(tester);
      expect(find.byType(ActivityDetailScreen), findsOneWidget);
      expect(find.text('6:00 min/km'), findsOneWidget);
      expect(find.text('10 km/h'), findsOneWidget);
      expect(find.text(DateFormat.yMMMMEEEEd().format(_day(1))), findsOneWidget);
      expect(find.text('Personal record'), findsNothing, reason: 'nothing to compare with yet');

      await tester.tap(find.byTooltip('Edit activity'));
      await settle(tester);
      expect(find.text('Edit Activity'), findsOneWidget);
      expect((field(tester, 'activity-minutes'), field(tester, 'activity-distance')), ('30', '5'));
      await type(tester, 'activity-minutes', '25');
      expect(field(tester, 'activity-pace-minutes'), '5');
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      expect(find.text('5:00 min/km'), findsOneWidget);
      final edited = (await saved(tester)).single;
      expect((edited.id, edited.durationSeconds, edited.day), (run.id, 1500, _day(1)));

      await tester.tap(find.byTooltip('Delete activity'));
      await settle(tester);
      expect(find.text('Delete Running?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(await saved(tester), isEmpty);
      expect(find.byType(ActivityTile), findsNothing);
      expect(find.text('Nothing Here Yet'), findsOneWidget);
      await close(tester);
    });

    testWidgets('speed or pace can be typed, and the missing value is worked out', (tester) async {
      await open(tester, '/activities/log/cycling');
      expect(_key('activity-pace-minutes'), findsNothing, reason: 'cyclists use speed');
      await type(tester, 'activity-hours', '1');
      await type(tester, 'activity-speed', '20');
      expect(field(tester, 'activity-distance'), '20');
      expect(_text('Calculated from duration and speed'), findsOneWidget);
      // Typed as well, the distance counts and the oldest value follows.
      await type(tester, 'activity-distance', '30');
      expect((field(tester, 'activity-hours'), field(tester, 'activity-minutes')), ('1', '30'));
      expect(_text('Calculated from distance and speed'), findsOneWidget);
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      final ride = (await saved(tester)).single;
      expect((ride.durationSeconds, ride.distanceMeters, ride.startedLocal.day), (5400, 30000, _day(0).day));
      await close(tester);
    });

    testWidgets('a swim is counted in laps of the pool', (tester) async {
      await open(tester, '/activities/log/swimming');
      for (final key in ['activity-elevation', 'activity-steps', 'activity-speed']) {
        expect(_key(key), findsNothing, reason: key);
      }
      await type(tester, 'activity-minutes', '40');
      await type(tester, 'activity-laps', '40');
      expect(field(tester, 'activity-distance'), isEmpty);
      expect(find.text('Choose the pool length to get the distance.'), findsOneWidget);
      await tap(tester, find.text('25 m'));
      expect(field(tester, 'activity-distance'), '1000');
      expect(_text('Calculated from laps and pool length'), findsOneWidget);
      expect((field(tester, 'activity-pace-minutes'), field(tester, 'activity-pace-seconds')), ('4', '00'));
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      final swim = (await saved(tester)).single;
      expect((swim.distanceMeters, swim.poolLengthMm, swim.laps), (1000, 25000, 40));
      await close(tester);
    });

    testWidgets('mistakes are explained beside their field, and nothing typed is lost', (tester) async {
      await open(tester, '/home');
      await tap(tester, find.text('Log Cardio or Sport'));
      await tap(tester, _tile('Running'));
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      expect(find.text('Enter how long it took.'), findsOneWidget);
      await type(tester, 'activity-minutes', '30');
      expect(find.text('Enter how long it took.'), findsNothing, reason: 'gone as soon as it is right');
      await type(tester, 'activity-distance', '500');
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      expect(find.text('Too fast to be true. Check distance and duration.'), findsOneWidget);
      await type(tester, 'activity-distance', '5');
      await tap(tester, _key('activity-more'));
      await type(tester, 'activity-heart-rate', '160');
      await type(tester, 'activity-max-heart-rate', '150');
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      expect(find.text('The maximum cannot be lower than the average.'), findsOneWidget);
      expect(await saved(tester), isEmpty);

      // Leaving by accident asks first.
      await tester.pageBack();
      await settle(tester);
      expect(find.text('Discard this activity?'), findsOneWidget);
      await tester.tap(find.text('Keep Editing'));
      await settle(tester);
      expect(field(tester, 'activity-heart-rate'), '160');
      await type(tester, 'activity-max-heart-rate', '178');
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      final run = (await saved(tester)).single;
      expect((run.avgHeartRateBpm, run.maxHeartRateBpm), (160, 178));

      // An untouched form closes at once, a changed one can be thrown away.
      await tap(tester, find.text('Log Cardio or Sport'));
      await tap(tester, _tile('Walking').last);
      await tester.pageBack();
      await settle(tester);
      expect(find.byType(ActivityPickerScreen), findsOneWidget);
      await tap(tester, _tile('Walking').last);
      await type(tester, 'activity-minutes', '10');
      await tester.pageBack();
      await settle(tester);
      await tester.tap(find.text('Discard'));
      await settle(tester);
      expect(find.byType(ActivityPickerScreen), findsOneWidget);
      expect(await saved(tester), hasLength(1));
      await close(tester);
    });

    testWidgets('the search knows other words, and anything else gets its own name', (tester) async {
      await open(tester, '/activities/log', seed: () => add(ActivityType.otherCardio, name: 'Rucking', back: 3));
      expect(find.text('Recently used'), findsOneWidget);
      expect(_tile('Rucking'), findsOneWidget);
      await tester.enterText(_key('activity-search'), 'bike indoor');
      await settle(tester);
      expect(find.text('Indoor Cycling'), findsOneWidget);
      expect(find.text('Running'), findsNothing);
      await tester.enterText(_key('activity-search'), 'squash');
      await settle(tester);
      expect(find.text('No activity called "squash"'), findsOneWidget);
      await tester.tap(find.text('"Squash" as sport'));
      await settle(tester);
      expect(field(tester, 'activity-name'), 'Squash');
      await type(tester, 'activity-minutes', '45');
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      final squash = (await saved(tester)).firstWhere((a) => a.name == 'Squash');
      expect((squash.type, squash.kind), (ActivityType.otherSport, ActivityKind.sport));
      await close(tester);
    });

    testWidgets('miles, and a unit chosen for one entry', (tester) async {
      await open(
        tester,
        '/activities/log/running',
        seed: () async {
          final settings = SettingsRepositoryImpl(db);
          await settings.saveSettings((await settings.getSettings()).copyWith(distanceUnit: DistanceUnit.mi));
        },
      );
      await type(tester, 'activity-minutes', '30');
      await type(tester, 'activity-distance', '3');
      expect((field(tester, 'activity-pace-minutes'), field(tester, 'activity-pace-seconds')), ('10', '00'));
      await tap(tester, _key('activity-distance-unit'));
      await tester.tap(find.text('Kilometres (km)').last);
      await settle(tester);
      expect(field(tester, 'activity-distance'), '3', reason: 'the typed number now means kilometres');
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      expect((await saved(tester)).single.distanceMeters, 3000);
      await close(tester);
    });

    testWidgets('fields and columns say what they are to a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, '/activities/log/running', seed: () => add(ActivityType.running, back: 1, meters: 5000));
      for (final (key, label) in [
        ('activity-minutes', 'Minutes'),
        ('activity-distance', 'Distance in km'),
        ('activity-pace-minutes', 'Pace, minutes'),
      ]) {
        expect(tester.getSemantics(_key(key)).label, contains(label));
      }
      router.go('/statistics');
      await settle(tester);
      expect(find.bySemanticsLabel(RegExp('This week: ')), findsWidgets);
      semantics.dispose();
      await close(tester);
    });
  });

  group('calendar', () {
    testWidgets('a past day can be filled in, and shows no time that was not entered', (tester) async {
      await open(tester, '/calendar', seed: () => add(ActivityType.running, meters: 5000));
      await tap(tester, find.byTooltip('Previous month'));
      final day = DateTime(_day(0).year, _day(0).month - 1, 14);
      await tap(tester, _key('gym_cal_day_${day.year}_${day.month}_${day.day}'));
      final card = find.byType(TrainingDayCard);
      await tap(tester, find.descendant(of: card, matching: find.text('Log Cardio or Sport')));
      expect(find.text('For ${DateFormat.yMMMMEEEEd().format(day)}'), findsOneWidget);
      await tap(tester, _tile('Badminton'));
      expect(find.text(DateFormat.yMMMd().format(day)), findsOneWidget);
      await type(tester, 'activity-hours', '1');
      await tester.tap(find.text('Save Activity'));
      await settle(tester);
      expect(find.descendant(of: card, matching: find.text('Badminton')), findsOneWidget);
      final texts = [
        for (final t in tester.widgetList<Text>(find.descendant(of: card, matching: find.byType(Text)))) _plain(t),
      ];
      expect(texts.where((t) => t.contains('AM') || t.contains('PM')), isEmpty);
      expect((await saved(tester)).map((a) => a.day), contains(day));
      await close(tester);
    });
  });

  group('history', () {
    testWidgets('gym, cardio and sports are told apart and can be filtered', (tester) async {
      await open(
        tester,
        '/history',
        seed: () async {
          await addWorkout('Leg day', back: 1);
          await add(ActivityType.running, back: 1, meters: 5000);
          await add(ActivityType.running, back: 400, meters: 10000, minutes: 60);
          await add(ActivityType.cycling, back: 2, meters: 20000, minutes: 60);
          await add(ActivityType.badminton, back: 3, minutes: 90);
        },
      );
      Finder chip(String label) => find.widgetWithText(GestureDetector, label).first;
      Set<String> shown() => {
        for (final t in tester.widgetList<ActivityTile>(find.byType(ActivityTile))) t.activity.type.label,
        if (find.text('Leg day').evaluate().isNotEmpty) 'Leg day',
      };

      expect(shown(), {'Leg day', 'Running', 'Cycling', 'Badminton'});
      expect(_text('5 entries · 5h 00m'), findsOneWidget);
      expect(_containing('Gym · '), findsOneWidget);
      expect(_containing('Cardio · '), findsNWidgets(3));
      expect(_containing('Sports · '), findsOneWidget);

      await tap(tester, chip('Cardio'));
      expect(shown(), {'Running', 'Cycling'});
      expect(_text('3 entries · 2h 30m · 35 km'), findsOneWidget);
      expect(find.text('All Muscles'), findsNothing);
      await tap(tester, chip('Running'));
      expect(shown(), {'Running'});
      expect(_text('2 entries · 1h 30m · 15 km'), findsOneWidget);

      await tap(tester, _key('history-period'));
      await tester.tap(find.text('This year').last);
      await settle(tester);
      // Only the run of yesterday; on January 1 that was last year.
      final thisYear = _day(1).year == _day(0).year;
      expect(find.byType(ActivityTile), findsNWidgets(thisYear ? 1 : 0));

      await tap(tester, chip('Gym'));
      expect(find.byType(ActivityTile), findsNothing);
      expect(find.text('All Muscles'), findsOneWidget);
      await tap(tester, chip('Sports'));
      await tester.enterText(find.byType(TextField).first, 'squash');
      await settle(tester);
      expect(find.text('Nothing Found'), findsOneWidget);
      await tap(tester, find.text('Clear Filters'));
      expect(shown(), {'Leg day', 'Running', 'Cycling', 'Badminton'});
      await tester.enterText(find.byType(TextField).first, 'cyc');
      await settle(tester);
      expect(shown(), {'Cycling'});
      await close(tester);
    });

    testWidgets('a kind that was never logged says so', (tester) async {
      await open(tester, '/history', seed: () => add(ActivityType.running, back: 1));
      await tap(tester, find.widgetWithText(GestureDetector, 'Sports').first);
      expect(find.text('No Sports Yet'), findsOneWidget);
      await close(tester);
    });
  });

  group('statistics', () {
    testWidgets('cardio has its own page and is added to all training', (tester) async {
      late ActivityLogEntity ride;
      await open(
        tester,
        '/statistics',
        size: const Size(400, 3000),
        seed: () async {
          await addWorkout('Leg day');
          await add(ActivityType.running, meters: 5000);
          await add(ActivityType.treadmillRunning, back: 40, meters: 4000, minutes: 20);
          ride = await add(ActivityType.cycling, meters: 20000, minutes: 60, climb: 180000);
          await add(ActivityType.badminton, back: 60, minutes: 90);
        },
      );
      expect(find.text('All Training'), findsOneWidget);
      expect(find.text('Strength Training'), findsOneWidget);
      expect(_text('2h 30m'), findsOneWidget);
      expect(_text('This week · 3 sessions on 1 day'), findsOneWidget);
      expect(_text('Gym  1 session'), findsOneWidget);
      expect(_text('Cardio  2 sessions'), findsOneWidget);

      await tap(tester, find.text('Cardio').first);
      Finder tile(String label, String value) =>
          find
              .ancestor(of: _text(label), matching: find.byWidgetPredicate((w) => w is MergeSemantics))
              .evaluate()
              .isEmpty
          ? find.text('missing: $label')
          : find.descendant(
              of: find.ancestor(of: _text(label), matching: find.byType(MergeSemantics)).first,
              matching: _text(value),
            );
      expect(tile('This week', '1h 30m'), findsOneWidget);
      expect(tile('Total time', '1h 50m'), findsOneWidget);
      expect(tile('Total time', '3 entries'), findsOneWidget);
      expect(tile('Total distance', '29 km'), findsOneWidget);
      expect(_text('Time per week'), findsOneWidget);
      expect(find.text('Records: All Running'), findsOneWidget);
      expect(find.text('Records: Cycling'), findsNothing, reason: 'one ride has nothing to compare with');
      expect(_text('Fastest average pace, 1 km or more'), findsOneWidget);
      expect(_text('5:00 min/km'), findsOneWidget);

      // A deleted entry leaves no old total behind.
      await tester.runAsync(() => repo.deleteActivity(ride.id));
      await settle(tester);
      expect(tile('Total time', '50 min'), findsOneWidget);
      expect(tile('Total distance', '9 km'), findsOneWidget);

      await tap(tester, find.text('Sports').first);
      expect(tile('Total time', '1h 30m'), findsOneWidget);
      expect(_text('Total distance'), findsNothing);

      await tap(tester, find.text('Monthly'));
      expect(find.text('Cardio & Sports'), findsOneWidget);
      expect(_text('Cardio, 1 entry'), findsOneWidget);
      await close(tester);
    });

    testWidgets('progress and records of one activity, down to the entry', (tester) async {
      await open(
        tester,
        '/activities/progress?type=running',
        size: const Size(400, 2600),
        seed: () async {
          await add(ActivityType.running, back: 20, meters: 5000, minutes: 30);
          await add(ActivityType.running, back: 10, meters: 5000, minutes: 27);
          await add(ActivityType.running, back: 1, meters: 8000, minutes: 48);
        },
      );
      expect(find.text('3 times'), findsOneWidget);
      expect(_text('18 km'), findsOneWidget);
      expect(find.text('Average pace of each entry, faster is higher'), findsOneWidget);
      expect(find.text('All entries'), findsOneWidget);
      await tap(tester, _text('Fastest average pace, 5 km or more'));
      expect(find.byType(ActivityDetailScreen), findsOneWidget);
      expect(find.text('5:24 min/km'), findsOneWidget);
      expect(find.text('Personal record'), findsOneWidget);
      await close(tester);
    });

    testWidgets('without cardio everything looks as before', (tester) async {
      await open(tester, '/statistics', seed: () => addWorkout('Leg day'));
      expect(find.text('All Training'), findsNothing);
      expect(find.text('Strength Training'), findsNothing);
      await tap(tester, find.text('Cardio').first);
      expect(find.text('No Cardio or Sports Yet'), findsOneWidget);
      await tap(tester, find.text('Log Cardio or Sport'));
      expect(find.byType(ActivityPickerScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('a failure is shown and can be retried', (tester) async {
      var fails = true;
      await open(
        tester,
        '/activities/progress?type=running',
        activities: () => fails ? Stream.error(StateError('disk')) : repo.watchActivities(),
      );
      expect(_containing('could not be loaded'), findsOneWidget);
      fails = false;
      await tap(tester, find.text('Retry'));
      expect(find.text('Nothing Logged Yet'), findsOneWidget);
      expect(find.byType(ActivityProgressScreen), findsOneWidget);
      await close(tester);
    });
  });

  group('layout', () {
    for (final (name, size, textScale) in const [
      ('a small phone', Size(320, 568), 1.0),
      ('a phone with very large text', Size(360, 740), 2.0),
      ('a phone on its side', Size(740, 360), 1.0),
      ('a tablet', Size(1280, 800), 1.0),
    ]) {
      testWidgets('fits $name', (tester) async {
        await tester.runAsync(_loadFonts);
        late ActivityLogEntity hike;
        await open(
          tester,
          '/home',
          size: size,
          textScale: textScale,
          seed: () async {
            await addWorkout('Leg day', back: 1);
            await add(ActivityType.running, back: 1, meters: 5000, hour: 7);
            await add(ActivityType.running, back: 8, meters: 21100, minutes: 118);
            hike = await add(
              ActivityType.hiking,
              back: 2,
              name: 'Around the lake and over the high pass',
              meters: 18500,
              minutes: 390,
              climb: 1240000,
              kcal: 2150,
            );
            await add(ActivityType.swimming, back: 3, minutes: 40, meters: 1000, pool: 25000, laps: 40);
            await add(ActivityType.badminton, back: 4, minutes: 90, hour: 19);
          },
        );

        /// Everything on the screen, down to the end.
        Future<void> look(String screen) async {
          await settle(tester);
          expect(tester.takeException(), isNull, reason: screen);
          final scrollable = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
          for (var i = 0; i < 60; i++) {
            final position = tester.state<ScrollableState>(scrollable.first).position;
            if (position.extentAfter < 1) break;
            position.jumpTo(min(position.pixels + 0.8 * position.viewportDimension, position.maxScrollExtent));
            await tester.pump(const Duration(milliseconds: 50));
          }
          await settle(tester);
          expect(tester.takeException(), isNull, reason: '$screen, scrolled');
        }

        for (final location in [
          '/home',
          '/workouts',
          '/activities/log',
          '/activities/log/running',
          '/activities/log/swimming',
          '/activities/log/other_sport',
          '/activities/${hike.id}',
          '/activities/progress?type=running',
          '/history',
          '/calendar',
          '/settings/backup',
          '/statistics',
        ]) {
          router.go(location);
          await look(location);
        }
        for (final tab in ['Cardio', 'Monthly', 'Yearly']) {
          await tap(tester, find.widgetWithText(Tab, tab));
          await look('$tab statistics');
        }
        await close(tester);
      });
    }
  });
}
