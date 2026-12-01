# Changelog

All notable changes to IRONLOG will be documented in this file.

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
