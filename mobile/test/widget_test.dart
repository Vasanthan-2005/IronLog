import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/exercises/exercise_detail_screen.dart';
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

      final db = AppDatabase(NativeDatabase.memory());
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

      final db = AppDatabase(NativeDatabase.memory());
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

      final statsScroll = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Advanced statistics'),
        200,
        scrollable: statsScroll,
      );
      expect(find.text('Advanced statistics'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Main exercises'),
        200,
        scrollable: statsScroll,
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
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump(const Duration(milliseconds: 150));
        if (find.text('Create 5-Day Split').evaluate().isEmpty &&
            find.textContaining('Bro Split (5)').evaluate().isNotEmpty) {
          break;
        }
      }

      final splitFolderFinder = find.textContaining('Bro Split (5)');
      expect(splitFolderFinder, findsOneWidget);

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

      final db = AppDatabase(NativeDatabase.memory());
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

      // 1. Settings opens categorized hub -> Workout Preferences contains Rest Timer and Data & Synchronization contains Clear All Data.
      expect(find.text('Workout Preferences'), findsOneWidget);
      await tester.tap(find.text('Workout Preferences'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Rest Timer'), findsOneWidget);

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.scrollUntilVisible(
        find.text('Data & Synchronization'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Data & Synchronization'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.scrollUntilVisible(
        find.text('Clear All Data'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Clear All Data'), findsOneWidget);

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
      // Long-pressing an exercise title/card must NOT navigate away; instead it initiates drag-and-drop cleanly.
      await tester.longPress(find.text('Barbell Bench Press'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Barbell Bench Press'), findsOneWidget);

      // Compact reorder mode via overflow menu also works cleanly.
      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Reorder Exercises'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Drag tabs to reorder exercises'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Verify rest timer clock icon toggles rest dock on & off cleanly.
      await tester.tap(find.byTooltip('Start Rest Timer'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byTooltip('Skip Rest'), findsOneWidget);

      await tester.tap(find.byTooltip('Hide Rest Timer'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byTooltip('Skip Rest'), findsNothing);

      // Scroll to Add Exercise, open picker, and long-press an exercise to inspect Showcase.
      await tester.scrollUntilVisible(
        find.text('Add Exercise'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Add Exercise'));
      await tester.pump();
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

      // The 3D demonstration comes first; the target is further down on a small phone.
      final target = find.text('Recommended Target • Primary Strength & Hypertrophy');
      await tester.scrollUntilVisible(
        target,
        100,
        scrollable: find.descendant(of: find.byType(ExerciseDetailScreen), matching: find.byType(Scrollable)).at(1),
      );
      expect(
        target,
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

      final db = AppDatabase(NativeDatabase.memory());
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

      await tester.tap(find.text('Workout Preferences'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Rest Timer Mode'), findsOneWidget);
      expect(find.text('Manual Set Rest Duration'), findsNothing);
      expect(find.text('Between-Exercises Rest'), findsNothing);
      await tester.ensureVisible(find.text('Manual'));
      await tester.pump();
      await tester.tap(find.text('Manual'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.scrollUntilVisible(
        find.text('Manual Set Rest Duration'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Manual Set Rest Duration'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Between-Exercises Rest'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Between-Exercises Rest'), findsOneWidget);

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Appearance & Themes'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.scrollUntilVisible(
        find.text('Black & Crimson'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Black & Crimson'));
      await tester.pump();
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
      expect(find.textContaining('active days'), findsOneWidget);

      await tester.tap(find.text('Yearly'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 180)),
      );
      await tester.pump();
      expect(find.text('Annual Workouts'), findsOneWidget);
      expect(find.text('Sets & Reps'), findsOneWidget);
      expect(find.text('Longest Streak'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(db.close);
    },
  );

  testWidgets(
    'WorkoutSummaryScreen renders hero celebration, worked muscles heatmap, and exercise breakdown cleanly on narrow screen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      await tester.runAsync(() => db.select(db.muscleGroups).get());

      late final WorkoutSummaryResult summary;
      await tester.runAsync(() async {
        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final active = await workoutRepo.startEmptyWorkout(name: 'Push Day');
        final bench = await workoutRepo.addExerciseToWorkout(
          workoutId: active.workout.id,
          exerciseId: ExerciseSeedCatalog.exercises.first.id,
        );
        await workoutRepo.updateSet(
          bench.sets.first.copyWith(
            weightGrams: () => 80000,
            reps: () => 8,
            isCompleted: true,
            completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
        summary = await workoutRepo.finishWorkout(active.workout.id);
      });

      expect(summary.muscleIntensity.containsKey('chest'), isTrue);

      final router = createIronLogRouter(initialLocation: '/home');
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
      await tester.pump(const Duration(milliseconds: 200));

      router.go('/workout/summary', extra: summary);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.text('Push Day'), findsOneWidget);
      expect(find.text('SESSION #1 COMPLETE'), findsOneWidget);
      expect(find.text('Total Volume'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Muscles Worked'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Muscles Worked'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byTooltip('Fullscreen 3D Anatomy'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byTooltip('Fullscreen 3D Anatomy'));
      await tester.pump();
      expect(find.byTooltip('Fullscreen 3D Anatomy'), findsOneWidget);

      // Open rotatable 3D muscle modal and close.
      await tester.tap(find.byTooltip('Fullscreen 3D Anatomy'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('3D Muscular Anatomy'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.scrollUntilVisible(
        find.text('Exercises Logged (1)'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Exercises Logged (1)'), findsOneWidget);

      // Tap activity card to open past & current progression line graph sheet.
      final exerciseCardTitle = find.text('Barbell Bench Press').last;
      await tester.scrollUntilVisible(
        exerciseCardTitle,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(exerciseCardTitle);
      await tester.pump();
      await tester.tap(exerciseCardTitle);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Heaviest Weight History'), findsOneWidget);
      expect(find.text('Sets This Session'), findsOneWidget);
      await tester.ensureVisible(find.text('Close'));
      await tester.pump();
      await tester.tap(find.text('Close'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.runAsync(db.close);
    },
  );
}
