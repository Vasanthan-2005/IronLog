# Changelog

All notable changes to IRONLOG will be documented in this file.

## [Unreleased] - 2026-12-31

### Added
- Achievements: medals for workouts, streaks, personal records, lifted weight and muscle targets, with what comes next. They are worked out from the finished workouts and stored nowhere, so an edited or deleted workout counts as it is now. The page opens from the profile; new medals appear on the page after a workout.
- A new version of the app is announced by itself: a message opens once for every version, a few seconds after the start or while the app is open. Never during a workout or on top of another page.

### Changed
- A tap anywhere on the 2D body opens the 3D body from that side, with the tapped muscle selected. The same details as before are shown there.
- The app looks for a new version every 15 minutes while it is used, instead of twice a day.

### Performance
- The 3D body turns smoothly: movements follow the frames of the screen, go on for a moment after a swipe and stop at a touch. The bodies have far fewer triangles with the same look, and the picture is only as sharp as the phone can draw in time.
- The page of the 3D body shows a picture of the body until the scene is ready, and nothing behind it is drawn.

## [Unreleased] - 2026-12-25

### Added
- A workout without a new entry for 25 minutes ends by itself, 5 minutes after the last entry, also when the app is closed. A message says so.
- Statistics shows the body as two separate figures, front and back, with a legend. A tap on a muscle or its name shows the details.
- Every sport has a picture and an animated demonstration.
- `tools/exercise3d/AUDIT.md`: the result for each of the 182 demonstrations.
- The server limits photo analyses, sign-ups and admin sign-ins per caller.
- Releases can be signed with an own key (`android/key.properties`).
- Statistics is one dashboard for today, this week (at first) or this month: muscle activation, numbers, charts and what they mean for the training.
- A tap on a muscle of the 3D body shows how much it was trained, with which exercises and why it has its colour.
- Meals are numbered, and a day can have any number of them.
- Many more foods, most of them from Tamil Nadu: 356 in all, each with its source. Recipes show a range.
- The photo analysis reads a plate food by food, takes the calories from the food list, shows how sure it is and offers dishes that look alike.
- A profile picture. It stays on the phone.
- `tools/exercise3d/motion/technique.py` measures every demonstration against ranges for good technique; the result is in `TECHNIQUE.md`.

### Changed
- 29 exercise demonstrations corrected, among them the conventional and Romanian deadlifts, the power clean and the bent-over rear delt fly.
- Exercise demonstrations: positions, joint angles and range of motion corrected where the check found them outside the ranges.
- The 3D and 2D body have shading that follows the shape of each muscle, with the same borders and colours in both.
- Gym is green everywhere, cardio blue, sports orange.
- Warm-up and warm-down are only minutes. Activities logged earlier count towards the minutes, and their names stay in the notes.
- The profile has the personal details on top, then the calendar, then the links. Settings open with the icon.

### Performance
- Sync no longer holds the database: with 420 workouts and 5,000 foods a set waited 113 ms for a scan, now 5 ms. Restoring them locked the app for 16 s, now for at most 0.35 s, and takes 3 s in total (measured on a PC).
- Android no longer starts a second engine for the upload while the app is open.

### Fixed
- The 3D body flickered and jumped while its page was scrolled.
- The server no longer answers with the inner text of an unexpected error.
- The device test (`integration_test/app_test.dart`) expected screens that no longer exist. It now runs with all other tests as well.
- Changing the unit of a food found on a photo from pieces to grams multiplied its calories. It now stays the same food with the same weight.
- The food list and its search show cooked rice, dal and meat before the raw ones, which have up to three times the calories.
- Without a connection the app tried again every second. It now waits longer each time and sends as soon as the connection is back.
- An upload that failed while the app was closed was not repeated before the app was opened.

### Removed
- The warm-up calculator.
- Code, pictures and sounds that nothing used, and the packages lottie, just_audio, timezone, cupertino_icons, freezed, json_serializable, riverpod_generator and mocktail.
- Unencrypted connections of the Android part of the app, and the microphone permission, which a package had added.

## [Unreleased] - 2026-12-24

### Performance
- The exercise animation and the 3D muscle map draw into Flutter textures on their own thread (`StudioView.kt`, `ExerciseMotionView.kt`, `AnatomyView.kt`, `studio_texture.dart`). The former platform views, which slowed scrolling, are gone. The engine and the figures are kept between openings.
- Nothing is drawn while a figure is hidden, still or in the background.
- Statistics are calculated once for each change of the records (`training_statistics.dart`, `exercise_progress.dart`), not inside `build`.
- The live workout reads its exercises with 17 instead of 51 queries, and only the running clock is rebuilt each second.

### Changed
- The exercise page has a fixed stage for the animation, which folds away while scrolling. Its sections open with a tap, a swipe no longer jumps to the history.
- Statistics has the tabs Overview, Exercises, Cardio and Reports, with time ranges from one week to a custom range. The graphs follow the chosen range.
- All other screens share the surfaces, charts, empty states and messages in `lib/core/widgets`.
- `advanced_statistics_screens.dart`, `hevy_statistics_sections.dart` and `activity_progress_sheet.dart` were replaced and removed.

### Fixed
- Two workouts after a double tap, a wrong end time after finishing twice, and sets that moved to another exercise after a replacement.
- Weights, targets and notes that were lost when a split was saved or activated, or a routine was updated.
- Weights with a comma, the date after midnight, streaks across clock changes, and warm-up sets in the weight suggestion.
- Older backups can be restored again.
- A period is compared only with one in which records had already begun, so no more changes of several hundred percent.
- Numbers that were cut off in the routine editor and the live workout with large text.

## [1.4.0] - 2026-12-01

### Added
- **Sculpted 3D ZBrush-Style Anatomy & Exercise Sprites**: Added `ExerciseSpriteAtlas` bundling high-detail front/back studio body renders (`assets/anatomy/body_front.png`, `body_back.png`) and 21 articulated sprite segments (`assets/anatomy/sprites/`). Upgraded `AnatomicalBodyMap` and `AnatomicalRigPainter` + `ExerciseAnimation` onto a matte grey studio wall/baseboard floor stage with tendon-preserving `BlendMode.color`/`srcATop`/`dstIn` worked-muscle glow across all 230 exercises.
- **8 Selectable 2-Color Theme Variants**: Added Drift schema v5 (`user_settings.theme_variant`), `AppThemeVariant` & `ThemeVariantPalette` (dark and light palettes for `Obsidian & Orange`, `Black & Crimson`, `Midnight & Cobalt`, `Carbon & Volt Lime`, `Onyx & Gold`, `Slate & Cyan`, `Void & Violet`, `Monochrome Steel`), and interactive swatch chips in `SettingsScreen`, syncing `Theme.of(context).colorScheme` across charts, rest timer dock, overload banners, and muscle highlights.
- **Reactive Statistics Stream & Report Enrichments**: Added `completedWorkoutsProvider`, time-range filtering in `MuscleDistributionBodyScreen`, date X-axis labels (`DateFormat.MMMd()`) and single-point padding on Overview & Measurement trend charts, plus `Completed Sets`, `Active Days`, `Muscle Breakdown`, and `Top Annual Exercises` sections on Monthly/Yearly reports.

### Fixed
- **Analytics Duration Bias**: Fixed `AnalyticsService.getDashboardStats` `AVG(w.duration_seconds)` to average per distinct workout rather than weighting by completed set row counts.
- **Custom End-Date Inclusive Filter**: Extended `customEndMs` in `StatisticsScreen` to `23:59:59.999` so end-day workouts are included cleanly.
- **Backup Media Preservation**: Fixed `BackupRepositoryImpl.exportFullJsonBackup` / `importFullJsonBackup` to export and restore `exercise_media` entries and normalize missing `themeVariant` / `restTimerEnabled` / `includeWarmupsInPr` fields from legacy backups.
- **Narrow-Screen Overflows**: Fixed responsive flex/ellipsis wrapping in `SettingsScreen` palette chips and `StatisticsScreen` Monthly/Yearly headers and annual PR card on `360x740` viewports.

## [1.3.0] - 2026-12-01

### Added
- **Custom Exercise Image Upload**: Added Gallery & Camera image upload and management in `CustomExerciseFormScreen`, stored in app-documents media storage and linked through `ExerciseMedia` (`ExerciseRepositoryImpl.createCustomExercise` & `updateCustomExercise`).
- **Universal Long-Press Exercise Showcase**: Long-pressing exercises anywhere (including Picker mode and Recent chips) opens `ExerciseDetailScreen` featuring an inline **Recommended Target** sets/reps/rest card (`TrainingCalculators.recommendExercisePrescription`) and exercise description.
- **Short-Tabs Exercise Reordering**: Long-pressing any exercise header in `ActiveWorkoutScreen` activates a collapsed short-tabs `ReorderableListView` (`onReorderItem`) backed by transactional `WorkoutRepository.reorderWorkoutExercises`.
- **Settings Rest Timer Control & Untick Cancellation**: Added Drift schema v4 `user_settings.rest_timer_enabled` + **Rest Timer Between Sets** Settings switch, and ensured unticking a completed set automatically removes the active rest timer.
- **Live & Post-Session Encouragement**: Added real-time overload/volume milestone detection with haptic vibration (`WorkoutFeedbackService.triggerMilestoneHaptic`) and a minimal `AnimatedSwitcher` banner during workouts, plus `Session Highlights` volume/milestone comparisons on `WorkoutSummaryScreen`.
- **3D-Shaded White-Studio Anatomy**: Redesigned `AnatomicalRigPainter` and `ExerciseAnimation` onto a pure white studio stage with 3D-shaded musculature, charcoal shorts, brushed aluminum racks, and 3/4 isometric bench press, pull-up/chin-up (crossed calves), and dumbbell row perspectives.

### Removed
- Removed unused `ExerciseDemoCard` compatibility wrapper from `anatomy_heatmap.dart`.

## [1.2.0] - 2026-12-01

### Added
- Created reusable `ExerciseAnimation` component (`lib/core/widgets/exercise_animation.dart`) supporting smooth looping `AnatomicalRigPainter` human demonstrations, Lottie JSON (`lottie: ^3.8.2`), GIF, WebP, and local/bundled image assets, with responsive layout and Play/Pause toggle.
- Added scalable `ExerciseAnimationRegistry` and modular kinematic specifications under `lib/core/animations/specs/` providing a dedicated, distinct movement animation for every one of the 230 seeded gym exercises (plus dynamic synthesis for user-created custom exercises and runtime asset overrides).
- Integrated `ExerciseAnimation` into `ExerciseDetailScreen`, updated `ExerciseMedia` seed & custom exercise creation URIs, and added lightweight static anatomical pose thumbnails via `ExerciseIllustration` across `ExerciseLibraryScreen`, `MainExercisesScreen`, and `RoutineDetailScreen`.

## [1.1.0] - 2026-12-01

### Added
- Expanded seeded general gym catalog from 156 to **230 original exercises** (adding `Dumbbell Row`, `Bent Over Row (Dumbbell)`, `Shrug (Dumbbell)`, `Floor Press (Dumbbell)`, `Upright Row (Dumbbell)`, `Triceps Pushdown`, `Bicep Curl (Dumbbell)`, `Lateral Raise (Dumbbell)`, `Chin Up`, `Warm Up`, and 64 additional gym/cable/machine/kettlebell movements) with Drift schema v3 seed integrity upgrade.
- Added original custom-painted `AnatomicalBodyMap` (front & back muscle heat map) and `ExerciseDemoCard` (animated pose & highlighted primary/secondary anatomy with play/pause toggle).
- Redesigned `ExerciseDetailScreen` with `Summary` / `History` / `How to` tabs, logging guide dialog, timeframe dropdown (`Last 3 months`, `Year`, `All time`), interactive metric chart (`Heaviest Weight`, `One Rep Max`, `Best Set Volume`, `Session Volume`, `Total Reps`, `Most Reps (Set)`, `Session Reps`, duration/distance metrics), horizontal metric pills, and Personal Records grid.
- Expanded `StatisticsScreen` with the front/back anatomical heat map and `Advanced statistics` navigation to `SetCountMuscleScreen`, `MuscleDistributionChartScreen`, `MuscleDistributionBodyScreen`, and `MainExercisesScreen`.
- Added atomic multi-day split creation (`RoutineRepository.createSplitProgram` & `RoutineSplitTemplates`) supporting 1–7 day splits (e.g. 5-day Power & Hypertrophy and Classic Body-Part splits) in both `ProfileSetupScreen` and `WorkoutsRoutinesScreen`.

### Fixed
- Guarded `AppChip` text layout with `Flexible` + ellipsis overflow handling and `ExerciseDetailScreen` logging guide row wrapping for narrow `360px` screens.
- Safe partial-schema upgrade handling in `AppDatabase.onUpgrade` when upgrading from earlier v1/v2 schemas.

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
