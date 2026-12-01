# IRONLOG — Premium Offline Workout Tracker

IRONLOG is a production-focused, offline-first Android strength and workout tracking application built with Flutter, Dart, Riverpod, GoRouter, and Drift (SQLite).

## Environment & Versions

- **Flutter SDK**: 3.47.1 (`stable`)
- **Dart SDK**: 3.13.1
- **Android Application ID**: `com.ironlog.app`
- **Android `minSdk`**: 24
- **Android `compileSdk`**: 37 (`targetSdk`: 36)
- **Java**: OpenJDK 17.0.20 (Temurin)

## Dependency Evaluation (Phase 0)

All core dependencies are pinned in `pubspec.lock`:

| Category | Packages | Notes |
| --- | --- | --- |
| State & DI | `flutter_riverpod`, `riverpod_annotation`, `riverpod_generator` | Reactive providers and code-generated DI |
| Navigation | `go_router` | Declarative nested, shell, and modal routing |
| Persistence | `drift`, `drift_flutter`, `drift_dev` | Type-safe SQLite with transactions and migrations |
| Models & Codegen | `freezed_annotation`, `freezed`, `json_annotation`, `json_serializable`, `build_runner` | Immutable domain models and versioned JSON backup serialization |
| Charts & Visuals | `fl_chart`, `flutter_svg` | Analytics charts and original vector assets |
| Utilities | `uuid`, `intl`, `collection`, `path_provider` | UUID primary keys, formatting, canonical storage paths |
| Media & Export | `image_picker`, `camera`, `share_plus`, `file_picker` | Progress photo capture/selection and local backup import/export |
| Workout Timer & Lifecycle | `flutter_local_notifications`, `just_audio`, `wakelock_plus`, `flutter_timezone` | Rest timer notifications, audio cues, screen-awake control |
| Testing & Linting | `flutter_test`, `integration_test`, `flutter_lints`, `mocktail` | Automated unit, widget, and integration tests |

### Omitted Package Note

- `sqlite3_flutter_libs` was evaluated and **omitted as a direct dependency** because `drift_flutter` (`^0.3.1`) depends on `sqlite3` `^3.0.0` (which uses Dart native assets/hooks directly) and pins `sqlite3_flutter_libs: ^0.6.0+eol` as a deprecated marker package.

## Project Setup & Build

```bash
flutter pub get
dart format .
flutter analyze
flutter test
flutter build apk --debug
```

### Windows Cross-Drive Note

When the project directory (`D:\ironlog`) and Pub cache (`C:\Users\<user>\AppData\Local\Pub\Cache`) reside on different drives, `android/gradle.properties` sets `kotlin.incremental=false` to prevent Kotlin incremental cache relative-path failures across drive roots.
