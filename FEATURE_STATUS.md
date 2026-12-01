# IRONLOG Feature Status & Completion Matrix

> Updated after **Phase 11 — Production QA & Release Build**.
> Features are marked **Completed** only when implemented and verified by automated checks/builds; runtime behaviors requiring a live Android device/emulator are marked **Partially Completed** until verified on-device.

## Phase Completion Matrix

| Phase | Feature Area | Status | Evidence & Notes |
| --- | --- | --- | --- |
| Phase 0 | Project Initialization & Requirements | Partially Completed | Flutter 3.47.1 / Dart 3.13.1 configured, `com.ironlog.app`, `minSdk 24`, `compileSdk 37`, adaptive & density launcher icons, pinned `pubspec.lock`, Git repo. Emulator launch pending AVD/device. |
| Phase 1 | Architecture, Design System & Navigation | Completed | Material 3 dark-first & light themes, reusable `App*` components, GoRouter 5-tab shell + advanced statistics sub-routes, splash, onboarding, N-day starter split setup. Verified on narrow `360x740` screen in `test/widget_test.dart`. |
| Phase 2 | Database, Drift & Repository Foundation | Completed | All 21 Drift tables, foreign keys, indexes, transactions, v1→v2→v3 migration, 7 repository implementations, 230-exercise seed catalog across 12 muscle groups. Verified in `test/phase2_database_test.dart`. |
| Phase 3 | Exercise Library | Completed | Reactive SQL-backed search & combined filters, recent exercises, Hevy-style Exercise Detail (`Summary`, `History`, `How to` tabs), `ExerciseAnimation` + `ExerciseAnimationRegistry` (230 distinct anatomical movement rigs + Lottie JSON/GIF/WebP support), metric selector pills & charts, pinned notes, custom exercise CRUD. Verified in `test/exercise_animation_test.dart`, `test/phase3_4_exercises_routines_test.dart` & `test/widget_test.dart`. |
| Phase 4 | Routine Builder & Programming | Completed | Folders, routine CRUD, 1–7 day split program creator (including 5-day presets), duplication, drag-and-drop reordering, rep ranges, warm-ups, stable superset/giant-set grouping. Verified in `test/phase3_4_exercises_routines_test.dart` & `test/widget_test.dart`. |
| Phase 5 | Live Workout Engine | Partially Completed | SQLite autosave, timestamp stopwatch & rest timer recovery, drop-set suppression, smart superset scrolling, summary & optional routine update verified in `test/phase5_live_workout_test.dart`. Live Android background notification/wakelock/audio behavior awaiting physical device/emulator QA. |
| Phase 6 | Workout History & Personal Records | Completed | List & monthly calendar views, detail/edit/duplicate/delete, Epley 1RM & multi-type PR engine with warm-up rules and transactional recalculation. Verified in `test/phase6_7_8_pr_analytics_body_test.dart`. |
| Phase 7 | Analytics & Statistics | Completed | Front/back anatomical body heat map, Advanced Statistics pages (`Set count per muscle group`, `Muscle distribution (Chart)`, `Muscle distribution (Body)`, `Main exercises`), SQL-backed aggregates, `7D`..`Custom` filters, weekly streaks, `fl_chart` charts, monthly & yearly reports. Verified in `test/phase6_7_8_pr_analytics_body_test.dart` & `test/widget_test.dart`. |
| Phase 8 | Body Measurements & Progress Photos | Partially Completed | 16-metric partial measurement persistence, unit conversion, trend charts, and photo-isolation DB behavior verified in `test/phase6_7_8_pr_analytics_body_test.dart`. Live `camera` hardware capture and `image_picker` gallery flows awaiting device/emulator QA. |
| Phase 9 | Advanced Workout Utilities | Completed | Deterministic plate calculator, configurable warm-up calculator, progressive overload advisor, and exercise notes. Verified in `test/phase9_10_utilities_backup_test.dart`. |
| Phase 10 | Settings, Backup & Data Portability | Partially Completed | Persisted settings, versioned JSON backup/restore validation, and CSV generators verified in `test/phase9_10_utilities_backup_test.dart`. Android `file_picker` / `share_plus` native chooser intents awaiting device/emulator QA. |
| Phase 11 | Production QA & Release Build | Partially Completed | `dart format .`, `flutter analyze --no-pub`, `24/24` unit/widget tests, and `flutter build apk --split-per-abi` (`23.9MB` / `25.8MB` / `27.3MB`) passed. On-device `integration_test` and live emulator visual QA blocked by missing Android AVD/device. |

## Known Limitations

1. **No Connected Android Device or Emulator AVD**: `emulator.exe -list-avds` and `adb devices` returned zero devices, and no Android `system-images` directory is installed in the local SDK. Consequently:
   - `flutter test --no-pub integration_test/app_test.dart` exited with code `1` (`No supported devices connected`).
   - Live on-device verification of Android notifications, audio playback, `wakelock_plus`, `camera`, `image_picker`, `file_picker`, `share_plus`, and release APK installation has not yet been executed.
2. **Release Signing**: `android/app/build.gradle.kts` currently uses the debug signing config for local release APK generation until a production upload keystore is provisioned.
