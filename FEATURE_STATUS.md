# IRONLOG Feature Status

> Updated after **Phase 0 — Project Initialization and Requirements**.
> Features are only marked **Completed** once implemented and verified by acceptance tests.

## Phase Overview

| Phase | Scope | Status | Notes |
| --- | --- | --- | --- |
| Phase 0 | Project Initialization & Requirements | Partial (Emulator Pending) | Project created, `com.ironlog.app` configured, dependencies pinned, docs created, `flutter analyze` / `flutter test` / `assembleDebug` pass. Live Android emulator launch blocked by missing AVD/system-image (no physical device attached). |
| Phase 1 | Architecture, Design System & Navigation | Not Started | Awaiting Phase 0 sign-off / Phase 1 prompt |
| Phase 2 | Database, Drift & Repository Foundation | Not Started | Planned 21 Drift tables & seed catalog |
| Phase 3 | Exercise Library | Not Started | — |
| Phase 4 | Routine Builder & Workout Programming | Not Started | — |
| Phase 5 | Live Workout Engine | Not Started | — |
| Phase 6 | Workout History & Personal Records | Not Started | — |
| Phase 7 | Analytics & Statistics | Not Started | — |
| Phase 8 | Body Measurements & Progress Photos | Not Started | — |
| Phase 9 | Advanced Workout Utilities | Not Started | — |
| Phase 10 | Settings, Backup & Data Portability | Not Started | — |
| Phase 11 | Production QA, Performance & Release | Not Started | — |

## Phase 0 Checklist

- [x] Flutter (3.47.1) and Dart (3.13.1) versions verified
- [x] Android SDK (`compileSdk 37`, `build-tools 37.0.0`, `ndk 28.2.13676358`, Java 17) verified
- [x] `ironlog` Flutter project created
- [x] Android `applicationId` and `namespace` configured as `com.ironlog.app`
- [x] `minSdk` configured as `24` with core library desugaring enabled
- [x] Material 3 enabled (dark-first with light theme toggle)
- [x] App name (`IRONLOG`) and original launcher icons (adaptive + legacy PNG densities) configured
- [x] Compatible dependencies evaluated and pinned via `pubspec.lock`
- [x] Initial documentation suite (`README.md`, `ARCHITECTURE.md`, `DATABASE_SCHEMA.md`, `FEATURE_STATUS.md`, `IMPLEMENTATION_LOG.md`, `TESTING_REPORT.md`, `CHANGELOG.md`) created
- [ ] Android emulator visual launch verified (blocked: no AVDs or Android system images installed, and no physical ADB device connected)
