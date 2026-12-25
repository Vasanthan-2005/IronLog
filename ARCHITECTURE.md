# IRONLOG Architecture

IRONLOG is organized into three clean top-level directories:

- **Backend API (`backend/`)**: Dependency-lean Node.js HTTP service (`src/server.mjs`, `src/cloud_store.mjs`, `src/security.mjs`, `src/vision_analyzer.mjs`) deployed on Render (`render.yaml` -> `rootDir: backend`) backed by MongoDB Atlas & Gemini Vision.
- **Mobile App (`mobile/`)**: Offline-first Flutter + Android native Filament 3D anatomy tracker (`mobile/lib/`, `mobile/android/`, `mobile/assets/`, `mobile/test/`, `mobile/pubspec.yaml`) powered by Drift (SQLite) and background cloud sync.
- **Website (`website/`)**: React 19 + Vite + Three.js (`website/src/`, `website/vercel.json`) telemetry dashboard and interactive 3D anatomy explorer. It uses the app's 3D models from `mobile/assets/anatomy/` and has its own pictures in `website/public/anatomy/`; `website/src/utils/anatomyTint.ts` is a port of the app's colours.

Inside `mobile/lib/`, the Flutter app uses a **feature-first, layered architecture** enforcing clean separation across presentation, domain, data, and core layers.

## Directory Layout

```text
lib/
├── core/
│   ├── anatomy/         # AnatomyHighlight + AnatomyTint (one set of colours for the 2D map and the 3D body), AnatomyTouchModel (which muscle was tapped), AnatomyCatalog
│   ├── animations/      # ExerciseAnimationRegistry: which demonstration belongs to an exercise, and what to do in it
│   ├── exercise3d/      # ExerciseMotionCatalog (all recorded movements), exercise_motion_match (most similar movement for custom exercises), motion_muscles, athlete choice
│   ├── errors/          # Typed AppFailure hierarchy (Database, Validation, NotFound, Backup, Media)
│   ├── providers/       # Riverpod DI graph & core streams (app_providers.dart, completedWorkoutsProvider)
│   ├── router/          # GoRouter StatefulShellRoute + nested/modal routes (app_router.dart)
│   ├── services/        # WorkoutFeedbackService (local notifications, sounds, wakelock, set & milestone haptics), IdleWorkoutWatcher
│   ├── theme/           # AppColors, ThemeVariantPalette (8 two-color palettes), AppSpacing, AppRadius, AppTypography, AppTheme
│   ├── utils/           # UnitConverter (grams, mm, bps, tenths, Epley 1RM, volume)
│   └── widgets/         # ExerciseMotionPlayer (3D demonstration), ExercisePicture, ExerciseAnimation, AppButton, AppIconButton, AppCard, AppTextField, AppChip, AppBottomSheet, AppDialog, AnatomicalBodyMap (2D, front and back as two views)
├── data/
│   ├── database/        # AppDatabase (30 Drift tables, schema v17, PRAGMA foreign_keys = ON), workout_rows (stored sets and exercises as the app calculates with them)
│   ├── repositories/    # Drift repository implementations & AnalyticsService
│   └── seed/            # ExerciseSeedCatalog (12 muscle groups, 169 exercises, tags) & RoutineSplitTemplates (1–7 day splits)
├── domain/
│   ├── entities/        # Immutable domain entities across user, exercise, routine, workout, measurement, analytics
│   ├── enums/           # ExerciseType, EquipmentType, SetType, WorkoutStatus, PersonalRecordType, units
│   ├── repositories/    # 7 repository interfaces
│   └── services/        # TrainingCalculators (progressive overload), TrainingStatistics and TrainingInsights, muscle engagement, energy estimate, ActivityCalculator
└── features/
    ├── onboarding/      # SplashScreen, OnboardingScreen, ProfileSetupScreen (with N-day split setup), MainShellScreen
    ├── home/            # HomeScreen dashboard
    ├── exercises/       # ExerciseLibraryScreen, ExerciseDetailScreen (Summary/History/How to), CustomExerciseFormScreen
    ├── routines/        # WorkoutsRoutinesScreen (with Multi-Day Split sheet), RoutineDetailScreen, RoutineBuilderScreen
    ├── workouts/        # WorkoutInteractionCoordinator, ActiveWorkoutScreen, WorkoutSummaryScreen
    ├── activities/      # Cardio & sports: ActivityPickerScreen, ActivityFormScreen, ActivityDetailScreen, ActivityProgressScreen, charts; pictures only through activity_demo.dart
    ├── history/         # HistoryScreen (list + calendar), WorkoutDetailScreen, EditCompletedWorkoutScreen
    ├── statistics/      # StatisticsScreen (dashboard for today, week, month), exercises, cardio and sports, reports
    ├── measurements/    # MeasurementsScreen, ProgressPhotosScreen (camera + ghost overlay + comparisons)
    ├── nutrition/       # NutritionDashboardScreen (meals), food list, photo analysis
    ├── profile/         # ProfileScreen (header, calendar, links), profile picture
    └── settings/        # SettingsScreen, BackupScreen
```

## Key Invariants

- **Persistence**: All mutations go through repository classes backed by Drift transactions.
- **Fixed-Precision Units**: Weights are persisted in grams (`int`), distances/body lengths in millimeters (`int`), body fat in basis points (`int`), and RPE in tenths (`int`) to eliminate binary floating-point equality issues.
- **Timestamp-Driven Timers**: Active workout elapsed duration and rest timer countdowns are derived from persisted UTC epoch timestamps (`startedAtMs`, `pausedAtMs`, `accumulatedPausedMs`, `activeTimerStartedAtMs`) rather than in-memory counters.
- **Forgotten Workouts**: `workouts.last_entry_at_ms` is written with each entry. `workout_idle_rule.dart` alone decides: 25 minutes without an entry end the workout 5 minutes after the last one. The open app checks with a timer and when it comes back to the front; a job of Android (`DailySyncSchedulerNative.kt`) does it while the app is closed. Finishing is one transaction that only an active workout passes, so two checks at once finish it once. A set that is saved after the end still counts. A workout without a finished set is discarded, not put into the history.
- **Historical Isolation**: `WorkoutExercises` stores snapshots (`exerciseNameSnapshot`, `exerciseTypeSnapshot`, `equipmentSnapshot`, `primaryMuscleIdSnapshot`) and `Workouts.routineId` uses `KeyAction.setNull`, ensuring historical workouts remain immutable when routines or custom exercises change.

## 3D Exercise Demonstrations

Each exercise is a small recording, not a model or a video of its own:

- `mobile/assets/exercise3d/athlete_{male,female}.glb`: two rigged athletes with one material per muscle. The still bodies of the anatomy view are in `assets/anatomy/`.
- `gym/*.glb`: about 230 pieces of equipment, shared by all exercises and sports.
- `motions.bin` and `motions.json`: joint angles and equipment positions of every movement for both athletes, plus timing, cues, camera and muscles. Keys are the last digits of the exercise id, or a name such as `swimming`.
- `pictures/<key>_<m|f>.webp`: start position (left half) and end position (right half) for lists.

`ExerciseMotionPlayer` (Dart) has the controls and decides the colours; `ExerciseMotionPlatformView` (Kotlin, Filament) draws the scene. Cardio activities use the same player through `activity_demo.dart`. Without native 3D the player shows the pictures.

To add or change an exercise, use `tools/exercise3d`. `test/exercise_motion_test.dart` fails when an exercise has no movement or picture.

## Muscle Activation

A number from the training log, not a measurement of muscle activity, and the app says so.

- `training_effort.dart` turns each completed set into hard sets (repetitions, weight against the best estimated single lift, set type).
- `muscle_engagement.dart` says how much each of the 26 muscles works in an exercise.
- The sum is set against what is a lot for that muscle in the chosen time. The same scale and colours are used on the 2D body, the 3D body and in the panel of a muscle.

## Cardio & Sports

An activity is one row of `activity_logs`; workouts never contain one.

- **Types** (`ActivityType`) have stored ids that never change. Each has an `ActivityProfile`: the fields it offers, pace or speed, and the limits for checking. A type only a newer app knows is shown as "Other" and stays stored as it is.
- **Units**: distances in metres, elevation and pool length in millimetres, seconds for time. Pace and speed are not stored; they follow from distance and duration.
- **Start time**: with `date_only` set only the day (`date_key`) counts. `started_at_ms` is then noon, for sorting, and never shown.
- **Totals and records** are worked out from the entries whenever they change, so nothing has to be updated after an edit or deletion. "Fastest average pace, 5 km or more" is the best average over a whole entry of at least 5 km, not the fastest 5 km within one.

## Cloud Sync

SQLite is what the app reads and writes; the cloud holds a copy per user.

- **Finding changes**: `CloudRecordSync` compares every record with `sync_shadow`, the last version the cloud confirmed, and queues differences in `sync_queue`. Screens do not have to queue anything.
- **Never in the way**: looking for changes takes no lock, and records are compared inside SQLite. Queueing and restoring write a few records per transaction, each group with its marks in `sync_shadow`, so a set can be ticked in between. The cursor moves only after everything is written; an interrupted restore goes on with the next sync. `test/sync_background_test.dart` covers this.
- **When**: shortly after a change, when the connection comes back, when the app opens, and every five minutes while it is open. If the app is closed with changes waiting, Android's JobScheduler starts the upload; it does not run next to the open app.
- **Uploading**: `POST /api/v1/sync/push` stores records by user and id, so repeats create nothing. Only acknowledged records leave the queue; failures are retried with backoff.
- **Downloading**: `GET /api/v1/sync/pull?sinceMs=` returns what changed since the cursor, including deletions. The newest change to a record wins.
- **Deleting**: a deleted record leaves its collection. `deleted_tombstones` tells the other phones, keeps older copies from coming back, and holds a full copy (`snapshot`) for recovery.
- **Checking**: `GET /api/v1/sync/inventory` lists what is stored. "Synced" is shown only when nothing is waiting and every confirmed record is listed; anything missing is sent again.
- **Photos**: `PUT` and `GET /api/v1/sync/photos/:id`.
- **Older app versions** send a whole row without the columns they do not know. A missing column counts as "no change" in `CloudRecordSync`, and `keepActivityDetails` in the backend keeps the stored details of an activity. The backend is therefore deployed before a new app version.
- **Sign-in** restores everything before anything is uploaded, so defaults cannot replace real values.
- **Sign-out** uploads first, then removes the user's data from the phone. If that is impossible the user can stay signed in, or lock the data on the phone until the same account returns.
