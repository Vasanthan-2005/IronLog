import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/widgets/anatomy_heatmap.dart';
import 'package:ironlog/core/widgets/pr_celebration_overlay.dart';
import 'package:ironlog/core/widgets/workout_calendar_widget.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/history/workout_detail_screen.dart';
import 'package:ironlog/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:ironlog/features/profile/profile_screen.dart';
import 'package:ironlog/features/settings/settings_category_screen.dart';
import 'package:ironlog/features/settings/settings_screen.dart';
import 'package:ironlog/features/workouts/active_workout_controller.dart';
import 'package:ironlog/features/workouts/active_workout_screen.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Complete 12-Part Reconstruction Verification', () {
    test('Strict 3 sets [12,10,8] + Bodyweight/Timed retention + Single Warm-Up/Cool-Down minutes', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);

      final benchId = ExerciseSeedCatalog.exercises
          .firstWhere((e) => e.name == 'Barbell Bench Press')
          .id;
      final pushUpId = ExerciseSeedCatalog.exercises
          .firstWhere((e) => e.name == 'Push-Up')
          .id;
      final plankId = ExerciseSeedCatalog.exercises
          .firstWhere((e) => e.name == 'Forearm Plank')
          .id;

      // Session 1: Initial creation & complete with custom reps/duration + warm-up/cool-down
      final w1 = await workoutRepo.startEmptyWorkout(name: 'Day 1 Session');
      for (final (phase, minutes) in [(WorkoutPhase.warmup, 8), (WorkoutPhase.cooldown, 5)]) {
        await workoutRepo.savePhaseActivity(WorkoutPhaseActivityEntity(
          id: '',
          workoutId: w1.workout.id,
          phase: phase,
          name: phase.label,
          durationSeconds: minutes * 60,
        ));
      }

      final bench1 = await workoutRepo.addExerciseToWorkout(
        workoutId: w1.workout.id,
        exerciseId: benchId,
      );
      expect(bench1.sets.map((s) => s.reps).toList(), [12, 10, 8]);

      final push1 = await workoutRepo.addExerciseToWorkout(
        workoutId: w1.workout.id,
        exerciseId: pushUpId,
      );
      expect(push1.sets.map((s) => s.reps).toList(), [12, 10, 8]);

      final plank1 = await workoutRepo.addExerciseToWorkout(
        workoutId: w1.workout.id,
        exerciseId: plankId,
      );
      expect(plank1.sets.map((s) => s.durationSeconds).toList(), [30, 30, 30]);

      // Complete all sets with customized values
      final benchWeights = [60000, 70000, 75000];
      for (var i = 0; i < 3; i++) {
        await workoutRepo.updateSet(
          bench1.sets[i].copyWith(
            weightGrams: () => benchWeights[i],
            reps: () => [12, 10, 6][i],
            isCompleted: true,
            completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
      }
      final bwReps = [24, 20, 16];
      for (var i = 0; i < 3; i++) {
        await workoutRepo.updateSet(
          push1.sets[i].copyWith(
            reps: () => bwReps[i],
            isCompleted: true,
            completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
      }
      final timedSec = [45, 60, 75];
      for (var i = 0; i < 3; i++) {
        await workoutRepo.updateSet(
          plank1.sets[i].copyWith(
            durationSeconds: () => timedSec[i],
            isCompleted: true,
            completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
      }

      final summary = await workoutRepo.finishWorkout(w1.workout.id);
      expect(summary.workout.warmupMinutes, 8);
      expect(summary.workout.cooldownMinutes, 5);
      expect(summary.newRecords, isNotEmpty);

      // Verify warm-up & cool-down sync payload serialization
      final detail1 = await workoutRepo.getWorkoutDetail(w1.workout.id);
      final serialized = SyncOutboxWriter.serializeWorkoutDetail(detail1);
      expect(serialized['warmupMinutes'], 8);
      expect(serialized['cooldownMinutes'], 5);

      // Session 2: Weighted gets strict [12,10,8] + prior weights; BW & Timed retain last reps/duration!
      final w2 = await workoutRepo.startEmptyWorkout(name: 'Day 2 Session');
      final bench2 = await workoutRepo.addExerciseToWorkout(
        workoutId: w2.workout.id,
        exerciseId: benchId,
      );
      expect(bench2.sets.map((s) => s.weightGrams).toList(), [60000, 70000, 75000]);
      expect(bench2.sets.map((s) => s.reps).toList(), [12, 10, 8]);

      final push2 = await workoutRepo.addExerciseToWorkout(
        workoutId: w2.workout.id,
        exerciseId: pushUpId,
      );
      expect(push2.sets.map((s) => s.reps).toList(), [24, 20, 16]);

      final plank2 = await workoutRepo.addExerciseToWorkout(
        workoutId: w2.workout.id,
        exerciseId: plankId,
      );
      expect(plank2.sets.map((s) => s.durationSeconds).toList(), [45, 60, 75]);

      // Live Genuine PR check on Session 2:
      final coord = WorkoutInteractionCoordinator(
        workoutRepository: workoutRepo,
        feedbackService: WorkoutFeedbackService(),
        prRepository: prRepo,
      );
      var d2 = await workoutRepo.getWorkoutDetail(w2.workout.id);
      final benchEx = d2.exercises.firstWhere((e) => e.exerciseId == benchId);
      // Same weight as Session 1 -> NOT a PR!
      final nonPrRes = await coord.toggleSetCompletion(
        detail: d2,
        exercise: benchEx,
        set: benchEx.sets[2],
        smartSupersetScrolling: false,
        hapticEnabled: false,
        restTimerEnabled: false,
        defaultRestSeconds: 90,
      );
      expect(nonPrRes.prAchieved, isNull);

      // Higher weight strictly above prior 75kg best -> genuine Weight PR!
      d2 = await workoutRepo.getWorkoutDetail(w2.workout.id);
      final benchEx2 = d2.exercises.firstWhere((e) => e.exerciseId == benchId);
      final updatedHeavy = benchEx2.sets[1].copyWith(weightGrams: () => 85000);
      await workoutRepo.updateSet(updatedHeavy);
      d2 = await workoutRepo.getWorkoutDetail(w2.workout.id);
      final benchEx3 = d2.exercises.firstWhere((e) => e.exerciseId == benchId);
      final prRes = await coord.toggleSetCompletion(
        detail: d2,
        exercise: benchEx3,
        set: benchEx3.sets[1],
        smartSupersetScrolling: false,
        hapticEnabled: false,
        restTimerEnabled: false,
        defaultRestSeconds: 90,
      );
      expect(prRes.prAchieved, isNotNull);
      expect(prRes.prAchieved!.exerciseName, 'Barbell Bench Press');
    });

    test('Translucent Light Yellow/Orange -> Orange -> Red anatomy palette stays distinct', () {
      final darkPalette = AnatomyThemePalette.fromColorScheme(
        const ColorScheme.dark(primary: Color(0xFFFF5A2C)),
      );
      expect(darkPalette.heatLowColor.toARGB32(), 0xFFFCD34D);
      expect(darkPalette.heatMidColor.toARGB32(), 0xFFFB923C);
      expect(darkPalette.heatHighColor.toARGB32(), 0xFFEF4444);

      final lowOverlay = darkPalette.overlayColorForScore(0.25)!;
      final highOverlay = darkPalette.overlayColorForScore(0.95)!;
      expect(lowOverlay.a, lessThan(0.55));
      expect(highOverlay.a, lessThan(0.75));
      expect(highOverlay.a, greaterThan(lowOverlay.a));
    });

    test('Monthly & Yearly Analytics compute breakdown, deltas, sets, reps, and PRs', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final analytics = AnalyticsService(db);

      final benchId = ExerciseSeedCatalog.exercises
          .firstWhere((e) => e.name == 'Barbell Bench Press')
          .id;
      final w = await workoutRepo.startEmptyWorkout(name: 'Report Audit');
      final bench = await workoutRepo.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: benchId,
      );
      await workoutRepo.updateSet(
        bench.sets[0].copyWith(
          weightGrams: () => 50000,
          reps: () => 12,
          isCompleted: true,
          completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      );
      await workoutRepo.finishWorkout(w.workout.id);

      final now = DateTime.now();
      final mReport = await analytics.getMonthlyReport(
        year: now.year,
        month: now.month,
      );
      expect(mReport.workoutsCompleted, 1);
      expect(mReport.totalVolumeGramReps, 600000);
      expect(mReport.totalReps, 12);

      final yReport = await analytics.getYearlyReport(now.year);
      expect(yReport.totalWorkouts, 1);
      expect(yReport.monthlyBreakdown.length, 12);
      expect(
        yReport.monthlyBreakdown.firstWhere((m) => m.month == now.month).workouts,
        1,
      );
    });

    testWidgets('Settings removes manual 3D gender toggle, Profile & Account render inline details, and PR overlay auto-dismisses', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final settingsRepo = SettingsRepositoryImpl(db);
      await tester.runAsync(() async {
        final profile = await settingsRepo.ensureProfile();
        await settingsRepo.saveProfile(
          profile.copyWith(
            displayName: 'Kavya S',
            gender: BodyModelPreference.female,
            heightMm: 1650,
            currentWeightGrams: 58000,
            weeklyWorkoutGoal: 5,
            onboardingCompleted: true,
          ),
        );
      });
      final authService = CloudAuthSyncService(db, enableBackgroundTimers: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            cloudAuthSyncServiceProvider.overrideWithValue(authService),
          ],
          child: const MaterialApp(
            home: SettingsCategoryScreen(categoryId: 'appearance'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('3D Anatomy Model'), findsNothing);

      // Account shows inline details cleanly without extra click
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            cloudAuthSyncServiceProvider.overrideWithValue(authService),
          ],
          child: const MaterialApp(
            home: SettingsCategoryScreen(categoryId: 'account'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kavya S'), findsWidgets);
      expect(find.text('Your data is only on this phone'), findsOneWidget);
      expect(find.text('Female'), findsWidgets);

      // Top-level Settings has Log Out action cleanly inside Settings
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            cloudAuthSyncServiceProvider.overrideWithValue(authService),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Sign In / Create Account'), 200);
      expect(find.text('Sign In / Create Account'), findsOneWidget);

      // Profile screen displays profile fields directly
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            cloudAuthSyncServiceProvider.overrideWithValue(authService),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kavya S'), findsOneWidget);
      expect(find.text('Gender'), findsOneWidget);

      // PR Celebration Overlay displays and auto-dismisses after duration
      var dismissed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                PrCelebrationOverlay(
                  duration: const Duration(seconds: 3),
                  payload: const PrCelebrationPayload(
                    exerciseName: 'Squat',
                    recordTypeLabel: 'Weight PR',
                    valueLabel: '140 kg × 5',
                    dedupKey: 'test-pr-1',
                  ),
                  onDismissed: () => dismissed = true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('New Personal Record!'), findsOneWidget);
      expect(find.text('140 kg × 5'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(dismissed, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(db.close);
    });

    testWidgets('The nutrition page adds up the foods of the day', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final nutRepo = NutritionRepositoryImpl(db);
      final authService = CloudAuthSyncService(db, enableBackgroundTimers: false);
      final todayKey = nutritionDateKey(DateTime.now());
      await tester.runAsync(() async {
        await nutRepo.addFoodEntry(
          FoodEntryEntity(
            id: 'food-test-1',
            loggedDateKey: todayKey,
            loggedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
            mealCategory: MealCategory.lunch,
            foodName: 'Chicken Rice',
            quantity: 1,
            unit: FoodMeasurementUnit.serving,
            caloriesKcal: 620,
            proteinGrams: 42,
            carbsGrams: 72,
            fatGrams: 16,
            fiberGrams: 4,
            isEstimated: false,
            createdAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
            updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            cloudAuthSyncServiceProvider.overrideWithValue(authService),
          ],
          child: const MaterialApp(home: NutritionDashboardScreen()),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('620'), findsOneWidget);
      expect(find.text('42 of 140 g'), findsOneWidget);
      expect(find.text('Protein'), findsOneWidget);
      expect(find.text('Carbs'), findsOneWidget);
      expect(find.text('Fat'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Chicken Rice'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chicken Rice'), findsOneWidget);
      expect(find.text('Add Food'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(db.close);
    });

    test('createRoutineFromWorkout converts historical workout into Routine + Split Folder & Settings defaults to Sunday', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final settingsRepo = SettingsRepositoryImpl(db);
      final defaultSettings = await settingsRepo.getSettings();
      expect(defaultSettings.weekStartDay, 7);

      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final routineRepo = RoutineRepositoryImpl(db);

      final benchId = ExerciseSeedCatalog.exercises
          .firstWhere((e) => e.name == 'Barbell Bench Press')
          .id;
      final w = await workoutRepo.startEmptyWorkout(name: 'Upper Push Split');
      final bench = await workoutRepo.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: benchId,
      );
      await workoutRepo.updateSet(
        bench.sets[0].copyWith(
          weightGrams: () => 65000,
          reps: () => 10,
          isCompleted: true,
          completedAtMs: () => DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      );
      await workoutRepo.finishWorkout(w.workout.id);

      final folder = await routineRepo.createFolder('Custom 4-Day Split');
      final createdRoutine = await workoutRepo.createRoutineFromWorkout(
        workoutId: w.workout.id,
        name: 'Day 1 · Upper Push',
        folderId: folder.id,
      );

      expect(createdRoutine.name, 'Day 1 · Upper Push');
      expect(createdRoutine.folderId, folder.id);
      expect(createdRoutine.exerciseCount, 1);
      expect(createdRoutine.setCount, 3);

      final rDetail = await routineRepo.getRoutineDetail(createdRoutine.id);
      expect(rDetail.exercises.first.exerciseId, benchId);
      expect(rDetail.exercises.first.sets.first.targetWeightGrams, 65000);
    });

    testWidgets('Sunday calendars, inline warm-up/cool-down card, 2D density & History Make Routine UI work cleanly', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 1. Calendar starts on Sunday
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GymMonthlyCalendarView(
              month: DateTime(2026, 6, 1), // June 1 2026 is Monday -> Sunday offset 1
              dayKinds: const {'2026-6-1': {TrainingKind.gym}},
              onPrevMonth: () {},
              onNextMonth: () {},
              onSelectDay: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('S'), findsNWidgets(2));
      // Day 1 cell under Monday column should be to the right of Sunday header:
      final firstSunX = tester.getCenter(find.text('S').first).dx;
      final monX = tester.getCenter(find.text('M')).dx;
      final day1X = tester.getCenter(find.text('1')).dx;
      expect((day1X - monX).abs(), lessThan(8.0));
      expect(day1X, greaterThan(firstSunX));

      // 2. ActiveWorkoutScreen renders Warm-Up & Cool-Down inside scrollable list with single editable min inputs
      final db = AppDatabase(NativeDatabase.memory());
      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final authService = CloudAuthSyncService(db, enableBackgroundTimers: false);

      late final String wId;
      await tester.runAsync(() async {
        final started = await workoutRepo.startEmptyWorkout(name: 'Card Warmup Check');
        wId = started.workout.id;
        await workoutRepo.addExerciseToWorkout(
          workoutId: wId,
          exerciseId: ExerciseSeedCatalog.exercises.first.id,
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            cloudAuthSyncServiceProvider.overrideWithValue(authService),
          ],
          child: const MaterialApp(home: ActiveWorkoutScreen()),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      final scroll = find.byType(Scrollable).first;
      final warmup = find.byKey(const ValueKey('phase-warmup'));
      final cooldown = find.byKey(const ValueKey('phase-cooldown'));
      Future<void> addActivity(WorkoutPhase phase, String name, String minutes) async {
        final add = find.byKey(ValueKey('add-${phase.dbValue}'));
        await tester.scrollUntilVisible(add, phase == WorkoutPhase.warmup ? -180 : 180, scrollable: scroll);
        await tester.ensureVisible(add);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(add);
        await settle();
        await tester.enterText(find.byKey(const ValueKey('phase-activity-name')), name);
        await tester.enterText(find.byKey(const ValueKey('phase-activity-minutes')), minutes);
        await tester.tap(find.text('Save'));
        await settle();
      }

      // The warm-up is above the first exercise, the cool-down below the last one.
      expect(warmup, findsOneWidget);
      final exerciseName = find.text(ExerciseSeedCatalog.exercises.first.name).first;
      expect(tester.getTopLeft(warmup).dy, lessThan(tester.getTopLeft(exerciseName).dy));
      await addActivity(WorkoutPhase.warmup, 'Rowing', '12');
      expect(find.text('Rowing'), findsOneWidget);
      await tester.scrollUntilVisible(cooldown, 180, scrollable: scroll);
      final exerciseAfterScroll = find.text(ExerciseSeedCatalog.exercises.first.name);
      if (exerciseAfterScroll.evaluate().isNotEmpty) {
        expect(tester.getTopLeft(cooldown).dy, greaterThan(tester.getTopLeft(exerciseAfterScroll.first).dy));
      }
      await addActivity(WorkoutPhase.cooldown, 'Stretching', '7');
      final updatedDetail = await tester.runAsync(() => workoutRepo.getWorkoutDetail(wId));
      expect(updatedDetail!.workout.warmupMinutes, 12);
      expect(updatedDetail.workout.cooldownMinutes, 7);
      expect(updatedDetail.warmupActivities.single.name, 'Rowing');
      expect(updatedDetail.cooldownActivities.single.name, 'Stretching');

      // A finished workout can be made a routine
      await tester.runAsync(() => workoutRepo.finishWorkout(wId));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            cloudAuthSyncServiceProvider.overrideWithValue(authService),
          ],
          child: MaterialApp(home: WorkoutDetailScreen(workoutId: wId)),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Card Warmup Check'), findsWidgets);
      await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Save as Routine'), findsOneWidget);

      // 3. 2D Front & Back Anatomy heatmap renders cleanly
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AnatomicalBodyMap(
              muscleIntensity: {'chest': 0.9, 'back': 0.65, 'shoulders': 0.35},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Front'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(db.close);
    });

    testWidgets('PR & Achievement Sound Studio saves selected theme, volume, and mute preference', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final settingsRepo = SettingsRepositoryImpl(db);
      final authService = CloudAuthSyncService(db, enableBackgroundTimers: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            cloudAuthSyncServiceProvider.overrideWithValue(authService),
          ],
          child: const MaterialApp(
            home: SettingsCategoryScreen(categoryId: 'notifications'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final beastCard = find.byKey(const ValueKey('pr-sound-card-beast_mode'));
      await tester.scrollUntilVisible(beastCard, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.text('When You Set a Record'), findsOneWidget);
      expect(find.text('Victory'), findsOneWidget);
      expect(find.text('Power Up'), findsOneWidget);
      expect(find.text('Beast Mode'), findsOneWidget);

      await tester.tap(beastCard);
      await tester.pumpAndSettle();

      final muteTile = find.text('Record Sound');
      await tester.scrollUntilVisible(muteTile, -100, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(muteTile);
      await tester.pumpAndSettle();

      final saved = await tester.runAsync(() => settingsRepo.getSettings());
      expect(saved!.prSoundKey, 'beast_mode');
      expect(saved.prSoundEnabled, false);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(db.close);
    });
  });
}
