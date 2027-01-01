import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/muscle_activation_panel.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';

import 'support/open_app.dart';
import 'support/training_seed.dart';

/// The statistics as they are shown, against workouts that can be counted by hand.
void main() {
  final bench = ExerciseSeedCatalog.exercises.firstWhere((e) => e.name == 'Barbell Bench Press').id;
  final squat = ExerciseSeedCatalog.exercises.firstWhere((e) => e.name == 'Barbell Back Squat').id;
  late OpenApp app;

  setUp(() => app = OpenApp());

  /// 500 kg today, 400 kg 45 days ago, 300 kg 130 days ago and 200 kg 500 days ago, each after a
  /// warm-up of 200 kg.
  Future<void> seed() async {
    final now = DateTime.now();
    for (final (back, kg, exercise) in [(0, 100.0, bench), (45, 80.0, squat), (130, 60.0, bench), (500, 40.0, bench)]) {
      await insertWorkout(
        app.db,
        id: 'w$back',
        start: DateTime(now.year, now.month, now.day - back),
        name: 'Day $back',
        minutes: 30,
        exercises: {
          exercise: [const SeedSet(20, 10, type: 'warmup'), SeedSet(kg, 5), const SeedSet(200, 5, isCompleted: false)],
        },
      );
    }
    // Never finished, so it counts nowhere.
    await insertWorkout(
      app.db,
      id: 'open',
      start: DateTime(now.year, now.month, now.day),
      status: 'discarded',
      exercises: {
        bench: [const SeedSet(150, 5)],
      },
    );
  }

  String value(WidgetTester tester, String label) =>
      tester.widget<StatTile>(find.byWidgetPredicate((w) => w is StatTile && w.label == label)).value;

  testWidgets('today, this week and this month count exactly their own workouts', (tester) async {
    final now = DateTime.now();
    await app.open(tester, '/statistics', size: const Size(420, 6000), seed: seed);
    // The week comes first, without choosing it.
    expect(value(tester, 'Workouts'), '1');
    expect(value(tester, 'Volume'), '700 kg');
    expect(find.text('This week'), findsWidgets);
    for (final range in ['Today', 'Week', 'Month']) {
      await app.tap(tester, find.text(range).first);
      expect(value(tester, 'Workouts'), '1', reason: range);
      expect(value(tester, 'Duration'), contains('30'), reason: range);
      expect(value(tester, 'Sets'), '2', reason: range);
      expect(value(tester, 'Reps'), '15', reason: range);
      expect(value(tester, 'Volume'), '700 kg', reason: range);
      expect(tester.takeException(), isNull, reason: range);
    }
    // Another workout, two days ago: in the week or not, depending on the day it is.
    final saved = insertWorkout(
      app.db,
      id: 'second',
      start: DateTime(now.year, now.month, now.day - 2),
      minutes: 45,
      exercises: {
        squat: [const SeedSet(100, 10)],
      },
    );
    await app.settle(tester);
    await saved;
    final inWeek = now.weekday % 7 >= 2, inMonth = now.day > 2;
    for (final (range, isIn) in [('Today', false), ('Week', inWeek), ('Month', inMonth)]) {
      await app.tap(tester, find.text(range).first);
      expect(value(tester, 'Workouts'), isIn ? '2' : '1', reason: range);
      expect(value(tester, 'Volume'), isIn ? '1,700 kg' : '700 kg', reason: range);
      expect(value(tester, 'Sets'), isIn ? '3' : '2', reason: range);
    }
    await app.close(tester);
  });

  testWidgets('the body comes first, then numbers, charts and what they mean', (tester) async {
    await app.open(
      tester,
      '/statistics',
      size: const Size(420, 7000),
      seed: () => seedTraining(app.db, now: DateTime.now()),
    );
    await app.tap(tester, find.text('Month').first);
    // The month before is complete; this one has no training yet on its first days.
    await app.tap(tester, find.byIcon(Icons.chevron_left_rounded).first);
    double top(String text) => tester.getTopLeft(find.text(text).first).dy;
    final order = [
      'Muscle activation',
      'Calories burned',
      'Volume per day',
      'Muscle groups',
      'Strength',
      'Weekly consistency',
      'Your progress',
      'More statistics',
    ].map(top).toList();
    expect(order, List.of(order)..sort());
    expect(find.byType(AnatomicalBodyMap), findsOneWidget);
    expect(find.text(muscleEstimateNote), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a week can be left for the one before', (tester) async {
    await app.open(tester, '/statistics', size: const Size(420, 6000), seed: seed);
    await app.tap(tester, find.byIcon(Icons.chevron_left_rounded).first);
    expect(find.text('Nothing logged in these days'), findsOneWidget);
    expect(find.text('No muscles trained in this time.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await app.tap(tester, find.byIcon(Icons.chevron_right_rounded).first);
    expect(value(tester, 'Workouts'), '1');
    await app.close(tester);
  });

  testWidgets('without any workout nothing is made up', (tester) async {
    await app.open(tester, '/statistics');
    expect(find.text('No Training Yet'), findsOneWidget);
    expect(find.byType(StatTile), findsNothing);
    unawaited(app.router.push('/statistics/exercises'));
    await app.settle(tester);
    expect(find.text('No Exercises Yet'), findsOneWidget);
    unawaited(app.router.push('/statistics/reports'));
    await app.settle(tester);
    expect(tester.takeException(), isNull);
    await app.close(tester);
  });

  testWidgets('a new workout is in the numbers at once', (tester) async {
    await app.open(tester, '/statistics', size: const Size(420, 6000), seed: seed);
    final now = DateTime.now();
    final saved = insertWorkout(
      app.db,
      id: 'new',
      start: DateTime(now.year, now.month, now.day),
      exercises: {
        squat: [const SeedSet(100, 10)],
      },
    );
    await app.settle(tester);
    await saved;
    expect(value(tester, 'Workouts'), '2');
    expect(value(tester, 'Volume'), '1,700 kg');
    await app.close(tester);
  });

  testWidgets('the body is on the first screen and opens in 3D', (tester) async {
    await app.open(tester, '/statistics', size: const Size(420, 900), seed: seed);
    expect(tester.getTopLeft(find.byType(AnatomicalBodyMap)).dy, lessThan(300));
    await app.tap(tester, find.text('Open in 3D'));
    expect(tester.takeException(), isNull);
    await app.close(tester);
  });

  testWidgets('years of workouts are shown on every page without an error', (tester) async {
    await app.open(tester, '/statistics', seed: () => seedTraining(app.db, now: DateTime.now()));
    Future<void> scrollThrough(String page) async {
      final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
      for (var i = 0; i < 14 && list.evaluate().isNotEmpty; i++) {
        final position = tester.state<ScrollableState>(list.first).position;
        if (position.extentAfter < 1) break;
        position.jumpTo((position.pixels + 600).clamp(0, position.maxScrollExtent));
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(tester.takeException(), isNull, reason: page);
    }

    for (final range in ['Today', 'Week', 'Month']) {
      await app.tap(tester, find.text(range).first);
      await scrollThrough(range);
    }
    for (final page in ['exercises', 'activities', 'reports']) {
      unawaited(app.router.push('/statistics/$page'));
      await app.settle(tester);
      await scrollThrough(page);
      app.router.pop();
      await app.settle(tester);
    }
    await app.close(tester);
  });
}
