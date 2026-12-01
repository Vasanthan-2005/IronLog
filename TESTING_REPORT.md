# IRONLOG Testing Report

## Final Automated & Build Verification (Phases 0–11)

| Check | Command | Result | Details |
| --- | --- | --- | --- |
| Code formatting | `dart format .` | Passed | 80 files formatted cleanly (`0 changed`) |
| Static analysis | `flutter analyze --no-pub` | Passed | `No issues found! (ran in 13.6s)` |
| Unit & Widget test suite | `flutter test --no-pub -r expanded` | Passed | **28/28 tests passed** in 22s across 7 test files (`exercise_animation_test.dart`, `widget_test.dart`, `phase2_database_test.dart`, `phase3_4_exercises_routines_test.dart`, `phase5_live_workout_test.dart`, `phase6_7_8_pr_analytics_body_test.dart`, `phase9_10_utilities_backup_test.dart`) |
| Integration test (`integration_test`) | `flutter test --no-pub integration_test/app_test.dart` | Not Run (Blocked) | Previously exited with code `1` (`No supported devices connected`); `adb devices` & `emulator -list-avds` remain empty |
| Split-per-ABI Android APKs | `flutter build apk --split-per-abi` | Passed | Built `app-armeabi-v7a-release.apk` (`23.9MB` / `25,107,927` B), `app-arm64-v8a-release.apk` (`25.9MB` / `27,157,351` B), and `app-x86_64-release.apk` (`27.4MB` / `28,713,833` B) in `169.9s` |
| Release APK manifest check | `aapt2 dump badging` | Passed | `package: name='com.ironlog.app' versionCode='2001' versionName='1.0.0'`, `minSdkVersion:'24'`, `targetSdkVersion:'36'`, `compileSdkVersion='37'` |
| Live Android emulator / device QA | `adb devices` / `emulator -list-avds` | Not Run (Blocked) | No AVDs or Android `system-images` installed and no physical device connected |

## Automated Test Coverage Breakdown

- **`test/exercise_animation_test.dart`**: Verifies all 230 seeded exercises map explicitly in `ExerciseAnimationRegistry` with unique `motionKey`s (zero generic reuse), authentic equipment/stance mapping (Bench Press, Dumbbell Bicep Curl, Pull-Up, Back Squat, Lat Pulldown, Shoulder Press, Dumbbell Row), format detection & asset overrides (`.json`, `.gif`, `.webp`, `rig://`), custom exercise pose synthesis, Play/Pause widget controls on `320x640` screen, compact list thumbnail rendering, and bundled `Lottie.asset` playback.
- **`test/widget_test.dart`**: Narrow `360x740` responsive layout check (zero overflows), 5-tab `NavigationBar` switching, dark-to-light dynamic theme switching, `ExerciseDetailScreen` (`Summary`/`History`/`How to` tabs + `Recommended Target` + metric pills), `StatisticsScreen` -> `MainExercisesScreen` navigation, 5-day split creation, `Rest Timer Between Sets` settings switch, `CustomExerciseFormScreen` Gallery/Camera photo UI, active workout long-press short-tabs reorder mode, and picker long-press Showcase navigation.
- **`test/phase2_database_test.dart`**: 21-table creation, 230 seeded exercises across 12 muscle groups (including `Dumbbell Row`, `Bent Over Row (Dumbbell)`, `Shrug (Dumbbell)`, `Floor Press (Dumbbell)`, `Upright Row (Dumbbell)`, `Triceps Pushdown`, `Bicep Curl (Dumbbell)`, `Lateral Raise (Dumbbell)`, `Chin Up`, `Warm Up`), foreign-key enforcement, transaction rollback, v1→v4 schema migration (including `rest_timer_enabled`), historical workout immutability across routine edits/deletions, and custom exercise `ExerciseMedia` image path persistence.
- **`test/phase3_4_exercises_routines_test.dart`**: Combined SQL search & filters, custom exercise validation/favorites/pinned notes, folder reordering, routine duplication, superset group invariants, and atomic 5-day `createSplitProgram` persistence.
- **`test/phase5_live_workout_test.dart`**: 3-exercise workout lifecycle with superset smart scrolling, warm-up set, drop-set rest suppression, RPE, persisted rest timer, simulated cold restart recovery via SQLite file reopen, untick rest-timer cancellation, `restTimerEnabled = false` suppression, live overload encouragement detection, post-session comparison metadata, `reorderWorkoutExercises` persistence, and completion/PR summary.
- **`test/phase6_7_8_pr_analytics_body_test.dart`**: Warm-up PR exclusion, duplicate workout PR idempotency, transactional PR recalculation on workout deletion, manual-checked SQL analytics & empty DB safety, partial body measurements & photo preservation.
- **`test/phase9_10_utilities_backup_test.dart`**: Exact/closest plate breakdown, rounded warm-up ramp, deterministic double-progression overload rules, Epley 1RM bounds, full JSON backup/restore round-trip, and corrupted/unsupported/duplicate-UUID rejection.

## Recommended Next Step for On-Device QA

Connect a physical Android device (USB debugging enabled) or create an Android emulator AVD (`sdkmanager` system image + `avdmanager create avd`), then run:

```bash
flutter install --release
flutter test integration_test/app_test.dart
```
