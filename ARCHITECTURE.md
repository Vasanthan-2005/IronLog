# IRONLOG Architecture

IRONLOG is organized into three clean top-level directories:

- **Backend API (`backend/`)**: Dependency-lean Node.js HTTP service (`src/server.mjs`, `src/cloud_store.mjs`, `src/security.mjs`, `src/vision_analyzer.mjs`) deployed on Render (`render.yaml` -> `rootDir: backend`) backed by MongoDB Atlas & Gemini Vision.
- **Mobile App (`mobile/`)**: Offline-first Flutter + Android native Filament 3D anatomy tracker (`mobile/lib/`, `mobile/android/`, `mobile/assets/`, `mobile/test/`, `mobile/pubspec.yaml`) powered by Drift (SQLite) and background cloud sync.
- **Website (`website/`)**: React 19 + Vite + Three.js (`website/src/`, `website/vercel.json`) telemetry dashboard and interactive 3D anatomy explorer. It uses the app's 3D models from `mobile/assets/anatomy/`; `website/src/utils/anatomyTint.ts` is a port of the app's colours.

Inside `mobile/lib/`, the Flutter app uses a **feature-first, layered architecture** enforcing clean separation across presentation, domain, data, and core layers.

## Directory Layout

```text
lib/
├── core/
│   ├── anatomy/         # AnatomyHighlight + AnatomyTint (one set of colours for the 2D map and the 3D body), AnatomyTouchModel (which muscle was tapped), AnatomyCatalog
│   ├── animations/      # ExerciseSpriteAtlas (21 articulated 3D limb/torso PNG sprites + front/back atlas), ExerciseAnimationRegistry (169 specs), 3D matte-studio AnatomicalRigPainter
│   ├── errors/          # Typed AppFailure hierarchy (Database, Validation, NotFound, Backup, Media)
│   ├── providers/       # Riverpod DI graph & core streams (app_providers.dart, completedWorkoutsProvider)
│   ├── router/          # GoRouter StatefulShellRoute + nested/modal routes (app_router.dart)
│   ├── services/        # WorkoutFeedbackService (local notifications, WAV audio, wakelock, set & milestone haptics)
│   ├── theme/           # AppColors, ThemeVariantPalette (8 two-color palettes), AppSpacing, AppRadius, AppElevation, AppTypography, AppTheme
│   ├── utils/           # UnitConverter (grams, mm, bps, tenths, Epley 1RM, volume)
│   └── widgets/         # ExerciseAnimation, AppButton, AppIconButton, AppCard, AppTextField, AppChip, AppBottomSheet, AppDialog, AnatomicalBodyMap (3D front/back atlas)
├── data/
│   ├── database/        # AppDatabase (21 Drift tables, v1->v2->v3->v4->v5 migration, PRAGMA foreign_keys = ON)
│   ├── repositories/    # Drift repository implementations & AnalyticsService
│   └── seed/            # ExerciseSeedCatalog (12 muscle groups, 169 exercises, tags) & RoutineSplitTemplates (1–7 day splits)
├── domain/
│   ├── entities/        # Immutable domain entities across user, exercise, routine, workout, measurement, analytics
│   ├── enums/           # ExerciseType, EquipmentType, SetType, WorkoutStatus, PersonalRecordType, units
│   ├── repositories/    # 7 repository interfaces
│   └── services/        # TrainingCalculators (plate calculator, warm-up ramp, progressive overload engine)
└── features/
    ├── onboarding/      # SplashScreen, OnboardingScreen, ProfileSetupScreen (with N-day split setup), MainShellScreen
    ├── home/            # HomeScreen dashboard
    ├── exercises/       # ExerciseLibraryScreen, ExerciseDetailScreen (Summary/History/How to), CustomExerciseFormScreen
    ├── routines/        # WorkoutsRoutinesScreen (with Multi-Day Split sheet), RoutineDetailScreen, RoutineBuilderScreen
    ├── workouts/        # WorkoutInteractionCoordinator, ActiveWorkoutScreen, WorkoutSummaryScreen
    ├── history/         # HistoryScreen (list + calendar), WorkoutDetailScreen, EditCompletedWorkoutScreen
    ├── statistics/      # StatisticsScreen (anatomical heat map + monthly/yearly), SetCountMuscleScreen, MuscleDistributionChartScreen, MuscleDistributionBodyScreen, MainExercisesScreen
    ├── measurements/    # MeasurementsScreen, ProgressPhotosScreen (camera + ghost overlay + comparisons)
    ├── utilities/       # PlateCalculatorScreen, WarmupCalculatorScreen
    ├── profile/         # ProfileScreen hub
    └── settings/        # SettingsScreen, BackupScreen
```

## Key Invariants

- **Persistence**: All mutations go through repository classes backed by Drift transactions.
- **Fixed-Precision Units**: Weights are persisted in grams (`int`), distances/body lengths in millimeters (`int`), body fat in basis points (`int`), and RPE in tenths (`int`) to eliminate binary floating-point equality issues.
- **Timestamp-Driven Timers**: Active workout elapsed duration and rest timer countdowns are derived from persisted UTC epoch timestamps (`startedAtMs`, `pausedAtMs`, `accumulatedPausedMs`, `activeTimerStartedAtMs`) rather than in-memory counters.
- **Historical Isolation**: `WorkoutExercises` stores snapshots (`exerciseNameSnapshot`, `exerciseTypeSnapshot`, `equipmentSnapshot`, `primaryMuscleIdSnapshot`) and `Workouts.routineId` uses `KeyAction.setNull`, ensuring historical workouts remain immutable when routines or custom exercises change.

## Cloud Sync

SQLite is what the app reads and writes; the cloud holds a copy per user.

- **Finding changes**: `CloudRecordSync` compares every record with `sync_shadow`, the last version the cloud confirmed, and queues differences in `sync_queue`. Screens do not have to queue anything.
- **Uploading**: `POST /api/v1/sync/push` stores records by user and id, so repeats create nothing. Only acknowledged records leave the queue; failures are retried with backoff.
- **Downloading**: `GET /api/v1/sync/pull?sinceMs=` returns what changed since the cursor, including deletions. The newest change to a record wins.
- **Deleting**: a deleted record leaves its collection. `deleted_tombstones` tells the other phones, keeps older copies from coming back, and holds a full copy (`snapshot`) for recovery.
- **Checking**: `GET /api/v1/sync/inventory` lists what is stored. "Synced" is shown only when nothing is waiting and every confirmed record is listed; anything missing is sent again.
- **Photos**: `PUT` and `GET /api/v1/sync/photos/:id`.
- **Sign-in** restores everything before anything is uploaded, so defaults cannot replace real values.
- **Sign-out** uploads first, then removes the user's data from the phone. If that is impossible the user can stay signed in, or lock the data on the phone until the same account returns.
