import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/exercises/exercise_library_screen.dart';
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

      // Starts in dark theme by default.
      var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);

      // Verify all 5 bottom navigation destinations work cleanly.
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

      // Switch back to Home and verify navigation survives tab switches.
      await tester.tap(navTab('Home'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Quick Start Routines'), findsOneWidget);

      // Switch theme preference in settings stream and verify MaterialApp updates.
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

  testWidgets(
    'ExerciseDetail tabs, Statistics Advanced links, and 5-day split UI work on narrow screen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.runAsync(() => db.select(db.muscleGroups).get());

      final dumbbellRow = ExerciseSeedCatalog.exercises.firstWhere(
        (e) => e.name == 'Dumbbell Row',
      );
      final router = createIronLogRouter(
        initialLocation: '/exercises/${dumbbellRow.id}',
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: IronLogApp(routerOverride: router),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Dumbbell Row'), findsWidgets);
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.text('How to'), findsOneWidget);
      expect(find.text('How to log dumbbell exercises'), findsOneWidget);
      expect(find.textContaining('Recommended Target'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('One Rep Max'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('One Rep Max'), findsOneWidget);

      await tester.tap(find.text('How to'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Form & Execution'), findsOneWidget);

      // Navigate to Statistics -> Main exercises screen.
      router.go('/statistics');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Advanced statistics'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Main exercises'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump();
      await tester.tap(find.text('Main exercises'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Main exercises'), findsOneWidget);

      // Navigate to Workouts tab and create a 5-day routine split.
      router.go('/workouts');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.text('Enter Multi-Day Split (3–7 Days)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Create 5-Day Split'), findsOneWidget);

      await tester.tap(find.text('Create 5-Day Split'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.textContaining(
          '5-Day Power & Hypertrophy (PPL + Upper/Lower) (5)',
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(db.close);
    },
  );

  testWidgets(
    'Long-press reorder tabs, picker long-press showcase, custom photo UI, and rest-timer setting render cleanly',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.runAsync(() => db.select(db.muscleGroups).get());

      final router = createIronLogRouter(initialLocation: '/settings');
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: IronLogApp(routerOverride: router),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // 1. Settings contains the Rest Timer Between Sets switch.
      await tester.scrollUntilVisible(
        find.text('Rest Timer Between Sets'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Rest Timer Between Sets'), findsOneWidget);

      // 2. Custom Exercise form includes Gallery & Camera photo upload buttons.
      router.go('/exercises/create');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Exercise Image / Visual (Optional)'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);

      // 3. Seed an active workout with two exercises and test long-press short-tab reorder & picker showcase.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(IronLogApp)),
      );
      await tester.runAsync(() async {
        final workoutRepo = container.read(workoutRepositoryProvider);
        final active = await workoutRepo.startEmptyWorkout(name: 'UI Test');
        await workoutRepo.addExerciseToWorkout(
          workoutId: active.workout.id,
          exerciseId: ExerciseSeedCatalog.exercises[0].id,
        );
        await workoutRepo.addExerciseToWorkout(
          workoutId: active.workout.id,
          exerciseId: ExerciseSeedCatalog.exercises[1].id,
        );
      });

      router.go('/workout/active');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Barbell Bench Press'), findsOneWidget);
      await tester.longPress(find.text('Rest 90s • Hold to reorder').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Drag tabs to reorder exercises'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Scroll to Add Exercise, open picker, and long-press an exercise to inspect Showcase.
      await tester.scrollUntilVisible(
        find.text('Add Exercise'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Add Exercise'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Select Exercises'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(ExerciseLibraryScreen),
          matching: find.byType(TextField),
        ),
        'Bench Press',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final pickerBench = find.descendant(
        of: find.byType(ExerciseLibraryScreen),
        matching: find.text('Barbell Bench Press'),
      );
      expect(pickerBench, findsOneWidget);
      await tester.longPress(pickerBench);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.text('Recommended Target • Primary Strength & Hypertrophy'),
        findsOneWidget,
      );
      expect(find.text('3–4 sets'), findsOneWidget);
      expect(find.text('6–10 reps'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(db.close);
    },
  );

  testWidgets(
    '2-color theme variants switch dynamically in Settings and Statistics Monthly/Yearly reports render cleanly',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.runAsync(() => db.select(db.muscleGroups).get());

      final router = createIronLogRouter(initialLocation: '/settings');
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: IronLogApp(routerOverride: router),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Theme Brightness'), findsOneWidget);
      expect(find.text('2-Color Theme Style'), findsOneWidget);
      expect(find.text('Black & Crimson'), findsOneWidget);

      final beforeApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      final beforePrimary = beforeApp.darkTheme!.colorScheme.primary;

      await tester.tap(find.text('Black & Crimson'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 250));

      final afterApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(afterApp.darkTheme!.colorScheme.primary, isNot(beforePrimary));

      router.go('/statistics');
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.text('Monthly'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 180)),
      );
      await tester.pump();
      expect(find.text('Completed Sets'), findsOneWidget);
      expect(find.text('Active Days'), findsOneWidget);

      await tester.tap(find.text('Yearly'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 180)),
      );
      await tester.pump();
      expect(find.text('Annual Workouts'), findsOneWidget);
      expect(find.text('Total Reps'), findsOneWidget);
      expect(find.text('Longest Streak'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(db.close);
    },
  );
}
