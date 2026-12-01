# IRONLOG Database Schema

- **Engine**: SQLite via `drift` (`2.35.4`) + `drift_flutter` (`0.3.1`)
- **Schema Version**: `5` (with `onUpgrade` migration from v1→v2→v3→v4→v5 including `user_settings.rest_timer_enabled`, `user_settings.theme_variant`, and additive seed integrity upgrades)
- **Foreign Keys**: Enforced via `PRAGMA foreign_keys = ON` in `beforeOpen`
- **Keys & Timestamps**: UUID `TEXT PRIMARY KEY`, UTC epoch milliseconds `INTEGER`

## Implemented Tables (21 / 21)

| # | Table | Purpose | Key Constraints / Indexes |
| --- | --- | --- | --- |
| 1 | `user_profiles` | Athlete display name, height (mm), target weight (g), weekly goal, onboarding flag | PK `id` |
| 2 | `user_settings` | Theme mode, 2-color `theme_variant`, units, week start, rest duration, `rest_timer_enabled`, timer audio/volume, RPE, superset/PR toggles | PK `id` |
| 3 | `muscle_groups` | 12 canonical muscle/modality categories | Unique index `idx_muscle_groups_slug` |
| 4 | `exercises` | Built-in & custom exercises with type, equipment, increment (g), archive timestamp | Indexes on `name`, `primary_muscle_id`, `equipment`, `exercise_type`; FK `primary_muscle_id` (`restrict`) |
| 5 | `exercise_muscles` | Primary & secondary muscle links per exercise | Composite PK `(exercise_id, muscle_group_id)`, cascade delete |
| 6 | `exercise_media` | Anatomical rig URIs and user-uploaded custom exercise image paths | Index on `exercise_id`, cascade delete |
| 7 | `exercise_notes` | Personal cues and pinned exercise notes | Index on `exercise_id`, cascade delete |
| 8 | `routine_folders` | Ordered routine grouping folders | PK `id` |
| 9 | `routines` | Reusable workout templates with folder reference and stable `sort_order` | Index on `folder_id`; FK `folder_id` (`setNull`) |
| 10 | `routine_exercises` | Ordered template exercises with `superset_group_id` and `superset_order` | Index on `routine_id`; FK `routine_id` (`cascade`), `exercise_id` (`restrict`) |
| 11 | `routine_sets` | Planned target weight (g), reps, rep range (`min_reps`–`max_reps`), duration, distance, rest | Index on `routine_exercise_id`, cascade delete |
| 12 | `workouts` | Active, completed, or discarded sessions plus persisted stopwatch & rest timer timestamps | Indexes on `status`, `started_at_ms`, `routine_id`; FK `routine_id` (`setNull`) |
| 13 | `workout_exercises` | Independent exercise snapshots preserving historical names, types, and supersets | Indexes on `workout_id`, `exercise_id`; FK `workout_id` (`cascade`), `exercise_id` (`restrict`) |
| 14 | `workout_sets` | Logged sets: weight (g), reps, duration (s), distance (mm), RPE (tenths), type, completion | Indexes on `workout_exercise_id`, `is_completed`, cascade delete |
| 15 | `personal_records` | Computed PRs (`heaviest_weight`, `estimated_1rm`, `best_reps`, set/workout volume, duration, distance) | Indexes on `(exercise_id, record_type)`, `workout_id` |
| 16 | `body_measurements` | Partial-entry body weight (g), body fat (bps), and 14 circumference metrics (mm) | Index on `measured_at_ms` |
| 17 | `progress_photos` | Private local file references + pose metadata; `measurement_id` uses `setNull` | Index on `taken_at_ms`; FK `measurement_id` (`setNull`) |
| 18 | `workout_tags` | Seeded & custom workout tags | Unique index `idx_workout_tags_name` |
| 19 | `workout_tag_links` | Many-to-many workout tag links | Composite PK `(workout_id, tag_id)`, cascade delete |
| 20 | `workout_events` | Audit trail of workout start/edit/complete/discard events | Index on `workout_id`, cascade delete |
| 21 | `backup_metadata` | Export audit history (version, timestamp, record counts) | PK `id` |
