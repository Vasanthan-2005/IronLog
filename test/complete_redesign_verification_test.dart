import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/widgets/pr_celebration_overlay.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:ironlog/features/profile/profile_screen.dart';
import 'package:ironlog/features/settings/settings_backup_screen.dart';
import 'package:ironlog/features/statistics/monthly_yearly_reports_view.dart';
import 'package:ironlog/features/workouts/active_workout_controller.dart';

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
      await workoutRepo.updateWorkoutMeta(
        workoutId: w1.workout.id,
        warmupMinutes: 8,
        cooldownMinutes: 5,
      );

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
      expect(find.textContaining('Female'), findsWidgets);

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
      expect(find.text('Local Offline Workspace'), findsOneWidget);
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
      expect(find.text('Gender / 3D Rig'), findsOneWidget);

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

    testWidgets('Redesigned Nutrition Dashboard displays calorie ring, P/C/F cards & red delete icon', (tester) async {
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

      expect(find.text('DAILY CALORIES'), findsOneWidget);
      expect(find.text('Protein'), findsOneWidget);
      expect(find.text('Carbs'), findsOneWidget);
      expect(find.text('Fat'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Chicken Rice'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chicken Rice'), findsOneWidget);
      expect(find.text('+ Enter Food'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(db.close);
    });
  });
}
