# Changelog

All notable changes to IRONLOG will be documented in this file.

## [1.2.0] - 2026-12-01

### Added
- Created reusable `ExerciseAnimation` component (`lib/core/widgets/exercise_animation.dart`) supporting smooth looping `AnatomicalRigPainter` human demonstrations, Lottie JSON (`lottie: ^3.8.2`), GIF, WebP, and local/bundled image assets, with responsive layout and Play/Pause toggle.
- Added scalable `ExerciseAnimationRegistry` and modular kinematic specifications under `lib/core/animations/specs/` providing a dedicated, distinct movement animation for every one of the 230 seeded gym exercises (plus dynamic synthesis for user-created custom exercises and runtime asset overrides).
- Integrated `ExerciseAnimation` into `ExerciseDetailScreen`, updated `ExerciseMedia` seed & custom exercise creation URIs, and added lightweight static anatomical pose thumbnails via `ExerciseIllustration` across `ExerciseLibraryScreen`, `MainExercisesScreen`, and `RoutineDetailScreen`.

## [1.1.0] - 2026-12-01

### Added
- Expanded seeded general gym catalog from 156 to **230 original exercises** (adding `Dumbbell Row`, `Bent Over Row (Dumbbell)`, `Shrug (Dumbbell)`, `Floor Press (Dumbbell)`, `Upright Row (Dumbbell)`, `Triceps Pushdown`, `Bicep Curl (Dumbbell)`, `Lateral Raise (Dumbbell)`, `Chin Up`, `Warm Up`, and 64 additional gym/cable/machine/kettlebell movements) with Drift schema v3 seed integrity upgrade.
- Added original custom-painted `AnatomicalBodyMap` (front & back muscle heat map) and `ExerciseDemoCard` (animated pose & highlighted primary/secondary anatomy with play/pause toggle).
- Redesigned `ExerciseDetailScreen` with `Summary` / `History` / `How to` tabs, logging guide dialog, timeframe dropdown (`Last 3 months`, `Year`, `All time`), interactive metric chart (`Heaviest Weight`, `One Rep Max`, `Best Set Volume`, `Session Volume`, `Total Reps`, `Most Reps (Set)`, `Session Reps`, duration/distance metrics), horizontal metric pills, and Personal Records grid.
- Expanded `StatisticsScreen` with the front/back anatomical heat map and `Advanced statistics` navigation to `SetCountMuscleScreen`, `MuscleDistributionChartScreen`, `MuscleDistributionBodyScreen`, and `MainExercisesScreen`.
- Added atomic multi-day split creation (`RoutineRepository.createSplitProgram` & `RoutineSplitTemplates`) supporting 1–7 day splits (e.g. 5-day Power & Hypertrophy and Classic Body-Part splits) in both `ProfileSetupScreen` and `WorkoutsRoutinesScreen`.

### Fixed
- Guarded `AppChip` text layout with `Flexible` + ellipsis overflow handling and `ExerciseDetailScreen` logging guide row wrapping for narrow `360px` screens.
- Safe partial-schema upgrade handling in `AppDatabase.onUpgrade` when upgrading from earlier v1/v2 schemas.

## [1.0.0] - 2026-12-01

### Added
- **Phase 1**: Complete Material 3 dark-first & light theme design system, reusable `App*` UI components, GoRouter 5-tab `StatefulShellRoute` navigation, splash, onboarding, and athlete profile setup.
- **Phase 2**: 21-table Drift SQLite schema with UUID PKs, UTC timestamps, fixed-precision integer units, foreign-key enforcement, v1→v2 migration, 7 repository implementations, and 156-exercise original seed catalog.
- **Phase 3**: Searchable/filterable Exercise Library, Exercise Details (overview, 1RM/volume metrics, chart, history, pinned notes), and Custom Exercise creation/editing/archiving.
- **Phase 4**: Routine Folders, Drag-and-Drop Routine Builder, rep ranges, warm-up presets, routine duplication, and stable Superset/Giant-Set grouping.
- **Phase 5**: Live Workout Engine with immediate SQLite persistence, timestamp-based stopwatch & rest timer recovery, drop-set rest suppression, smart superset scrolling, offline WAV alerts, local notifications, and explicit post-workout routine update confirmation.
- **Phase 6**: Workout History list & monthly calendar, workout detail/edit/duplicate/delete, and transactional Personal Record engine with Epley 1RM and full recalculation.
- **Phase 7**: SQL-aggregated training analytics, `fl_chart` visualizations, time range filters, streaks, and Monthly/Yearly reports.
- **Phase 8**: 16-metric Body Measurements with unit conversions & charts, plus private on-device Progress Photos with camera overlay capture and before/after comparisons.
- **Phase 9**: Deterministic Plate Calculator, Warm-Up Calculator, and Progressive Overload recommendation advisor.
- **Phase 10**: Persisted app settings, versioned JSON backup & transactional restore with strict validation, and CSV exports (workouts, exercise history, measurements, monthly report).

## [0.1.0-phase0] - 2026-12-01

### Added
- Initialized `ironlog` Flutter project (`com.ironlog.app`, `minSdk 24`, original branding, documentation, and pinned `pubspec.lock`).
