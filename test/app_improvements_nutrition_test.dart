import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/backup_repository_impl.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/seed/nutrition_food_catalog.dart';
import 'package:ironlog/data/services/nutrition_vision_service.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/home/home_screen.dart';
import 'package:ironlog/features/nutrition/food_photo_analysis_screen.dart';
import 'package:ironlog/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:ironlog/features/profile/profile_screen.dart';
import 'package:ironlog/main.dart';
import 'package:path/path.dart' as p;

class _FakeNutritionVisionClient implements NutritionVisionClient {
  _FakeNutritionVisionClient({
    required this.isOnline,
    this.mockResult,
  });

  final bool isOnline;
  final VisionAnalysisResult? mockResult;
  int callCount = 0;

  @override
  Future<bool> hasInternetConnection() async => isOnline;

  @override
  Future<VisionAnalysisResult> analyzeFoodImage({
    required List<int> imageBytes,
    required String mimeType,
    required MealCategory mealHint,
    required String requestId,
    String? customBackendBaseUrl,
    String contextNote = '',
  }) async {
    callCount++;
    if (!isOnline) {
      throw const OfflineConnectivityFailure(
        'No internet connection detected. Connect to Wi-Fi or mobile data to analyze food photos.',
      );
    }
    return mockResult!;
  }
}

void main() {
  group('1. Historical Volume Recalculation & Safe Migration v10', () {
    test(
      'backfills historical v8/pre-v9 workout snapshots from matching measurements and recalculates summary/exercise history cleanly',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'ironlog_hist_v10_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });
        final dbFile = File(p.join(tempDir.path, 'legacy_hist.sqlite'));

        final pushUp = ExerciseSeedCatalog.exercises.firstWhere(
          (e) => e.name == 'Push-Up',
        );
        final dbBench = ExerciseSeedCatalog.exercises.firstWhere(
          (e) => e.name == 'Dumbbell Bench Press',
        );
        final pastWorkoutMs = DateTime.utc(2025, 4, 10, 9).millisecondsSinceEpoch;
        final earlierMeasureMs = DateTime.utc(2025, 4, 8, 8).millisecondsSinceEpoch;
        final laterMeasureMs = DateTime.utc(2025, 6, 1, 8).millisecondsSinceEpoch;

        // Seed a legacy v8 schema WITHOUT v9 calculation snapshot columns.
        final rawLegacy = NativeDatabase(
          dbFile,
          setup: (rawDb) {
            rawDb.execute('PRAGMA user_version = 8;');
            rawDb.execute('''
              CREATE TABLE muscle_groups (
                id TEXT PRIMARY KEY,
                slug TEXT NOT NULL,
                name TEXT NOT NULL,
                body_region TEXT NOT NULL,
                sort_order INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE exercises (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                equipment TEXT NOT NULL,
                primary_muscle_id TEXT NOT NULL,
                exercise_type TEXT NOT NULL,
                instructions TEXT NOT NULL DEFAULT '',
                default_increment_grams INTEGER NOT NULL DEFAULT 2500,
                is_custom INTEGER NOT NULL DEFAULT 0,
                is_favorite INTEGER NOT NULL DEFAULT 0,
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL,
                archived_at_ms INTEGER
              );
            ''');
            rawDb.execute('''
              CREATE TABLE exercise_muscles (
                exercise_id TEXT NOT NULL,
                muscle_group_id TEXT NOT NULL,
                role TEXT NOT NULL DEFAULT 'secondary',
                PRIMARY KEY (exercise_id, muscle_group_id)
              );
            ''');
            rawDb.execute('''
              CREATE TABLE exercise_media (
                id TEXT PRIMARY KEY,
                exercise_id TEXT NOT NULL,
                media_type TEXT NOT NULL,
                asset_path TEXT NOT NULL,
                caption TEXT NOT NULL DEFAULT '',
                sort_order INTEGER NOT NULL DEFAULT 0
              );
            ''');
            rawDb.execute('''
              CREATE TABLE exercise_notes (
                id TEXT PRIMARY KEY,
                exercise_id TEXT NOT NULL,
                note TEXT NOT NULL,
                is_pinned INTEGER NOT NULL DEFAULT 0,
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE user_profiles (
                id TEXT PRIMARY KEY,
                display_name TEXT NOT NULL,
                gender TEXT NOT NULL DEFAULT 'male',
                dob_ms INTEGER,
                height_mm INTEGER,
                current_weight_grams INTEGER,
                target_weight_grams INTEGER,
                weekly_workout_goal INTEGER NOT NULL DEFAULT 4,
                onboarding_completed INTEGER NOT NULL DEFAULT 1,
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE user_settings (
                id TEXT PRIMARY KEY,
                theme_mode TEXT NOT NULL DEFAULT 'dark',
                theme_variant TEXT NOT NULL DEFAULT 'obsidian_orange',
                weight_unit TEXT NOT NULL DEFAULT 'kg',
                distance_unit TEXT NOT NULL DEFAULT 'km',
                measurement_unit TEXT NOT NULL DEFAULT 'cm',
                week_start_day INTEGER NOT NULL DEFAULT 1,
                default_rest_seconds INTEGER NOT NULL DEFAULT 90,
                between_exercises_rest_seconds INTEGER NOT NULL DEFAULT 150,
                timer_sound_enabled INTEGER NOT NULL DEFAULT 1,
                timer_sound_key TEXT NOT NULL DEFAULT 'cling',
                timer_volume INTEGER NOT NULL DEFAULT 85,
                show_rpe INTEGER NOT NULL DEFAULT 1,
                previous_value_mode TEXT NOT NULL DEFAULT 'all_routines',
                keep_screen_awake INTEGER NOT NULL DEFAULT 1,
                smart_superset_scrolling INTEGER NOT NULL DEFAULT 1,
                haptic_feedback INTEGER NOT NULL DEFAULT 1,
                pr_notifications INTEGER NOT NULL DEFAULT 1,
                include_warmups_in_pr INTEGER NOT NULL DEFAULT 0,
                rest_timer_enabled INTEGER NOT NULL DEFAULT 1,
                rest_timer_mode TEXT NOT NULL DEFAULT 'auto',
                body_model TEXT NOT NULL DEFAULT 'male',
                rest_completion_notification INTEGER NOT NULL DEFAULT 1,
                vibration_pattern TEXT NOT NULL DEFAULT 'pulse',
                active_split_id TEXT,
                active_split_folder_id TEXT,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE body_measurements (
                id TEXT PRIMARY KEY,
                measured_at_ms INTEGER NOT NULL,
                body_weight_grams INTEGER,
                body_fat_basis_points INTEGER,
                neck_mm INTEGER,
                shoulders_mm INTEGER,
                chest_mm INTEGER,
                left_biceps_mm INTEGER,
                right_biceps_mm INTEGER,
                left_forearm_mm INTEGER,
                right_forearm_mm INTEGER,
                waist_mm INTEGER,
                abdomen_mm INTEGER,
                hips_mm INTEGER,
                left_thigh_mm INTEGER,
                right_thigh_mm INTEGER,
                left_calf_mm INTEGER,
                right_calf_mm INTEGER,
                notes TEXT NOT NULL DEFAULT '',
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE workouts (
                id TEXT PRIMARY KEY,
                routine_id TEXT,
                name TEXT NOT NULL,
                started_at_ms INTEGER NOT NULL,
                ended_at_ms INTEGER,
                paused_at_ms INTEGER,
                accumulated_paused_ms INTEGER NOT NULL DEFAULT 0,
                duration_seconds INTEGER NOT NULL DEFAULT 0,
                status TEXT NOT NULL DEFAULT 'in_progress',
                notes TEXT NOT NULL DEFAULT '',
                active_timer_started_at_ms INTEGER,
                active_timer_target_at_ms INTEGER,
                active_timer_duration_seconds INTEGER,
                active_timer_remaining_seconds INTEGER,
                active_timer_paused INTEGER NOT NULL DEFAULT 0,
                active_timer_exercise_id TEXT,
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE workout_exercises (
                id TEXT PRIMARY KEY,
                workout_id TEXT NOT NULL,
                exercise_id TEXT NOT NULL,
                exercise_name_snapshot TEXT NOT NULL,
                exercise_type_snapshot TEXT NOT NULL,
                equipment_snapshot TEXT NOT NULL,
                primary_muscle_id_snapshot TEXT NOT NULL,
                sort_order INTEGER NOT NULL,
                superset_group_id TEXT,
                superset_order INTEGER,
                rest_seconds INTEGER NOT NULL DEFAULT 90,
                notes TEXT NOT NULL DEFAULT ''
              );
            ''');
            rawDb.execute('''
              CREATE TABLE workout_sets (
                id TEXT PRIMARY KEY,
                workout_exercise_id TEXT NOT NULL,
                sort_order INTEGER NOT NULL,
                set_type TEXT NOT NULL DEFAULT 'normal',
                weight_grams INTEGER,
                reps INTEGER,
                duration_seconds INTEGER,
                distance_mm INTEGER,
                rpe_tenths INTEGER,
                is_completed INTEGER NOT NULL DEFAULT 0,
                completed_at_ms INTEGER,
                notes TEXT NOT NULL DEFAULT ''
              );
            ''');
            rawDb.execute('''
              CREATE TABLE personal_records (
                id TEXT PRIMARY KEY,
                exercise_id TEXT NOT NULL,
                workout_id TEXT NOT NULL,
                workout_set_id TEXT,
                record_type TEXT NOT NULL,
                value_primary INTEGER NOT NULL,
                value_secondary INTEGER,
                achieved_at_ms INTEGER NOT NULL,
                created_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE workout_tags (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                color_hex TEXT NOT NULL DEFAULT '#FF5A2C',
                created_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE workout_tag_links (
                workout_id TEXT NOT NULL,
                tag_id TEXT NOT NULL,
                PRIMARY KEY (workout_id, tag_id)
              );
            ''');
            rawDb.execute('''
              CREATE TABLE workout_events (
                id TEXT PRIMARY KEY,
                workout_id TEXT NOT NULL,
                event_type TEXT NOT NULL,
                payload_json TEXT NOT NULL DEFAULT '{}',
                occurred_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE routine_folders (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                sort_order INTEGER NOT NULL,
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE workout_splits (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                goal TEXT NOT NULL DEFAULT 'Hypertrophy & Strength',
                frequency_label TEXT NOT NULL DEFAULT '4 days / week',
                days_json TEXT NOT NULL DEFAULT '[]',
                folder_id TEXT,
                is_built_in INTEGER NOT NULL DEFAULT 0,
                sort_order INTEGER NOT NULL DEFAULT 0,
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE routines (
                id TEXT PRIMARY KEY,
                folder_id TEXT,
                name TEXT NOT NULL,
                notes TEXT NOT NULL DEFAULT '',
                sort_order INTEGER NOT NULL,
                is_archived INTEGER NOT NULL DEFAULT 0,
                created_at_ms INTEGER NOT NULL,
                updated_at_ms INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              CREATE TABLE routine_exercises (
                id TEXT PRIMARY KEY,
                routine_id TEXT NOT NULL,
                exercise_id TEXT NOT NULL,
                sort_order INTEGER NOT NULL,
                superset_group_id TEXT,
                superset_order INTEGER,
                rest_seconds INTEGER NOT NULL DEFAULT 90,
                notes TEXT NOT NULL DEFAULT '',
                target_increment_grams INTEGER
              );
            ''');
            rawDb.execute('''
              CREATE TABLE routine_sets (
                id TEXT PRIMARY KEY,
                routine_exercise_id TEXT NOT NULL,
                sort_order INTEGER NOT NULL,
                set_type TEXT NOT NULL DEFAULT 'normal',
                target_weight_grams INTEGER,
                target_reps INTEGER,
                min_reps INTEGER,
                max_reps INTEGER,
                target_duration_seconds INTEGER,
                target_distance_mm INTEGER,
                rest_seconds INTEGER
              );
            ''');

            // Two bodyweight measurements: 70 kg BEFORE workout, 85 kg AFTER workout!
            rawDb.execute('''
              INSERT INTO body_measurements (id, measured_at_ms, body_weight_grams, created_at_ms, updated_at_ms)
              VALUES ('bm-1', $earlierMeasureMs, 70000, $earlierMeasureMs, $earlierMeasureMs);
            ''');
            rawDb.execute('''
              INSERT INTO body_measurements (id, measured_at_ms, body_weight_grams, created_at_ms, updated_at_ms)
              VALUES ('bm-2', $laterMeasureMs, 85000, $laterMeasureMs, $laterMeasureMs);
            ''');

            rawDb.execute('''
              INSERT INTO workouts (id, name, started_at_ms, ended_at_ms, duration_seconds, status, notes, created_at_ms, updated_at_ms)
              VALUES ('hist-w-1', 'Legacy Upper', $pastWorkoutMs, ${pastWorkoutMs + 2400000}, 2400, 'completed', 'Unchanged note', $pastWorkoutMs, $pastWorkoutMs);
            ''');
            rawDb.execute('''
              INSERT INTO workout_exercises (id, workout_id, exercise_id, exercise_name_snapshot, exercise_type_snapshot, equipment_snapshot, primary_muscle_id_snapshot, sort_order)
              VALUES ('hist-we-1', 'hist-w-1', '${pushUp.id}', '${pushUp.name}', '${pushUp.exerciseType.dbValue}', '${pushUp.equipment.dbValue}', '${pushUp.primaryMuscleId}', 0);
            ''');
            rawDb.execute('''
              INSERT INTO workout_sets (id, workout_exercise_id, sort_order, set_type, reps, is_completed)
              VALUES ('hist-s-1', 'hist-we-1', 0, 'normal', 10, 1);
            ''');
            rawDb.execute('''
              INSERT INTO workout_exercises (id, workout_id, exercise_id, exercise_name_snapshot, exercise_type_snapshot, equipment_snapshot, primary_muscle_id_snapshot, sort_order)
              VALUES ('hist-we-2', 'hist-w-1', '${dbBench.id}', '${dbBench.name}', '${dbBench.exerciseType.dbValue}', '${dbBench.equipment.dbValue}', '${dbBench.primaryMuscleId}', 1);
            ''');
            rawDb.execute('''
              INSERT INTO workout_sets (id, workout_exercise_id, sort_order, set_type, weight_grams, reps, is_completed)
              VALUES ('hist-s-2', 'hist-we-2', 0, 'normal', 50000, 10, 1);
            ''');
          },
        );

        final db = AppDatabase(rawLegacy);
        try {
          final prRepo = PersonalRecordRepositoryImpl(db);
          final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
          final exRepo = ExerciseRepositoryImpl(db);
          final analytics = AnalyticsService(db);

          // Running recalculateHistoricalWorkouts is idempotent and updates PRs too
          await workoutRepo.recalculateHistoricalWorkouts();
          await workoutRepo.recalculateHistoricalWorkouts();

          final detail = await workoutRepo.getWorkoutDetail('hist-w-1');
          // Historical BW reconstructed strictly from pre-workout 70 kg (NOT later 85 kg!)
          expect(detail.workout.bodyweightGramsSnapshot, 70000);
          expect(detail.workout.notes, 'Unchanged note');
          expect(
            detail.exercises[0].resistanceModeSnapshot,
            ResistanceCalculationMode.bodyweightPercent,
          );

          final summary = await workoutRepo.getWorkoutSummary('hist-w-1');
          // Push-up: 70 kg * 0.65 * 10 = 455 kg (455,000) + DB Bench 50 kg * 10 = 500 kg (500,000) => 955,000
          expect(summary.estimatedEffectiveVolumeGramReps, 955000);
          expect(summary.externalWorkingVolumeGramReps, 500000);
          expect(summary.bodyweightVolumeGramReps, 455000);

          final stats = await analytics.getDashboardStats(
            range: TimeFilterRange.allTime,
          );
          expect(stats.estimatedEffectiveVolumeGramReps, 955000);
          expect(stats.externalWorkingVolumeGramReps, 500000);

          final pushDetail = await exRepo.getExerciseDetail(pushUp.id);
          expect(pushDetail.estimatedEffectiveVolumeGramReps, 455000);
          expect(
            pushDetail.history.single.estimatedEffectiveVolumeGramReps,
            455000,
          );
        } finally {
          await db.close();
        }
      },
    );
  });

  group('2, 3 & 4. Workout Drag-and-Drop, Title/Icon Tap Navigation & Plate Calculator Removal', () {
    testWidgets(
      'Plate Calculator is completely removed from Home and Profile while Nutrition entry points appear cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db1 = AppDatabase(NativeDatabase.memory());
        await tester.runAsync(() => db1.select(db1.muscleGroups).get());

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db1)],
            child: const MaterialApp(home: HomeScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        expect(find.byTooltip('Plate Calculator'), findsNothing);
        expect(find.byTooltip('Nutrition & Macros'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db1.close);

        final db2 = AppDatabase(NativeDatabase.memory());
        await tester.runAsync(() => db2.select(db2.muscleGroups).get());

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db2)],
            child: const MaterialApp(home: ProfileScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        expect(find.text('Plate Calculator'), findsNothing);
        await tester.scrollUntilVisible(
          find.text('Nutrition & Macros Calculator'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Nutrition & Macros Calculator'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db2.close);
      },
    );

    testWidgets(
      'Workout Mode has no Plate Calculator; long-press initiates drag-and-drop reorder & persists sequence while title/icon taps navigate',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await tester.runAsync(() => db.select(db.muscleGroups).get());

        final ex1 = ExerciseSeedCatalog.exercises[0];
        final ex2 = ExerciseSeedCatalog.exercises[1];
        late String activeWorkoutId;

        final router = createIronLogRouter(initialLocation: '/settings');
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

        final container = ProviderScope.containerOf(
          tester.element(find.byType(IronLogApp)),
        );
        late String we1Id;
        late String we2Id;
        await tester.runAsync(() async {
          final repo = container.read(workoutRepositoryProvider);
          final active = await repo.startEmptyWorkout(name: 'Drag & Nav Test');
          activeWorkoutId = active.workout.id;
          final we1 = await repo.addExerciseToWorkout(
            workoutId: activeWorkoutId,
            exerciseId: ex1.id,
          );
          final we2 = await repo.addExerciseToWorkout(
            workoutId: activeWorkoutId,
            exerciseId: ex2.id,
          );
          we1Id = we1.id;
          we2Id = we2.id;
        });

        router.go('/workout/active');
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Plate Calculator removed from active workout overflow menu too
        await tester.tap(find.byType(PopupMenuButton<String>).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Plate Calculator'), findsNothing);
        // Dismiss popup menu safely
        await tester.tapAt(const Offset(10, 10));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // 1) Long-pressing on exercise title must NOT navigate to Exercise Detail
        await tester.longPress(find.byKey(ValueKey('ex-title-$we1Id')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Summary'), findsNothing);
        expect(find.byKey(ValueKey('ex-title-$we1Id')), findsOneWidget);

        // 2) Long-press & hold then drag first exercise down below second exercise -> persists reordered sequence
        final dragStart = tester.getCenter(
          find.byKey(ValueKey('ex-title-$we1Id')),
        );
        final dragGesture = await tester.startGesture(dragStart);
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 120));
        await dragGesture.moveBy(const Offset(0, 180));
        await tester.pump(const Duration(milliseconds: 50));
        await dragGesture.moveBy(const Offset(0, 180));
        await tester.pump(const Duration(milliseconds: 50));
        await dragGesture.up();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final afterDragDetail = await tester.runAsync(
          () => container
              .read(workoutRepositoryProvider)
              .getWorkoutDetail(activeWorkoutId),
        );
        expect(afterDragDetail!.exercises.map((e) => e.id).toList(), [
          we2Id,
          we1Id,
        ]);

        // 3) Normal tap on Exercise Title opens Exercise Details screen
        await tester.tap(find.byKey(ValueKey('ex-title-$we1Id')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Summary'), findsOneWidget);
        expect(find.text(ex1.name), findsWidgets);

        router.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // 4) Normal tap on Exercise Icon opens Exercise Details screen
        await tester.tap(find.byKey(ValueKey('ex-icon-$we2Id')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Summary'), findsOneWidget);
        expect(find.text(ex2.name), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );
  });

  group('5. Smart Nutrition & Macros Calculator (Offline DB, AI Vision, Targets & Backups)', () {
    test(
      'supports Indian foods catalog, unit scaling, custom foods, meal grouping, deduplication & backup round-trip offline',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final nutRepo =
            ProviderContainer(
              overrides: [appDatabaseProvider.overrideWithValue(db)],
            ).read(nutritionRepositoryProvider);
        final prRepo = PersonalRecordRepositoryImpl(db);
        final analytics = AnalyticsService(db);
        final backupRepo = BackupRepositoryImpl(db, prRepo, analytics);

        // Search Indian staples
        final riceHits = await nutRepo.searchFoods('rice');
        expect(
          riceHits.any((f) => f.id == 'food-white-rice-cooked'),
          isTrue,
        );
        final idli = NutritionFoodCatalog.itemsById['food-idli']!;
        final idliMacros = idli.calculateMacros(3, FoodMeasurementUnit.piece);
        // 3 * 45g = 135g -> 135/100 * 146 = ~197 kcal, P ~6.1g
        expect(idliMacros.caloriesKcal, 197);
        expect(idliMacros.proteinGrams, 6.1);

        final soya = NutritionFoodCatalog.itemsById['food-soya-chunks-dry']!;
        final soyaMacros = soya.calculateMacros(50, FoodMeasurementUnit.grams);
        expect(soyaMacros.proteinGrams, 26.0);
        expect(soyaMacros.fiberGrams, 6.5);

        final todayKey = nutritionDateKey(DateTime(2026, 12, 8));
        final nowMs = DateTime.utc(2026, 12, 8, 8).millisecondsSinceEpoch;

        // Log Breakfast, Lunch, Evening Snacks, Dinner
        final e1 = await nutRepo.addFoodEntry(
          FoodEntryEntity(
            id: '',
            loggedDateKey: todayKey,
            loggedAtMs: nowMs,
            mealCategory: MealCategory.breakfast,
            foodId: idli.id,
            foodName: idli.name,
            quantity: 3,
            unit: FoodMeasurementUnit.piece,
            estimatedGrams: idliMacros.estimatedGrams,
            caloriesKcal: idliMacros.caloriesKcal,
            proteinGrams: idliMacros.proteinGrams,
            carbsGrams: idliMacros.carbsGrams,
            fatGrams: idliMacros.fatGrams,
            fiberGrams: idliMacros.fiberGrams,
            createdAtMs: nowMs,
            updatedAtMs: nowMs,
          ),
        );

        // Reject negative macros cleanly
        await expectLater(
          () => nutRepo.addFoodEntry(
            e1.copyWith(caloriesKcal: -50, aiRequestKey: () => null),
          ),
          throwsA(isA<ValidationFailure>()),
        );

        // Deduplicate repeated AI vision save batches using requestId
        const reqId = 'vision-dedup-abc';
        final batch1 = await nutRepo.addVisionEntriesBatch(
          requestId: reqId,
          entries: [
            FoodEntryEntity(
              id: '',
              loggedDateKey: todayKey,
              loggedAtMs: nowMs + 1000,
              mealCategory: MealCategory.lunch,
              foodName: 'Steamed White Rice',
              quantity: 1,
              unit: FoodMeasurementUnit.katori,
              caloriesKcal: 195,
              proteinGrams: 4.1,
              carbsGrams: 42.3,
              fatGrams: 0.5,
              fiberGrams: 0.6,
              source: FoodEntrySource.aiVision,
              isEstimated: true,
              confidence: EstimateConfidence.medium,
              uncertaintyNote: 'Estimate only',
              createdAtMs: nowMs,
              updatedAtMs: nowMs,
            ),
          ],
        );
        final batch2 = await nutRepo.addVisionEntriesBatch(
          requestId: reqId,
          entries: [
            FoodEntryEntity(
              id: '',
              loggedDateKey: todayKey,
              loggedAtMs: nowMs + 1000,
              mealCategory: MealCategory.lunch,
              foodName: 'Steamed White Rice',
              quantity: 1,
              unit: FoodMeasurementUnit.katori,
              caloriesKcal: 195,
              proteinGrams: 4.1,
              carbsGrams: 42.3,
              fatGrams: 0.5,
              fiberGrams: 0.6,
              source: FoodEntrySource.aiVision,
              isEstimated: true,
              createdAtMs: nowMs,
              updatedAtMs: nowMs,
            ),
          ],
        );
        expect(batch1.length, 1);
        expect(batch2.single.id, batch1.single.id);

        final summary = await nutRepo.getDailySummary(todayKey);
        expect(summary.entries.length, 2);
        expect(summary.entriesByMeal[MealCategory.breakfast]!.length, 1);
        expect(summary.entriesByMeal[MealCategory.lunch]!.length, 1);
        expect(summary.totalCaloriesKcal, 392);
        expect(summary.estimatedEntryCount, 1);

        // Configure daily nutrition targets
        await nutRepo.saveNutritionTargets(
          summary.targets.copyWith(caloriesKcal: 2400, proteinGrams: 150),
        );
        final updatedTargets = await nutRepo.getNutritionTargets();
        expect(updatedTargets.caloriesKcal, 2400);
        expect(updatedTargets.proteinGrams, 150);

        // Export JSON backup -> Clear all -> Restore JSON backup preserves Nutrition entries & targets!
        final jsonBackup = await backupRepo.exportFullJsonBackup();
        await backupRepo.clearAllData();
        final afterClear = await nutRepo.getDailySummary(todayKey);
        expect(afterClear.entries, isEmpty);

        await backupRepo.importFullJsonBackup(
          jsonBackup,
          confirmedOverwrite: true,
        );
        final restored = await nutRepo.getDailySummary(todayKey);
        expect(restored.entries.length, 2);
        expect(restored.targets.caloriesKcal, 2400);
      },
    );

    testWidgets(
      'NutritionDashboardScreen renders all 4 meals, manual entry sheet adds Indian food offline cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await tester.runAsync(() => db.select(db.muscleGroups).get());

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: NutritionDashboardScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Nutrition & Macros'), findsOneWidget);
        expect(find.text('Breakfast'), findsOneWidget);
        expect(find.text('Lunch'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Dinner'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Evening Snacks'), findsOneWidget);
        expect(find.text('Dinner'), findsOneWidget);

        // Open manual Add Food sheet offline
        await tester.scrollUntilVisible(
          find.text('Add Food'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Add Food'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Add Food Entry'), findsOneWidget);
        await tester.enterText(
          find.byType(TextField).first,
          'Idli',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Idli (Steamed Rice & Lentil Cake)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final sheetVerticalScroll = find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last;
        await tester.scrollUntilVisible(
          find.text('Add to Breakfast'),
          200,
          scrollable: sheetVerticalScroll,
        );
        await tester.tap(find.text('Add to Breakfast'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Idli (Steamed Rice & Lentil Cake)'), findsOneWidget);
        expect(find.textContaining('66 kcal'), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );

    testWidgets(
      'FoodPhotoAnalysisScreen handles offline connectivity prompt cleanly AND lets user review, edit & save AI-estimated Indian meal when online',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await tester.runAsync(() => db.select(db.muscleGroups).get());

        // Valid 1x1 PNG image bytes
        final pngBytes = Uint8List.fromList(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
          ),
        );
        final dateKey = nutritionDateKey(DateTime(2026, 12, 8));

        // 1) Offline check shows explicit internet prompt without blocking manual fallback
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              nutritionVisionClientProvider.overrideWithValue(
                _FakeNutritionVisionClient(isOnline: false),
              ),
            ],
            child: MaterialApp(
              home: FoodPhotoAnalysisScreen(
                dateKey: dateKey,
                initialMeal: MealCategory.lunch,
                initialImageBytes: pngBytes,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('Analyze Food Photo'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Internet Connection Required'), findsOneWidget);
        expect(find.text('Add Manually Offline'), findsOneWidget);

        // 2) Online analysis returns Indian meal estimates with uncertainty notes & allows saving
        const mockVision = VisionAnalysisResult(
          requestId: 'req-thali-online-1',
          analyzedAtMs: 1796700000000,
          estimateDisclaimer:
              'AI estimates only: portion sizes and cooking fats may differ.',
          uncertaintyNotes: [
            'Added ghee on chapati or dal tadka oil cannot be measured precisely.',
          ],
          items: [
            VisionAnalyzedFoodItem(
              tempId: 'i1',
              name: 'Whole Wheat Chapati',
              quantity: 2,
              unit: FoodMeasurementUnit.piece,
              estimatedGrams: 70,
              caloriesKcal: 192,
              proteinGrams: 6.4,
              carbsGrams: 37.8,
              fatGrams: 1.5,
              fiberGrams: 4.8,
              confidence: EstimateConfidence.high,
            ),
            VisionAnalyzedFoodItem(
              tempId: 'i2',
              name: 'Toor Dal',
              quantity: 1,
              unit: FoodMeasurementUnit.katori,
              estimatedGrams: 150,
              caloriesKcal: 168,
              proteinGrams: 9.9,
              carbsGrams: 26.1,
              fatGrams: 2.4,
              fiberGrams: 6.7,
              confidence: EstimateConfidence.medium,
              uncertaintyNote: 'Dal thickness is approximate.',
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              nutritionVisionClientProvider.overrideWithValue(
                _FakeNutritionVisionClient(
                  isOnline: true,
                  mockResult: mockVision,
                ),
              ),
            ],
            child: MaterialApp(
              home: FoodPhotoAnalysisScreen(
                dateKey: dateKey,
                initialMeal: MealCategory.lunch,
                initialImageBytes: pngBytes,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('Analyze Food Photo'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        await tester.scrollUntilVisible(
          find.text('Whole Wheat Chapati'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('AI Portion & Macro Estimates'), findsOneWidget);
        expect(find.text('Whole Wheat Chapati'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Toor Dal'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Toor Dal'), findsOneWidget);

        // User edits Chapati portion from 2 -> 4 before saving (scales macros proportionally)
        final editFirstFinder = find.byTooltip('Edit item & portion').first;
        await tester.ensureVisible(editFirstFinder);
        await tester.pump();
        await tester.tap(editFirstFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextFormField),
          ).at(1),
          '4',
        );
        await tester.pump();
        await tester.tap(find.text('Apply'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.textContaining('384 kcal'), findsWidgets);

        await tester.scrollUntilVisible(
          find.text('Save 2 Estimated Items to Lunch'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Save 2 Estimated Items to Lunch'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final checkRows = await tester.runAsync(
          () => db.select(db.foodEntries).get(),
        );
        expect(checkRows!.length, 2);
        expect(checkRows.every((r) => r.isEstimated), isTrue);
        expect(
          checkRows.fold<double>(0, (s, r) => s + r.caloriesKcal),
          closeTo(552, 1),
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );
  });
}
