# IRONLOG Architecture

IRONLOG uses a **feature-first, layered architecture** enforcing clean separation across presentation, domain, data, and core layers.

## Directory Layout

```text
lib/
├── core/
│   ├── errors/          # Typed AppFailure hierarchy (Database, Validation, NotFound, Backup, Media)
│   ├── providers/       # Riverpod DI graph & core streams (app_providers.dart)
│   ├── router/          # GoRouter StatefulShellRoute + nested/modal routes (app_router.dart)
│   ├── services/        # WorkoutFeedbackService (local notifications, WAV audio, wakelock, haptics)
│   ├── theme/           # AppColors, AppSpacing, AppRadius, AppElevation, AppTypography, AppTheme
│   ├── utils/           # UnitConverter (grams, mm, bps, tenths, Epley 1RM, volume)
│   └── widgets/         # AppButton, AppIconButton, AppCard, AppTextField, AppChip, AppBottomSheet, AppDialog, etc.
├── data/
│   ├── database/        # AppDatabase (21 Drift tables, v1->v2 migration, PRAGMA foreign_keys = ON)
│   ├── repositories/    # Drift repository implementations & AnalyticsService
│   └── seed/            # ExerciseSeedCatalog (12 muscle groups, 156 original exercises, default tags)
├── domain/
│   ├── entities/        # Immutable domain entities across user, exercise, routine, workout, measurement, analytics
│   ├── enums/           # ExerciseType, EquipmentType, SetType, WorkoutStatus, PersonalRecordType, units
│   ├── repositories/    # 7 repository interfaces
│   └── services/        # TrainingCalculators (plate calculator, warm-up ramp, progressive overload engine)
└── features/
    ├── onboarding/      # SplashScreen, OnboardingScreen, ProfileSetupScreen, MainShellScreen
    ├── home/            # HomeScreen dashboard
    ├── exercises/       # ExerciseLibraryScreen, ExerciseDetailScreen, CustomExerciseFormScreen
    ├── routines/        # WorkoutsRoutinesScreen, RoutineDetailScreen, RoutineBuilderScreen
    ├── workouts/        # WorkoutInteractionCoordinator, ActiveWorkoutScreen, WorkoutSummaryScreen
    ├── history/         # HistoryScreen (list + calendar), WorkoutDetailScreen, EditCompletedWorkoutScreen
    ├── statistics/      # StatisticsScreen (fl_chart visualizations, monthly & yearly reports)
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
