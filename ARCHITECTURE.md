# IRONLOG Architecture

IRONLOG is organized into three production tiers within a unified repository:

- **Mobile App (`lib/`, `android/`, `assets/`, `test/`, `integration_test/`)**: Offline-first Flutter + Android native Filament 3D anatomy tracker powered by Drift (SQLite) and background cloud sync (`pubspec.yaml` remains at root as required by Flutter & Gradle toolchains).
- **Cloud & AI Backend (`backend/`)**: Dependency-lean Node.js HTTP service (`src/server.mjs`, `src/cloud_store.mjs`, `src/security.mjs`, `src/vision_analyzer.mjs`) deployed on Render (`render.yaml`) backed by MongoDB Atlas & Gemini Vision.
- **Web Platform (`admin-web/`)**: React 19 + Vite + Three.js (`src/components/`, `src/api.ts`, `src/swrCache.ts`) dashboard and athlete 3D anatomy telemetry console.

Inside `lib/`, the Flutter app uses a **feature-first, layered architecture** enforcing clean separation across presentation, domain, data, and core layers.

## Directory Layout

```text
lib/
├── core/
│   ├── animations/      # ExerciseSpriteAtlas (21 articulated 3D limb/torso PNG sprites + front/back atlas), ExerciseAnimationRegistry (230 specs), 3D matte-studio AnatomicalRigPainter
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
│   └── seed/            # ExerciseSeedCatalog (12 muscle groups, 230 original exercises, tags) & RoutineSplitTemplates (1–7 day splits)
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
