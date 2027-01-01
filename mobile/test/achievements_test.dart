import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/achievements.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/achievements/achievement_badge.dart';
import 'package:ironlog/features/achievements/achievements_screen.dart';

import 'support/open_app.dart';
import 'support/training_seed.dart';

var _next = 0;

TrainingSession _workout(DateTime at, {int kg = 0, Map<String, double> sets = const {}}) => TrainingSession(
  id: 'w${_next++}',
  name: 'Workout',
  startedAt: at,
  exercises: [
    SessionExercise(
      exerciseId: 'bench',
      name: 'Bench Press',
      primaryMuscleId: 'chest',
      completedSets: 1,
      volumeGramReps: kg * 1000,
      setsByMuscle: sets,
    ),
  ],
);

RecentPersonalRecord _record(
  DateTime at,
  int kg, {
  String exercise = 'bench',
  PersonalRecordType type = PersonalRecordType.heaviestWeight,
}) => RecentPersonalRecord(
  id: 'r${_next++}',
  exerciseId: exercise,
  exerciseName: exercise,
  recordType: type,
  valuePrimary: kg * 1000,
  achievedAtMs: at.millisecondsSinceEpoch,
);

void main() {
  // A Thursday; weeks start on Sunday.
  final today = DateTime(2026, 12, 24);
  DateTime day(int back) => DateTime(2026, 12, 24 - back, 18);

  Achievements of({
    List<TrainingSession> sessions = const [],
    List<RecentPersonalRecord> records = const [],
    int weekStartDay = DateTime.sunday,
    WeightUnit unit = WeightUnit.kg,
  }) => Achievements.of(sessions: sessions, records: records, today: today, weekStartDay: weekStartDay, unit: unit);

  Achievement named(Achievements all, String title) => all.all.singleWhere((a) => a.title == title);

  test('nothing is earned without training, and every name is there once', () {
    final all = of();
    expect(all.earned, isEmpty);
    expect(all.next().map((a) => a.title), ['First Workout', '3-Day Streak', '4-Week Streak']);
    expect({for (final a in all.all) a.id}, hasLength(all.all.length));
    expect(
      {for (final a in all.all) a.title},
      containsAll([
        'First Workout',
        'First Personal Record',
        '10 Personal Records',
        'Heavier Than Before',
        'Biggest Workout Yet',
        '10,000 kg Lifted',
        '3-Day Streak',
        'First Muscle Target',
        '3 Muscle Targets',
        '6 Muscle Targets',
      ]),
    );
    expect(all.all.map((a) => a.progress), everyElement(0));
  });

  test('workouts and weight are added up in the order of time', () {
    final sessions = [for (var i = 0; i < 12; i++) _workout(day(i), kg: 1000)];
    final all = of(sessions: sessions); // the latest first: it sorts by itself
    expect(named(all, 'First Workout').earnedAt, day(11));
    expect(named(all, '10 Workouts').earnedAt, day(2));
    expect(named(all, '10,000 kg Lifted').earnedAt, day(2));
    final open = named(all, '25 Workouts');
    expect((open.earnedAt, open.reached, open.progress), (null, 12, 12 / 25));
    expect(all.latest?.title, '10,000 kg Lifted');
    expect(all.earnedAt(day(2)).map((a) => a.title), ['10 Workouts', '10,000 kg Lifted']);
  });

  test('pounds have round numbers of their own', () {
    final all = of(sessions: [_workout(day(0), kg: 11339), _workout(day(1), kg: 1)], unit: WeightUnit.lb);
    expect(named(all, '25,000 lb Lifted').isEarned, isTrue);
    expect(named(all, '100,000 lb Lifted').isEarned, isFalse);
    expect(of(sessions: [_workout(day(0), kg: 11339)], unit: WeightUnit.lb).earned.map((a) => a.title), [
      'First Workout',
    ]);
  });

  group('Streaks', () {
    test('of days: two workouts on a day count once, a break starts again', () {
      final all = of(
        sessions: [
          for (final back in [20, 19, 18, 10, 9]) _workout(day(back)),
          _workout(day(9).add(const Duration(hours: 2))),
          for (final back in [1, 0]) _workout(day(back)),
        ],
      );
      final three = named(all, '3-Day Streak');
      expect((three.earnedAt, three.reached), (day(18), 3));
      expect(named(all, '5-Day Streak').reached, 2);
    });

    test('of days: yesterday can still go on, the day before cannot', () {
      expect(named(of(sessions: [_workout(day(2)), _workout(day(1))]), '3-Day Streak').reached, 2);
      expect(named(of(sessions: [_workout(day(3)), _workout(day(2))]), '3-Day Streak').reached, 0);
    });

    test('of weeks: any day of the week will do, by the first day the user chose', () {
      // Sunday the 20th, and the Sundays before.
      final sessions = [
        for (final back in [25, 18, 11, 4]) _workout(day(back)),
      ];
      expect(named(of(sessions: sessions), '4-Week Streak').earnedAt, day(4));
      // Saturday and the Sunday after it: two weeks, or one that starts on Monday.
      final weekend = [_workout(day(5)), _workout(day(4))];
      expect(named(of(sessions: weekend), '4-Week Streak').reached, 2);
      expect(named(of(sessions: weekend, weekStartDay: DateTime.monday), '4-Week Streak').reached, 1);
    });

    test('of days: also across a clock change', () {
      final all = of(sessions: [for (var d = 24; d < 28; d++) _workout(DateTime(2026, 10, d, 7))]);
      expect(named(all, '3-Day Streak').earnedAt, DateTime(2026, 10, 26, 7));
    });
  });

  test('heavier than before needs an earlier weight in the same exercise', () {
    final all = of(
      records: [
        _record(day(1), 75),
        _record(day(1), 90, exercise: 'squat'),
        _record(day(3), 70),
        _record(day(3), 12, type: PersonalRecordType.bestReps),
        _record(day(9), 60),
        _record(day(9), 65), // twice in the first workout
        _record(day(9), 10, type: PersonalRecordType.bestReps),
      ],
    );
    final heavier = named(all, 'Heavier Than Before');
    expect((heavier.reached, heavier.earnedAt, heavier.lastAt), (2, day(3), day(1)));
    expect(named(all, 'First Personal Record').earnedAt, day(9));
    expect(all.earnedAt(day(1)).map((a) => a.title), ['Heavier Than Before']);
  });

  test('the biggest workout beats every one before it', () {
    final all = of(
      sessions: [
        for (final (back, kg) in [(9, 0), (8, 500), (7, 400), (6, 600), (5, 600), (4, 900)])
          _workout(day(back), kg: kg),
      ],
    );
    final biggest = named(all, 'Biggest Workout Yet');
    expect((biggest.reached, biggest.earnedAt, biggest.lastAt), (2, day(6), day(4)));
  });

  test('a muscle target counts once for a muscle and week', () {
    final all = of(
      sessions: [
        _workout(day(12), sets: {'chest': 9}), // the week before the last
        _workout(day(11), sets: {'chest': 6, 'triceps': 3}), // Sunday: a new week
        _workout(day(9), sets: {'chest': 4, 'triceps': 7}),
        _workout(day(8), sets: {'chest': 12}),
        _workout(day(1), sets: {'chest': 10}),
      ],
    );
    expect(named(all, 'First Muscle Target').earnedAt, day(9));
    expect(named(all, '3 Muscle Targets').earnedAt, day(1));
    expect(named(all, '6 Muscle Targets').reached, 3);
  });

  group('Page', () {
    setUpAll(loadPhoneFonts);
    final page = find.descendant(of: find.byType(AchievementsScreen), matching: find.byType(Scrollable)).first;

    testWidgets('leads from the profile to every medal and what it takes', (tester) async {
      final app = OpenApp();
      final now = DateTime.now();
      await app.open(tester, '/profile', seed: () => seedTraining(app.db, now: now, weeks: 12));
      final row = find.text('Achievements');
      await app.tap(tester, row);
      expect(find.text('Next Up'), findsOneWidget);
      expect(find.textContaining('Latest: '), findsOneWidget);
      await tester.scrollUntilVisible(find.text('First Workout'), 200, scrollable: page);
      await app.tap(tester, find.text('First Workout'));
      expect(find.text('Finish your first workout.'), findsOneWidget);
      expect(find.textContaining('Earned on '), findsOneWidget);
      await app.tap(tester, find.byIcon(Icons.close));
      await tester.scrollUntilVisible(find.text('500 Workouts'), 200, scrollable: page);
      await app.tap(tester, find.text('500 Workouts'));
      expect(find.textContaining(' of 500 workouts'), findsOneWidget);
      await app.tap(tester, find.byIcon(Icons.close));
      await tester.scrollUntilVisible(find.text('Heavier Than Before'), 200, scrollable: page);
      await app.tap(tester, find.text('Heavier Than Before'));
      expect(find.textContaining('First on '), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('without training it says how to begin, on a small phone with large text too', (tester) async {
      final app = OpenApp();
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await app.open(tester, '/achievements', size: const Size(320, 640));
      expect(find.text('Finish a workout to earn your first medal.'), findsOneWidget);
      expect(find.byType(AchievementBadge), findsWidgets);
      await tester.scrollUntilVisible(find.text('100 Muscle Targets'), 300, scrollable: page);
      expect(find.text('100 Muscle Targets'), findsOneWidget);
      await app.close(tester);
    });
  });
}
