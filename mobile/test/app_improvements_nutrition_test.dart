import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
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
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/seed/nutrition_food_catalog.dart';
import 'package:ironlog/data/services/nutrition_vision_service.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/exercises/exercise_detail_screen.dart';
import 'package:ironlog/features/history/history_screen.dart';
import 'package:ironlog/features/history/workout_detail_screen.dart';
import 'package:ironlog/features/home/home_screen.dart';
import 'package:ironlog/features/nutrition/enter_food_screen.dart';
import 'package:ironlog/features/nutrition/food_photo_analysis_screen.dart';
import 'package:ironlog/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:ironlog/features/profile/profile_screen.dart';
import 'package:ironlog/features/workouts/active_workout_screen.dart';
import 'package:ironlog/main.dart';

import 'package:path/path.dart' as p;

import 'support/while_running.dart';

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
        expect(find.byTooltip('Nutrition'), findsOneWidget);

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
          find.text('Nutrition'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Nutrition'), findsOneWidget);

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
        await whileRunning(tester, () async {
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
        expect(find.text('Progress'), findsOneWidget);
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
        expect(find.text('Progress'), findsOneWidget);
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

        // Search Tamil, Indian, vegetable & fruit staples offline
        final riceHits = await nutRepo.searchFoods('rice');
        expect(
          riceHits.any((f) => f.id == 'food-white-rice-cooked'),
          isTrue,
        );
        expect(
          (await nutRepo.searchFoods('pongal')).any(
            (f) => f.id == 'food-ven-pongal',
          ),
          isTrue,
        );
        expect(
          (await nutRepo.searchFoods('murungakkai')).any(
            (f) => f.id == 'food-drumstick-raw',
          ),
          isTrue,
        );
        expect(
          (await nutRepo.searchFoods('watermelon')).any(
            (f) => f.id == 'food-watermelon',
          ),
          isTrue,
        );
        expect(
          (await nutRepo.searchFoods('kothu parotta')).any(
            (f) => f.id == 'food-kothu-parotta',
          ),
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
            mealSlot: MealSlot.first,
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
              mealSlot: const MealSlot(2),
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
              mealSlot: const MealSlot(2),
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
        expect(summary.entriesByMeal[MealSlot.first]!.length, 1);
        expect(summary.entriesByMeal[const MealSlot(2)]!.length, 1);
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
      'NutritionDashboardScreen lists the meals, stops at today, and logs a food offline',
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

        expect(find.text('Nutrition'), findsOneWidget);

        // Next Day button is disabled on Today (future dates blocked)
        final nextBtn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
        );
        expect(nextBtn.onPressed, isNull);

        final dashScroll = find.byType(Scrollable).first;
        for (final meal in ['Meal 1', 'Meal 2', 'Meal 3', 'Meal 4', 'Add Meal']) {
          await tester.scrollUntilVisible(find.text(meal), 120, scrollable: dashScroll);
          expect(find.text(meal), findsOneWidget);
        }

        // Open separate Enter Food screen offline
        await tester.tap(find.text('Add Food'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('By Hand'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(EnterFoodScreen),
            matching: find.text('Meal 1'),
          ),
        );
        await tester.pump();

        await tester.enterText(
          find.byType(TextField).first,
          'Idli',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Idli (Steamed Rice & Lentil Cake)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final entryScroll = find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last;
        await tester.scrollUntilVisible(
          find.text('Save'),
          200,
          scrollable: entryScroll,
        );
        await tester.tap(find.text('Save'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // The list of foods is gone, the entry is there.
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(EnterFoodScreen), findsNothing);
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
                initialMeal: const MealSlot(2),
                initialImageBytes: pngBytes,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.scrollUntilVisible(
          find.text('Read the Photo'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Read the Photo'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.scrollUntilVisible(
          find.text('No Internet Connection'),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('No Internet Connection'), findsOneWidget);
        expect(find.text('Enter by Hand'), findsOneWidget);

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
              foodId: 'food-chapati-phulka',
              caloriesLow: 160,
              caloriesHigh: 230,
              alternatives: ['food-poori'],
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
                initialMeal: const MealSlot(2),
                initialImageBytes: pngBytes,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.scrollUntilVisible(
          find.text('Read the Photo'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Read the Photo'));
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
        expect(find.text('These Are Estimates'), findsOneWidget);
        expect(find.text('Whole Wheat Chapati'), findsOneWidget);
        expect(find.text('Probably 160 to 230 kcal'), findsOneWidget);
        expect(find.textContaining('Clearly seen'), findsOneWidget);
        expect(find.text('Poori / Puri (Deep-Fried)'), findsOneWidget, reason: 'the look-alike');
        await tester.scrollUntilVisible(
          find.text('Toor Dal'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Toor Dal'), findsOneWidget);
        expect(find.textContaining('not in the food list'), findsOneWidget);

        // User edits Chapati portion from 2 -> 4 before saving (scales macros proportionally)
        final editFirstFinder = find.byTooltip('Edit').first;
        await tester.ensureVisible(editFirstFinder);
        await tester.pump();
        await tester.tap(editFirstFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField));
        String text(int i) => tester.widget<TextFormField>(fields.at(i)).controller!.text;
        Future<void> choose(String unit) async {
          await tester.tap(find.byType(DropdownButtonFormField<FoodMeasurementUnit>));
          await tester.pumpAndSettle();
          await tester.tap(find.text(unit).last);
          await tester.pumpAndSettle();
        }

        // Another unit is the same food: 2 pieces are 70 g, and twice as much has twice the calories.
        final kcal = [for (var i = 0; i < fields.evaluate().length; i++) i].firstWhere((i) => text(i) == '192');
        await choose('g');
        expect((text(1), text(kcal)), ('70', '192'));
        await tester.enterText(fields.at(1), '140');
        await tester.pump();
        expect(text(kcal), '384');
        await choose('pc');
        expect((text(1), text(kcal)), ('4', '384'));
        await tester.enterText(fields.at(1), '2');
        await tester.pump();
        expect(text(kcal), '192');

        await tester.enterText(fields.at(1), '4');
        await tester.pump();
        await tester.tap(find.text('Apply'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.textContaining('384 kcal'), findsWidgets);

        await tester.scrollUntilVisible(
          find.text('Save (2)'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Save (2)'));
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
        expect(checkRows.map((r) => r.foodId).toSet(), {'food-chapati-phulka', null});
        expect(checkRows.every((r) => r.mealType == 'meal_2'), isTrue);
        expect(
          checkRows.fold<double>(0, (s, r) => s + r.caloriesKcal),
          closeTo(552, 1),
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );

    test(
      'HttpNutritionVisionService health check works cleanly with local LAN HTTP server',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((req) async {
          if (req.uri.path == '/health') {
            req.response
              ..statusCode = 200
              ..headers.contentType = ContentType.json
              ..write(
                jsonEncode({
                  'status': 'ok',
                  'visionConfigured': true,
                }),
              );
          } else {
            req.response.statusCode = 404;
          }
          await req.response.close();
        });

        final service = HttpNutritionVisionService(
          httpClientFactory: () => HttpOverrides.runWithHttpOverrides(
            () => HttpClient(),
            _DirectHttpOverrides(),
          ),
        );
        final res = await service.checkServerHealth(
          customBackendBaseUrl: '127.0.0.1:${server.port}',
        );
        expect(res.ok, isTrue);
        expect(res.visionConfigured, isTrue);
      },
    );

    test(
      'HttpNutritionVisionService follows HTTP 307 redirect on analyze-image POST cleanly',
      () async {
        final targetServer =
            await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => targetServer.close(force: true));
        targetServer.listen((req) async {
          if (req.method == 'POST' &&
              req.uri.path == '/api/v1/nutrition/analyze-image') {
            req.response
              ..statusCode = 200
              ..headers.contentType = ContentType.json
              ..write(
                jsonEncode({
                  'requestId': 'r-307',
                  'provider': 'mock',
                  'analyzedAtMs': 1700000000000,
                  'estimateDisclaimer': 'Estimates only.',
                  'uncertaintyNotes': [],
                  'items': [
                    {
                      'id': 'i1',
                      'name': 'Idli',
                      'quantity': 2,
                      'unit': 'piece',
                      'estimatedGrams': 90,
                      'caloriesKcal': 131,
                      'proteinGrams': 4.1,
                      'carbsGrams': 27.0,
                      'fatGrams': 0.5,
                      'fiberGrams': 2.0,
                      'confidence': 'high',
                    },
                  ],
                }),
              );
          } else {
            req.response.statusCode = 404;
          }
          await req.response.close();
        });

        final redirectServer =
            await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => redirectServer.close(force: true));
        redirectServer.listen((req) async {
          req.response
            ..statusCode = 307
            ..headers.set(
              HttpHeaders.locationHeader,
              'http://127.0.0.1:${targetServer.port}/api/v1/nutrition/analyze-image',
            );
          await req.response.close();
        });

        final service = HttpNutritionVisionService(
          connectivityProbe: () async => true,
          httpClientFactory: () => HttpOverrides.runWithHttpOverrides(
            () => HttpClient(),
            _DirectHttpOverrides(),
          ),
        );
        final res = await service.analyzeFoodImage(
          imageBytes: [1, 2, 3, 4],
          mimeType: 'image/jpeg',
          requestId: 'r-307',
          customBackendBaseUrl: 'http://127.0.0.1:${redirectServer.port}',
        );
        expect(res.items.length, 1);
        expect(res.items.single.name, 'Idli');
      },
    );
  });

  group('6. Bodyweight Exercise Volume Live & Summary Integration', () {
    testWidgets(
      'Push-Up adds up volume live in ActiveWorkoutScreen and across WorkoutSummary, ExerciseDetail & Analytics',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await tester.runAsync(() => db.select(db.muscleGroups).get());

        final settingsRepo = SettingsRepositoryImpl(db);
        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final exRepo = ExerciseRepositoryImpl(db);
        final analytics = AnalyticsService(db);
        final pushUp = ExerciseSeedCatalog.exercises.firstWhere(
          (e) => e.name == 'Push-Up',
        );

        late String workoutId;
        await tester.runAsync(() async {
          final p = await settingsRepo.ensureProfile();
          await settingsRepo.saveProfile(
            p.copyWith(currentWeightGrams: 70000),
          );
          final w = await workoutRepo.startEmptyWorkout(name: 'BW Volume Test');
          workoutId = w.workout.id;
          final we = await workoutRepo.addExerciseToWorkout(
            workoutId: workoutId,
            exerciseId: pushUp.id,
          );
          await workoutRepo.updateSet(
            we.sets.first.copyWith(reps: () => 10, isCompleted: true),
          );
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: ActiveWorkoutScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // 70 kg * 0.65 * 10 = 455 kg live Volume shown in telemetry bar & card!
        expect(find.text('455 kg'), findsOneWidget);
        expect(find.textContaining('rest · 455 kg'), findsOneWidget);

        // Dispose widget tree so watchActiveWorkout stream unsubscribes cleanly
        // before running non-FakeAsync DB transaction in test harness.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));

        await tester.runAsync(() async {
          final summary = await workoutRepo.finishWorkout(workoutId);
          expect(summary.totalVolumeGramReps, 455000);
          expect(summary.exercises.single.totalVolumeGramReps, 455000);

          final stats = await analytics.getDashboardStats(
            range: TimeFilterRange.sevenDays,
            todayOnly: true,
          );
          expect(stats.totalVolumeGramReps, 455000);

          final puDetail = await exRepo.getExerciseDetail(pushUp.id);
          expect(puDetail.totalVolumeGramReps, 455000);
        });

        await tester.runAsync(db.close);
      },
    );
  });

  group('7. Audited Nutrition Database Integrity, Separations & Editable Servings', () {
    test(
      'every food item passes schema, source metadata, macro consistency, search & separation rules',
      () {
        const items = NutritionFoodCatalog.items;
        expect(items.length, greaterThan(350));

        final ids = <String>{};
        final names = <String>{};
        for (final item in items) {
          expect(ids.add(item.id), isTrue, reason: 'Duplicate ID: ${item.id}');
          expect(
            names.add(item.name),
            isTrue,
            reason: 'Duplicate name: ${item.name}',
          );
          expect(item.caloriesPer100.isFinite && item.caloriesPer100 >= 0, isTrue);
          expect(item.proteinPer100.isFinite && item.proteinPer100 >= 0, isTrue);
          expect(item.carbsPer100.isFinite && item.carbsPer100 >= 0, isTrue);
          expect(item.fatPer100.isFinite && item.fatPer100 >= 0, isTrue);
          // Fibre stays empty where the source has none, instead of a guess.
          expect(item.fiberPer100 ?? 0, greaterThanOrEqualTo(0), reason: item.id);
          expect(
            item.proteinPer100 + item.carbsPer100 + item.fatPer100,
            lessThanOrEqualTo(100.5),
            reason: 'Impossible macro sum >100g on ${item.id}',
          );
          expect(item.gramsPerUnit, isNotEmpty);
          for (final g in item.gramsPerUnit.values) {
            expect(g > 0, isTrue, reason: 'Non-positive serving weight on ${item.id}');
          }
          expect(item.sourceName.isNotEmpty, isTrue, reason: 'Missing sourceName on ${item.id}');
          expect(item.sourceReference.isNotEmpty, isTrue, reason: 'Missing sourceReference on ${item.id}');
          expect(item.preparationState.isNotEmpty, isTrue, reason: 'Missing preparationState on ${item.id}');
          expect(item.lastVerifiedDate, startsWith('2026-12-'));

          final atwater = (item.proteinPer100 * 4) +
              (item.carbsPer100 * 4) +
              (item.fatPer100 * 9);
          // Tables count fibre in different ways, and alcohol has calories of its own.
          final fibre = 2 * (item.fiberPer100 ?? 0);
          final alcohol = item.id == 'food-beer' ? 3.9 * 7 : 0.0;
          final allowed = math.max(12.0, atwater * 0.14);
          expect(
            [
              (item.caloriesPer100 - atwater - alcohol).abs(),
              (item.caloriesPer100 - atwater - alcohol - fibre).abs(),
            ].reduce(math.min),
            lessThanOrEqualTo(allowed),
            reason: '${item.id}: ${item.caloriesPer100} kcal do not fit its protein, carbs and fat',
          );
        }

        // Verify required preparation state & species separations
        expect(NutritionFoodCatalog.itemsById.containsKey('food-white-rice-raw'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-white-rice-cooked'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-brown-rice-raw'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-brown-rice-cooked'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-chicken-breast-raw'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-chicken-breast-cooked'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-chicken-thigh-cooked'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-chicken-with-skin-cooked'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-whole-egg-raw'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-boiled-egg'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-egg-white'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-toor-dal-dry'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-toor-dal-cooked'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-moong-dal-dry'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-moong-dal-cooked'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-soya-chunks-dry'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-soya-chunks-boiled'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-orange'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-sweet-lime-mosambi'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-rohu-raw'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-rohu-cooked'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-salmon-raw'), isTrue);
        expect(NutritionFoodCatalog.itemsById.containsKey('food-salmon-cooked'), isTrue);

        // Legacy combined ID backward compatibility
        expect(
          NutritionFoodCatalog.findById('food-grilled-fish')?.id,
          'food-rohu-cooked',
        );

        // Core searches & cleaned misleading aliases
        for (final q in [
          'Chicken',
          'Rice',
          'Egg',
          'Soya',
          'Chapati',
          'Idli',
          'Dosa',
          'Kozhi kulambu',
          'Thayir sadam',
          'Murungakkai',
          'Orange',
          'Mosambi',
          'Rohu',
          'Salmon',
        ]) {
          expect(
            NutritionFoodCatalog.search(q),
            isNotEmpty,
            reason: 'Expected search hits for "$q"',
          );
        }
        expect(
          NutritionFoodCatalog.search('naan')
              .any((i) => i.id == 'food-tandoori-roti'),
          isFalse,
        );
        expect(
          NutritionFoodCatalog.search('daliya')
              .any((i) => i.id == 'food-rolled-oats'),
          isFalse,
        );
        expect(
          NutritionFoodCatalog.search('lassi')
              .any((i) => i.id == 'food-buttermilk-chaas'),
          isFalse,
        );
        expect(
          NutritionFoodCatalog.search('mosambi')
              .any((i) => i.id == 'food-orange'),
          isFalse,
        );

        // Serving weight & editable customGramsPerUnit math
        final idli = NutritionFoodCatalog.itemsById['food-idli']!;
        final custom2Idli = idli.calculateMacros(
          2,
          FoodMeasurementUnit.piece,
          customGramsPerUnit: 60,
        );
        expect(custom2Idli.estimatedGrams, 120.0);
        expect(custom2Idli.caloriesKcal, 175); // 120/100 * 146 = 175.2 -> 175

        final paneer = NutritionFoodCatalog.itemsById['food-paneer-raw']!;
        final p100g = paneer.calculateMacros(100, FoodMeasurementUnit.grams);
        expect(p100g.caloriesKcal, 305);
        expect(p100g.proteinGrams, 18.9);
        expect(p100g.fatGrams, 24.8);
      },
    );

    testWidgets(
      'shows provenance badge, edits serving weight per piece, logs custom food, and edits legacy records cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await tester.runAsync(() => db.select(db.muscleGroups).get());
        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        final nutRepo = container.read(nutritionRepositoryProvider);

        final todayKey = nutritionDateKey(DateTime.now());
        final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
        // Historical entry referencing legacy combined ID
        const pantryItem = VisionAnalyzedFoodItem(
          tempId: 'v-grams',
          name: 'Grilled Chicken Breast',
          quantity: 1,
          unit: FoodMeasurementUnit.serving,
          estimatedGrams: 100,
          caloriesKcal: 165,
          proteinGrams: 31.0,
          carbsGrams: 0.0,
          fatGrams: 3.6,
          fiberGrams: 0.0,
        );
        final scaledByGrams = pantryItem.scaleToGrams(150);
        expect(scaledByGrams.estimatedGrams, 150.0);
        expect(scaledByGrams.quantity, 1.5);
        expect(scaledByGrams.caloriesKcal, 248);
        expect(scaledByGrams.proteinGrams, 46.5);

        await tester.runAsync(
          () => nutRepo.addFoodEntry(
            FoodEntryEntity(
              id: '',
              loggedDateKey: todayKey,
              loggedAtMs: nowMs,
              mealSlot: const MealSlot(2),
              foodId: 'food-grilled-fish',
              foodName: 'Fish (Legacy Log)',
              quantity: 1,
              unit: FoodMeasurementUnit.serving,
              estimatedGrams: 140,
              caloriesKcal: 221,
              proteinGrams: 30.8,
              carbsGrams: 0,
              fatGrams: 10.4,
              fiberGrams: 0,
              createdAtMs: nowMs,
              updatedAtMs: nowMs,
            ),
          ),
        );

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

        // Legacy record still renders preserved values
        final dashScroll2 = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Fish (Legacy Log)'),
          160,
          scrollable: dashScroll2,
        );
        expect(find.text('Fish (Legacy Log)'), findsOneWidget);
        expect(find.textContaining('221 kcal'), findsWidgets);

        // Open + Enter Food and pick Carrot (Verified IFCT reference)
        await tester.tap(find.text('Add Food'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.enterText(find.byType(TextField).first, 'Carrot');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        await tester.tap(find.text('Carrot (Orange / Red, Raw)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        // Provenance badge + editable serving weight per pc shown
        expect(find.textContaining('Verified reference'), findsOneWidget);
        await tester.tap(find.text('Where the values come from'));
        await tester.pump();
        expect(find.textContaining('IFCT 2017'), findsOneWidget);

        final entryScroll = find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last;
        await tester.scrollUntilVisible(
          find.text('Total: 65 g'),
          120,
          scrollable: entryScroll,
        );
        expect(find.text('Total: 65 g'), findsOneWidget);

        // Change Weight per pc from 65g to 100g -> recalculates calories from 21 to 33 kcal
        final weightField = find.widgetWithText(TextFormField, 'Weight of 1 pc (g)');
        expect(weightField, findsOneWidget);
        await tester.enterText(weightField, '100');
        await tester.pump();
        expect(find.text('Total: 100 g'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, '33'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Save'),
          200,
          scrollable: entryScroll,
        );
        await tester.ensureVisible(find.text('Save'));
        await tester.pump();
        await tester.tap(find.text('Save'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Verify persisted Carrot entry (100g edited serving = 33 kcal) + legacy entry (221 + 33 = 254 kcal)
        final midSummary = await tester.runAsync(
          () => nutRepo.getDailySummary(todayKey),
        );
        expect(midSummary!.entries.length, 2);
        expect(midSummary.totalCaloriesKcal, 254);
        await tester.pump(const Duration(seconds: 1));
        await tester.scrollUntilVisible(
          find.text('Carrot (Orange / Red, Raw)'),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Carrot (Orange / Red, Raw)'), findsOneWidget);
        expect(find.textContaining('33 kcal'), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));

        // Save custom food & log by direct grams through repository cleanly
        await tester.runAsync(() async {
          final savedCustom = await nutRepo.saveCustomFood(
            const FoodCatalogItem(
              id: '',
              name: 'Home Protein Shake Mix',
              category: 'Custom',
              defaultUnit: FoodMeasurementUnit.grams,
              gramsPerUnit: {FoodMeasurementUnit.grams: 100},
              caloriesPer100: 380,
              proteinPer100: 76,
              carbsPer100: 10,
              fatPer100: 4,
              fiberPer100: 2,
              isCustom: true,
            ),
          );
          final customHits = await nutRepo.searchFoods('Protein Shake Mix');
          expect(customHits.any((f) => f.id == savedCustom.id), isTrue);

          final customCalc = savedCustom.calculateMacros(
            50,
            FoodMeasurementUnit.grams,
          );
          expect(customCalc.caloriesKcal, 190);
          expect(customCalc.proteinGrams, 38.0);
          expect(customCalc.estimatedGrams, 50.0);

          await nutRepo.addFoodEntry(
            FoodEntryEntity(
              id: '',
              loggedDateKey: todayKey,
              loggedAtMs: nowMs + 5000,
              mealSlot: const MealSlot(3),
              foodId: savedCustom.id,
              foodName: savedCustom.name,
              quantity: 50,
              unit: FoodMeasurementUnit.grams,
              estimatedGrams: customCalc.estimatedGrams,
              caloriesKcal: customCalc.caloriesKcal,
              proteinGrams: customCalc.proteinGrams,
              carbsGrams: customCalc.carbsGrams,
              fatGrams: customCalc.fatGrams,
              fiberGrams: customCalc.fiberGrams,
              source: FoodEntrySource.manualCustom,
              createdAtMs: nowMs + 5000,
              updatedAtMs: nowMs + 5000,
            ),
          );
          final finalSummary = await nutRepo.getDailySummary(todayKey);
          expect(finalSummary.totalCaloriesKcal, 444);

          container.dispose();
          await db.close();
        });
      },
    );

    testWidgets(
      'The nutrition page says how much of each target is reached, on a tablet too',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1024, 768);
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

        expect(find.textContaining('kcal left'), findsOneWidget);
        for (final part in ['Protein', 'Carbs', 'Fat', 'Fiber']) {
          expect(find.text(part), findsOneWidget);
        }
        // Nothing was eaten, so there is nothing to divide.
        expect(find.textContaining('% from'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );

    testWidgets(
      'WorkoutDetailScreen, HistoryScreen & ExerciseDetailScreen display Bodyweight volume accurately and track Duration-Based exercises in seconds without forcing kg volume',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        await tester.runAsync(() => db.select(db.muscleGroups).get());

        final settingsRepo = SettingsRepositoryImpl(db);
        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final pushUp = ExerciseSeedCatalog.exercises.firstWhere(
          (e) => e.name == 'Push-Up',
        );
        final plank = ExerciseSeedCatalog.exercises.firstWhere(
          (e) => e.name == 'Forearm Plank',
        );

        String? workoutId;
        await tester.runAsync(() async {
          final prof = await settingsRepo.ensureProfile();
          await settingsRepo.saveProfile(prof.copyWith(currentWeightGrams: 70000));
          final w = await workoutRepo.startEmptyWorkout(name: 'BW + Duration Day');
          final wePush = await workoutRepo.addExerciseToWorkout(
            workoutId: w.workout.id,
            exerciseId: pushUp.id,
          );
          await workoutRepo.updateSet(
            wePush.sets.first.copyWith(reps: () => 10, isCompleted: true),
          );
          final wePlank = await workoutRepo.addExerciseToWorkout(
            workoutId: w.workout.id,
            exerciseId: plank.id,
          );
          final sPlank2 = await workoutRepo.addSet(wePlank.id);
          await workoutRepo.updateSet(
            wePlank.sets.first.copyWith(durationSeconds: () => 45, isCompleted: true),
          );
          await workoutRepo.updateSet(
            sPlank2.copyWith(durationSeconds: () => 60, isCompleted: true),
          );
          await workoutRepo.finishWorkout(w.workout.id);
          workoutId = w.workout.id;
        });

        // 1. HistoryScreen displays 455 kg (from Push-Up BW) + hold duration summary
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: const MaterialApp(home: HistoryScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 180)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('BW + Duration Day'), findsOneWidget);
        expect(find.textContaining('455 kg'), findsOneWidget);

        // 2. WorkoutDetailScreen displays Push-Up BW volume (455 kg) AND Plank duration (105s / 1m 45s)
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(home: WorkoutDetailScreen(workoutId: workoutId!)),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 180)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('455 kg'), findsWidgets);
        await tester.scrollUntilVisible(
          find.textContaining('1:45'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('1:45'), findsOneWidget);

        // 3. ExerciseDetailScreen for Forearm Plank shows Longest Hold PR & Total Duration Vol (NO kg boxes)
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(home: ExerciseDetailScreen(exerciseId: plank.id)),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 180)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text('Progress'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.scrollUntilVisible(
          find.text('Best Performance'),
          200,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        // A hold is measured in time. There is no weight to make up.
        expect(find.textContaining('1:00'), findsWidgets);
        expect(find.textContaining(' kg'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );
  });
}

class _DirectHttpOverrides extends HttpOverrides {}
