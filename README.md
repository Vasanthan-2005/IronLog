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

## Implemented Features (Phases 0–11)

- **Navigation & Design System**: Material 3 dark-first theme + light/system modes + **8 selectable 2-color theme variants** (`Obsidian & Orange`, `Black & Crimson`, `Midnight & Cobalt`, `Carbon & Volt Lime`, `Onyx & Gold`, `Slate & Cyan`, `Void & Violet`, `Monochrome Steel`), `AppColors`, `ThemeVariantPalette`, `AppTypography` (tabular numeric telemetry), reusable `App*` components, splash/onboarding/profile setup, and persistent 5-tab `StatefulShellRoute` navigation (`Home`, `Workouts`, `History`, `Statistics`, `Profile`) with a live active-workout resume banner.
- **30-Table Drift Database**: UUID primary keys, UTC epoch-ms timestamps, fixed-precision integer units (grams, millimeters, basis points, tenths of RPE), foreign-key constraints (`PRAGMA foreign_keys = ON`), search/query indexes, schema migrations up to v17, and a 169-exercise catalog across 12 muscle/modality groups.
- **Exercise Library & 3D Demonstrations**: Reactive SQL-backed search, combined filters (muscle, equipment, exercise type, favorites, custom) and Gallery/Camera photo upload for custom exercises. All 169 exercises have an animated 3D demonstration with a male and a female athlete and real equipment: play/pause, slow motion, replay, front/side/back camera, free rotation, full screen, coaching cues, start and end marks, main and supporting muscles in the colours of the muscle map. Lists show the start and end position. A custom exercise shows the most similar movement and says so. Long-press opens `ExerciseDetailScreen` (`Summary`, `History`, `How to`, **Recommended Target** pills, charts, Personal Records, pinned notes).
- **Routine Builder, Multi-Day Splits & Supersets**: Routine folders, routine CRUD, duplication, drag-and-drop exercise reordering, rep ranges, target weights/durations, rest timers, warm-up sets, stable superset / giant set groups (`supersetGroupId` + `supersetOrder`), and one-tap **1–7 Day Split** creation (including 5-day Power & Hypertrophy and Body-Part splits) during profile setup or from the Workouts tab.
- **Live Workout Engine**: Start from routine snapshot, empty workout, or previous workout; crash-safe SQLite autosave on every change; long-press exercise header to drag-and-drop short tabs; timestamp-based stopwatch & rest timer recovery; Settings toggle for rest timer between sets; auto-clear timer on set untick; live overload encouragement banner & milestone haptics; drop-set rest suppression; smart superset scrolling; timer sounds that work offline (`android/app/src/main/res/raw/`); wakelock; notification scheduling; and post-session highlights appreciation + explicit routine update confirmation.
- **Forgotten Workouts**: 25 minutes after the last entry the app ends the workout by itself, 5 minutes after that entry, also when it is closed. It says so, and every number can still be changed.
- **Warm-up & Warm-down**: The minutes before and after the exercises of a workout, one number each. They do not count towards sets, volume or records.
- **Cardio & Sports**: 31 activities and any own name, logged separately from gym sessions for today or a past day, with or without a start time. Each shows only the fields that fit it (distance, pace or speed, elevation, pool length and laps, steps, cadence, heart rate, calories). Of duration, distance and pace any two give the third; nothing else is estimated. The history filters gym, cardio and sports; Statistics adds up all training and has a Cardio page with totals, frequency, progress and records. The calendar shows gym in green, cardio in blue, sports in orange and rest days in grey; the charts use the same colours. Every activity and sport has a picture and an animated demonstration.
- **Nutrition**: As many meals a day as eaten (Meal 1, Meal 2, …), each food with amount, serving size, calories, protein, carbs, fat and fiber. A list of about 350 foods with a focus on Tamil Nadu and the rest of India; each value names its source, and recipes show a range. A photo of a plate is read food by food: what it is and how much comes from the photo, the calories come from the list, and the app shows how sure it is and offers dishes that look alike.
- **Cloud Sync**: Every record, setting and photo is uploaded in the background and restored at sign-in, without holding up the app; see `ARCHITECTURE.md`.
- **Workout History & PR Engine**: List & monthly calendar views, multi-criteria filtering, full workout details, historical editing/deletion/duplication, Epley 1RM & multi-category PR engine with warm-up exclusion rules and full transactional recalculation.
- **Statistics**: One page for today, this week (at first) or this month: estimated muscle activation on one figure from the front and one from the back, eight numbers with the change to the period before, charts of volume, sessions, muscle groups, strength, weekly consistency and body weight, and in words what improves, what is neglected and what contributes most. Behind it are pages for one exercise, cardio and sports, and monthly and yearly reports.
- **Body Tracking**: 16 body measurement metrics with partial-entry support, unit conversions (`kg`/`lb`, `cm`/`in`), trend charts, private local progress photos via camera (with ghost overlay) or gallery, and side-by-side / slider overlay before-and-after comparison.
- **Training Help**: Double-progression overload advisor and pinned exercise notes.
- **Settings & Data Portability**: Persisted preferences, versioned JSON backup (`backupVersion: 1`) with strict schema/UUID/referential/path validation and transactional restore, plus CSV exports (workouts, exercise history, cardio and sports, measurements, monthly report).

## Setup & Build Commands

### Monorepo Directory Structure
- `backend/` — Node.js cloud API, authentication, sync engine & nutrition vision backend (`render.yaml`)
- `mobile/` — Flutter & Android native Filament 3D offline-first fitness tracker
- `website/` — React + Vite + Three.js admin telemetry & analytics web console
- `tools/exercise3d/` — Builds the 3D exercise demonstrations (movements, equipment, pictures); see its README

### Mobile App (`mobile/`)
```bash
cd mobile
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format .                       # line width 120, set in analysis_options.yaml
flutter analyze --no-pub
flutter test --no-pub
flutter test --no-pub integration_test/app_test.dart   # first start to running workout, on a connected phone
flutter build apk --split-per-abi
```

Before the first build copy `mobile/.env.example` to `mobile/.env`.

A release is signed with your own key when `mobile/android/key.properties` exists, otherwise with the debug key, which the Play Store refuses:

```properties
storeFile=C:/path/to/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Keep that file and the keystore out of the repository (`.gitignore` covers both) and make a copy of them: without the key no update can be published. An app signed with another key cannot be installed over the present one; sign out first, so that everything is uploaded.

### Backend (`backend/`)
```bash
cd backend
npm install
npm start
npm test
# Also on a real database, and the app against this backend (local MongoDB only):
# TEST_MONGODB_URI=mongodb://127.0.0.1:27017 npm test
# TEST_MONGODB_URI=mongodb://127.0.0.1:27017 flutter test test/cloud_sync_e2e_test.dart   (in mobile/)
```

### Website (`website/`)
```bash
cd website
npm install
npm run dev
npm run build
```

### Windows Cross-Drive Note

When the project directory (`D:\ironlog\mobile`) and Pub cache (`C:\Users\<user>\AppData\Local\Pub\Cache`) reside on different drives, `mobile/android/gradle.properties` sets `kotlin.incremental=false` to avoid Kotlin incremental cache path-root exceptions.
