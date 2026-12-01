import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/main.dart';

void main() {
  testWidgets(
    'Bottom navigation switches across all 5 tabs and theme switches dynamically on narrow screens',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.runAsync(() => db.select(db.muscleGroups).get());

      final router = createIronLogRouter(initialLocation: '/home');
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: IronLogApp(routerOverride: router),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
      expect(find.text('IRONLOG'), findsWidgets);

      Finder navTab(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      await tester.tap(navTab('Workouts'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Workouts & Routines'), findsOneWidget);

      await tester.tap(navTab('History'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Workout History'), findsOneWidget);

      await tester.tap(navTab('Statistics'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Statistics & Reports'), findsOneWidget);

      await tester.tap(navTab('Profile'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Profile & Tools'), findsOneWidget);

      await tester.tap(navTab('Home'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Quick Start Routines'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(IronLogApp)),
      );
      await tester.runAsync(() async {
        final settingsRepo = container.read(settingsRepositoryProvider);
        final current = await settingsRepo.getSettings();
        await settingsRepo.saveSettings(
          current.copyWith(themeMode: AppThemePreference.light),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.light);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(db.close);
    },
  );
}
