# IRONLOG Architecture

## Architectural Style

IRONLOG follows a **feature-first, layered architecture** with strict separation between presentation, domain, data, and core infrastructure:

```text
lib/
├── core/
│   ├── database/        # Drift database, migrations, transactions, canonical unit helpers
│   ├── errors/          # Typed domain & persistence failures
│   ├── router/          # GoRouter configuration and shell/modal routes
│   ├── theme/           # AppColors, AppTypography, AppSpacing, AppRadius, AppElevation, AppTheme
│   ├── utils/           # Deterministic calculators, timestamp & unit converters
│   └── widgets/         # Shared design-system components
└── features/
    ├── onboarding/      # Splash, onboarding, initial profile setup
    ├── home/            # Dashboard shell & training summary
    ├── exercises/       # Exercise catalog, search/filter, custom exercises, history
    ├── routines/        # Routine folders, builder, supersets, routine snapshots
    ├── workouts/        # Live workout engine, autosave/recovery, stopwatch, rest timer
    ├── history/         # Workout history, calendar, PR engine, historical recalculation
    ├── statistics/      # Analytics aggregations and fl_chart visualizations
    ├── measurements/    # Body measurements and local progress photos
    ├── utilities/       # Plate calculator, warm-up calculator, progressive overload engine
    ├── settings/        # Preferences, theme mode, unit toggles
    └── backup/          # Versioned JSON backup, CSV exports, transactional restore
```

## Layer Responsibilities

1. **Presentation**: Screens, widgets, Riverpod controllers/providers, and immutable UI state. Widgets never contain database queries or business calculations.
2. **Domain**: Immutable entities, enums, repository interfaces, use cases, and deterministic business rules (PR evaluation, progressive overload, plate/warm-up math).
3. **Data**: Drift DAOs, table mappers, DTOs, and repository implementations executing inside explicit SQLite transactions where multi-record integrity is required.
4. **Core**: Database bootstrap, GoRouter navigation graph, Material 3 design system (dark-first with light theme support), typed errors, and reusable UI primitives.

## Key Engineering Guarantees

- **Offline-First**: All core workflows operate locally in SQLite without network access.
- **Canonical Units**: Masses and distances are persisted in fixed-precision integer units (grams and millimeters) and converted only at the UI presentation boundary.
- **Crash-Safe Active Workouts**: Active workout state and timer timestamps are persisted directly in SQLite so navigation, backgrounding, or process death never drops sets.
- **Historical Integrity**: Starting a routine creates an independent workout snapshot; editing routines never mutates past workouts.
