import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/main.dart';

/// Lets the app work until [finder] finds something, for at most ten seconds.
Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsWidgets);
}

/// Runs on a phone (`integration_test/app_test.dart`) and with all other tests.
void main() {
  testWidgets('from the first start to a running workout, without an account', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    // A test never talks to the real server.
    await tester.runAsync(
      () => db.customStatement("UPDATE nutrition_targets SET nutrition_api_base_url = 'http://127.0.0.1:9'"),
    );
    final router = createIronLogRouter(initialLocation: '/onboarding');
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: IronLogApp(routerOverride: router),
      ),
    );
    await _until(tester, find.text('Skip'));

    await tester.tap(find.text('Skip'));
    await _until(tester, find.widgetWithText(TextFormField, 'Name'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Elena');
    final start = find.text('Start Training');
    await tester.scrollUntilVisible(start, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(start);

    final empty = find.text('Start Empty Workout');
    await _until(tester, empty);
    expect((await tester.runAsync(() => db.select(db.userProfiles).getSingle()))!.displayName, 'Elena');

    await tester.tap(empty.first);
    await _until(tester, find.text('Finish'));
    final workout = (await tester.runAsync(() => db.select(db.workouts).getSingle()))!;
    expect(workout.status, WorkoutStatus.inProgress.dbValue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(db.close);
  });
}
