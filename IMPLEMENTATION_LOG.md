# IRONLOG Implementation Log

## Phase 0 — Project Initialization and Requirements
- Created `ironlog` on Flutter `3.47.1` / Dart `3.13.1`, configured `com.ironlog.app`, `minSdk 24`, `compileSdk 37`, core library desugaring, adaptive/legacy icons, and `kotlin.incremental=false` for Windows cross-drive builds.

## Phases 1 & 2 — Design System, Navigation & Drift Persistence
- Built full Material 3 dark-first and light themes (`AppTheme`, `AppColors`, `AppTypography`, `AppSpacing`, `AppRadius`, `AppElevation`) and reusable components (`AppButton`, `AppIconButton`, `AppCard`, `AppTextField`, `AppBottomSheet`, `AppDialog`, `AppChip`, `AppSectionHeader`, `AppEmptyState`, `AppLoadingIndicator`, `AppErrorView`, `ExerciseIllustration`).
- Implemented GoRouter `StatefulShellRoute.indexedStack` across 5 tabs (`Home`, `Workouts`, `History`, `Statistics`, `Profile`) plus modal/detail routes and onboarding (`SplashScreen`, `OnboardingScreen`, `ProfileSetupScreen`).
- Built all 21 Drift tables in `ironlog_tables.dart`, `AppDatabase` (schema v3 with v1→v2→v3 migrations and `_ensureSeedIntegrity()`), `ExerciseSeedCatalog` (12 muscle groups, 230 original exercises), `RoutineSplitTemplates` (1–7 day split presets including 5-day PPL+UL and classic body-part split), and 7 repository implementations.

## Phases 3 & 4 — Exercise Library & Routine Builder
- Implemented reactive search + multi-filter exercise library, custom exercise form with validation & archiving, reusable `ExerciseAnimation` widget (supporting articulated 2D anatomical rigs, Lottie `.json`, `.gif`, `.webp`, `.png`), scalable `ExerciseAnimationRegistry` mapping all 230 built-in exercise IDs to distinct biomechanical movement specs + custom exercise synthesis, `ExerciseMedia` canonical URI wiring, and Hevy-inspired `ExerciseDetailScreen` (`Summary`, `History`, `How to` tabs) with logging guide dialog, timeframe dropdown, interactive metric selector pills + `fl_chart`, Personal Records grid, and pinned notes.
- Implemented routine folders, drag-and-drop routine builder (`SliverReorderableList` with `onReorderItem`), rep ranges, warm-up presets, duplication, stable superset/giant-set grouping, and atomic N-day split generation (`RoutineRepository.createSplitProgram`) wired into both `ProfileSetupScreen` and `WorkoutsRoutinesScreen`.

## Phase 5 — Live Workout Engine
- Implemented crash-safe SQLite autosave active workout logging (`WorkoutRepositoryImpl` + `ActiveWorkoutScreen`), timestamp-derived stopwatch & rest timer, offline WAV timer chimes (`WorkoutFeedbackService`), drop-set rest suppression, smart superset scrolling, and explicit post-finish routine update confirmation (`WorkoutSummaryScreen`).

## Phases 6, 7 & 8 — History, PR Engine, Analytics & Body Tracking
- Implemented workout list & interactive monthly calendar, detail/edit/duplicate/delete flows, and transactional `PersonalRecordRepositoryImpl` recalculation.
- Implemented SQL-backed `AnalyticsService` powering `AnatomicalBodyMap` front/back workload heat map, `StatisticsScreen` + 4 dedicated Advanced Statistics routes (`SetCountMuscleScreen`, `MuscleDistributionChartScreen`, `MuscleDistributionBodyScreen`, `MainExercisesScreen`), `fl_chart` charts, time filters (`7D`..`Custom`), weekly streaks, monthly reports, and yearly reports.
- Implemented partial-entry 16-metric `MeasurementsScreen` and private local `ProgressPhotosScreen` with camera ghost-overlay capture and side-by-side/slider comparison.

## Phases 9 & 10 — Utilities, Settings & Backup Portability
- Implemented deterministic `TrainingCalculators` (exact/closest plate solver, configurable warm-up ramp, double-progression overload engine) and interactive utility screens.
- Implemented persisted `SettingsScreen` and versioned JSON backup/restore + CSV exports (`BackupRepositoryImpl`) with strict validation, duplicate UUID checks, referential checks, path sanitization, and transactional rollback.
