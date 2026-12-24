import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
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
          exercise: [
            const SeedSet(20, 10, type: 'warmup'),
            SeedSet(kg, 5),
            const SeedSet(200, 5, isCompleted: false),
          ],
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

  String value(WidgetTester tester, String label) => tester
      .widget<StatTile>(find.byWidgetPredicate((w) => w is StatTile && w.label == label))
      .value;

  testWidgets('every period counts exactly its own workouts', (tester) async {
    await app.open(tester, '/statistics', size: const Size(420, 5000), seed: seed);
    for (final (range, workouts, volume) in [
      ('Week', '1', '700 kg'),
      ('3 months', '2', '1,300 kg'),
      ('6 months', '3', '1,800 kg'),
      ('All time', '4', '2,200 kg'),
    ]) {
      await app.tap(tester, find.widgetWithText(AppChip, range));
      expect(value(tester, 'Workouts'), workouts, reason: range);
      expect(value(tester, 'Volume'), volume, reason: range);
      expect(value(tester, 'Average duration'), contains('30'), reason: range);
      expect(tester.takeException(), isNull, reason: range);
    }
    await app.close(tester);
  });

  testWidgets('a period can be left for the one before', (tester) async {
    await app.open(tester, '/statistics', size: const Size(420, 5000), seed: seed);
    await app.tap(tester, find.widgetWithText(AppChip, 'Week'));
    await app.tap(tester, find.byIcon(Icons.chevron_left_rounded).first);
    expect(find.text('No Training in This Time'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await app.tap(tester, find.byIcon(Icons.chevron_right_rounded).first);
    expect(value(tester, 'Workouts'), '1');
    await app.close(tester);
  });

  testWidgets('without any workout nothing is made up', (tester) async {
    await app.open(tester, '/statistics');
    expect(find.text('No Training Yet'), findsOneWidget);
    expect(find.byType(StatTile), findsNothing);
    await app.tap(tester, find.text('Exercises'));
    expect(find.text('No Exercises Yet'), findsOneWidget);
    await app.tap(tester, find.text('Reports'));
    expect(tester.takeException(), isNull);
    await app.close(tester);
  });

  testWidgets('a new workout is in the numbers at once', (tester) async {
    await app.open(tester, '/statistics', size: const Size(420, 5000), seed: seed);
    await app.tap(tester, find.widgetWithText(AppChip, 'Week'));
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

  testWidgets('years of workouts are shown on every page without an error', (tester) async {
    await app.open(
      tester,
      '/statistics',
      seed: () => seedTraining(app.db, now: DateTime.now()),
    );
    for (final tab in ['Overview', 'Exercises', 'Cardio', 'Reports']) {
      await app.tap(tester, find.text(tab).first);
      final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
      for (var i = 0; i < 12 && list.evaluate().isNotEmpty; i++) {
        final position = tester.state<ScrollableState>(list.first).position;
        if (position.extentAfter < 1) break;
        position.jumpTo((position.pixels + 600).clamp(0, position.maxScrollExtent));
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(tester.takeException(), isNull, reason: tab);
    }
    await app.close(tester);
  });
}
