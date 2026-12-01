# IRONLOG — Premium Offline Workout Tracker

IRONLOG is a completely offline-first, production-grade Android strength and workout tracking application built with Flutter, Dart, Riverpod, GoRouter, and Drift (SQLite).

## Environment & Versions

- **Flutter SDK**: 3.47.1 (`stable`)
- **Dart SDK**: 3.13.1
- **Android Application ID**: `com.ironlog.app`
- **App Label**: `IRONLOG`
- **Android `minSdk`**: 24
- **Android `compileSdk`**: 37 (`targetSdk`: 36)
- **Java**: OpenJDK 17.0.20 (Temurin)

## Implemented Features (Phases 0–10)

- **Navigation & Design System**: Material 3 dark-first theme + light/system theme modes, `AppColors`, `AppTypography` (tabular numeric telemetry), reusable `App*` components, splash/onboarding/profile setup, and persistent 5-tab `StatefulShellRoute` navigation (`Home`, `Workouts`, `History`, `Statistics`, `Profile`) with a live active-workout resume banner.
- **21-Table Drift Database**: UUID primary keys, UTC epoch-ms timestamps, fixed-precision integer units (grams, millimeters, basis points, tenths of RPE), foreign-key constraints (`PRAGMA foreign_keys = ON`), search/query indexes, v1→v2→v3 schema migrations, and a 230-exercise original catalog across 12 muscle/modality groups.
- **Exercise Library & Animated Form Demonstrations**: Reactive SQL-backed search, combined filters (muscle, equipment, exercise type, favorites, custom), recent exercises strip, alphabetical grouping, reusable `ExerciseAnimation` + scalable `ExerciseAnimationRegistry` mapping every seeded exercise ID (`230` distinct movement rigs + Lottie JSON / GIF / WebP support via `lottie`), Hevy-inspired `ExerciseDetailScreen` (`Summary`, `History`, `How to` tabs), interactive metric charts (`Heaviest Weight`, `One Rep Max`, `Best Set Volume`, `Session Volume`, reps/duration/distance), logging guides, Personal Records grid, and pinned notes.
- **Routine Builder, Multi-Day Splits & Supersets**: Routine folders, routine CRUD, duplication, drag-and-drop exercise reordering, rep ranges, target weights/durations, rest timers, warm-up sets, stable superset / giant set groups (`supersetGroupId` + `supersetOrder`), and one-tap **1–7 Day Split** creation (including 5-day Power & Hypertrophy and Body-Part splits) during profile setup or from the Workouts tab.
- **Live Workout Engine**: Start from routine snapshot, empty workout, or previous workout; crash-safe SQLite autosave on every change; timestamp-based stopwatch & rest timer recovery; drop-set rest suppression; smart superset scrolling; offline WAV timer chimes (`assets/audio/`); wakelock; notification scheduling; and explicit post-workout routine update confirmation.
- **Workout History & PR Engine**: List & monthly calendar views, multi-criteria filtering, full workout details, historical editing/deletion/duplication, Epley 1RM & multi-category PR engine with warm-up exclusion rules and full transactional recalculation.
- **Analytics & Reports**: Front/back anatomical muscle heat map, Advanced Statistics breakdown pages (`Set count per muscle group`, `Muscle distribution (Chart)`, `Muscle distribution (Body)`, `Main exercises` frequency ranking), time-filtered (`7D`, `30D`, `90D`, `1Y`, `All`, `Custom`) training metrics, weekly streaks, `fl_chart` charts (volume over time, weekly frequency, sets per muscle group, bodyweight progression), monthly reports, and yearly reports.
- **Body Tracking**: 16 body measurement metrics with partial-entry support, unit conversions (`kg`/`lb`, `cm`/`in`), trend charts, private local progress photos via camera (with ghost overlay) or gallery, and side-by-side / slider overlay before-and-after comparison.
- **Advanced Utilities**: Deterministic plate calculator (exact & closest load), configurable warm-up ramp calculator with barbell/dumbbell rounding, double-progression overload advisor, and pinned exercise notes.
- **Settings & Data Portability**: Persisted preferences, versioned JSON backup (`backupVersion: 1`) with strict schema/UUID/referential/path validation and transactional restore, plus CSV exports (workouts, exercise history, measurements, monthly report).

## Setup & Build Commands

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format .
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --release
flutter build apk --split-per-abi
```

### Windows Cross-Drive Note

When the project directory (`D:\ironlog`) and Pub cache (`C:\Users\<user>\AppData\Local\Pub\Cache`) reside on different drives, `android/gradle.properties` sets `kotlin.incremental=false` to avoid Kotlin incremental cache path-root exceptions.
