# IRONLOG Database Schema

> **Current Phase**: Phase 0 (Project Initialization). Drift tables and migrations will be implemented in Phase 2.

## Planned Persistence Architecture

- **Engine**: SQLite via `drift` + `drift_flutter` (`sqlite3` native assets)
- **Primary Keys**: UUID strings (`TEXT PRIMARY KEY`)
- **Timestamps**: UTC epoch milliseconds (`INTEGER`)
- **Canonical Units**:
  - Mass: grams (`INTEGER`, e.g., `1 kg = 1000 g`) — avoids floating-point equality issues
  - Distance: millimeters (`INTEGER`, e.g., `1 m = 1000 mm`)
  - Duration: seconds or milliseconds (`INTEGER`)
- **Integrity Rules**: Foreign keys enforced (`PRAGMA foreign_keys = ON`), explicit indexes for search/history queries, transactions for all multi-record mutations and PR recalculations.

## Planned Tables (Phase 2)

1. `UserProfiles`
2. `UserSettings`
3. `MuscleGroups`
4. `Exercises`
5. `ExerciseMuscles`
6. `ExerciseMedia`
7. `ExerciseNotes`
8. `RoutineFolders`
9. `Routines`
10. `RoutineExercises`
11. `RoutineSets`
12. `Workouts`
13. `WorkoutExercises`
14. `WorkoutSets`
15. `PersonalRecords`
16. `BodyMeasurements`
17. `ProgressPhotos`
18. `WorkoutTags`
19. `WorkoutTagLinks`
20. `WorkoutEvents`
21. `BackupMetadata`
