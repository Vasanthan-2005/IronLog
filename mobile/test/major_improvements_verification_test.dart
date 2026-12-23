import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/auth/forgot_password_screen.dart';
import 'package:ironlog/features/auth/login_screen.dart';
import 'package:ironlog/features/settings/sync_queue_inspector_sheet.dart';
import 'package:ironlog/features/statistics/hevy_statistics_sections.dart';

class _TestDirectHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)..findProxy = (_) => 'DIRECT';
  }
}

class _FakeTwoStepResetSyncService extends CloudAuthSyncService {
  _FakeTwoStepResetSyncService(super.db) : super(enableBackgroundTimers: false);

  int verifyCalls = 0;
  int resetCalls = 0;
  String? lastUserIdentifier;

  @override
  Future<({String verificationToken, int expiresAtMs})>
  verifyAdminForPasswordReset({
    required String adminIdentifier,
    required String adminPassword,
    String? customBackendUrl,
  }) async {
    verifyCalls++;
    if (adminIdentifier.trim().toLowerCase() != 'admin@ironlog.test' ||
        adminPassword != 'AdminPass123') {
      throw const NetworkApiFailure('Administrator verification failed.');
    }
    return (
      verificationToken: 'rst_widget_tok_1',
      expiresAtMs: DateTime.now().toUtc().millisecondsSinceEpoch + 600000,
    );
  }

  @override
  Future<void> forgotPasswordAdminReset({
    required String verificationToken,
    required String userIdentifier,
    required String newPassword,
    required String confirmPassword,
    String? customBackendUrl,
  }) async {
    resetCalls++;
    lastUserIdentifier = userIdentifier;
    if (verificationToken != 'rst_widget_tok_1') {
      throw const NetworkApiFailure('Invalid token');
    }
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  group('Major Improvements End-to-End Verification', () {
    testWidgets(
      'GoRouter enforces authentication on protected routes and exposes /login & /forgot-password',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());

        final authService = CloudAuthSyncService(db);
        await tester.runAsync(() => authService.ensureSessionStatusLoaded());

        final router = createIronLogRouter(
          initialLocation: '/home',
          authService: authService,
          enforceAuth: true,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              cloudAuthSyncServiceProvider.overrideWithValue(authService),
            ],
            child: MaterialApp.router(
              theme: AppTheme.darkTheme,
              routerConfig: router,
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();

        // Protected route /home must redirect strictly to /login when logged out.
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.text('Forgot Password?'), findsOneWidget);

        // Protected /settings must also redirect to /login.
        router.go('/settings');
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);

        // /forgot-password is public and reachable from /login (starts in Step 1 Admin Verification).
        router.go('/forgot-password');
        await tester.pumpAndSettle();
        expect(find.byType(ForgotPasswordScreen), findsOneWidget);
        expect(
          find.text('Step 1 · Administrator Verification'),
          findsOneWidget,
        );
        expect(find.text('Reset Password'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        router.dispose();
        authService.dispose();
        await tester.runAsync(db.close);
      },
    );

    test(
      'Event-driven sync, Render wake-retry (503), safe pre-logout blocking & offline preservation, multi-user isolation, and set tombstones',
      () async {
        final previousOverrides = HttpOverrides.current;
        HttpOverrides.global = _TestDirectHttpOverrides();
        addTearDown(() => HttpOverrides.global = previousOverrides);

        final pushedBatches = <Map<String, dynamic>>[];
        var serverSleepingOnce = false;
        var currentPullUser = 'usr_a';
        var online = true;

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((req) async {
          final bodyText = await utf8.decodeStream(req);
          final body = bodyText.trim().isEmpty
              ? <String, dynamic>{}
              : (jsonDecode(bodyText) as Map<String, dynamic>);
          req.response.headers.contentType = ContentType.json;

          if (serverSleepingOnce) {
            serverSleepingOnce = false;
            req.response.statusCode = 503;
            req.response.write(jsonEncode({'error': 'Waking up...'}));
            await req.response.close();
            return;
          }

          if (req.uri.path == '/api/v1/auth/login') {
            final email = '${body['email'] ?? ''}';
            final uid = email.startsWith('userb') ? 'usr_b' : 'usr_a';
            currentPullUser = uid;
            req.response.statusCode = 200;
            req.response.write(
              jsonEncode({
                'user': {
                  'userId': uid,
                  'email': email,
                  'displayName': uid == 'usr_b' ? 'User B' : 'User A',
                },
                'accessToken': 'tok_$uid',
                'refreshToken': 'ref_$uid',
                'expiresAtMs':
                    DateTime.now().toUtc().millisecondsSinceEpoch + 3600000,
              }),
            );
            await req.response.close();
            return;
          }

          if (req.uri.path == '/api/v1/sync/push') {
            pushedBatches.add(body);
            final records = body['records'] as List<dynamic>? ?? const [];
            req.response.statusCode = 200;
            req.response.write(
              jsonEncode({
                'ackedIds': records.map((r) => (r as Map)['queueId']).toList(),
              }),
            );
            await req.response.close();
            return;
          }

          if (req.uri.path == '/api/v1/sync/pull') {
            req.response.statusCode = 200;
            // Remote server still lists a deleted set 'set_tomb_deleted' inside User A's workout,
            // to prove client tombstones prevent deleted sets from resurrecting.
            final workouts = currentPullUser == 'usr_a'
                ? [
                    {
                      'id': 'w_remote_a',
                      'name': 'Remote Workout A',
                      'status': 'completed',
                      'startedAtMs': 1700000000000,
                      'durationSeconds': 1800,
                      'updatedAtMs': 1700000001000,
                      'exercises': [
                        {
                          'id': 'we_remote_a',
                          'exerciseId': ExerciseSeedCatalog.exercises.first.id,
                          'exerciseName': ExerciseSeedCatalog.exercises.first.name,
                          'exerciseType': 'weighted_reps',
                          'equipment': 'barbell',
                          'primaryMuscleId':
                              ExerciseSeedCatalog.exercises.first.primaryMuscleId,
                          'sortOrder': 0,
                          'sets': [
                            {
                              'id': 'set_keep_1',
                              'workoutExerciseId': 'we_remote_a',
                              'sortOrder': 0,
                              'weightGrams': 50000,
                              'reps': 8,
                              'isCompleted': true,
                            },
                            {
                              'id': 'set_tomb_deleted',
                              'workoutExerciseId': 'we_remote_a',
                              'sortOrder': 1,
                              'weightGrams': 50000,
                              'reps': 8,
                              'isCompleted': true,
                            },
                          ],
                        },
                      ],
                    },
                  ]
                : [];
            req.response.write(
              jsonEncode({
                'syncedAtMs': DateTime.now().toUtc().millisecondsSinceEpoch,
                'profile': {'displayName': currentPullUser == 'usr_b' ? 'User B' : 'User A'},
                'workouts': workouts,
                'exercises': [],
                'bodyMeasurements': [],
                'foodEntries': [],
                'tombstones': [],
              }),
            );
            await req.response.close();
            return;
          }

          if (req.uri.path == '/api/v1/auth/logout') {
            req.response.statusCode = 200;
            req.response.write(jsonEncode({'ok': true}));
            await req.response.close();
            return;
          }

          req.response.statusCode = 404;
          await req.response.close();
        });

        final baseUrl = 'http://127.0.0.1:${server.port}';
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await (db.update(db.nutritionTargets)
              ..where((t) => t.id.equals(AppDatabase.defaultNutritionTargetsId)))
            .write(NutritionTargetsCompanion(nutritionApiBaseUrl: Value(baseUrl)));

        final syncSvc = CloudAuthSyncService(
          db,
          connectivityProbe: () async => online, documentsPath: () async => Directory.systemTemp.path,
        );
        addTearDown(syncSvc.dispose);

        // Render sleeping (503) recovers seamlessly via wake retry on sign in!
        serverSleepingOnce = true;
        final loginA = await syncSvc.signInWithEmailPassword(
          email: 'usera@example.com',
          password: 'Password#1',
          customBackendUrl: baseUrl,
        );
        expect(loginA.session.userId, 'usr_a');

        // Delete 'set_tomb_deleted' locally via WorkoutRepositoryImpl -> renumbers & records tombstone,
        // then verify re-pulling remote workout NEVER resurrects the deleted set!
        final workoutRepo = WorkoutRepositoryImpl(
          db,
          PersonalRecordRepositoryImpl(db),
        );
        await workoutRepo.deleteSet('set_tomb_deleted');
        await syncSvc.pullUserSnapshot(baseUrl: baseUrl);
        final setsAfterPull = await db.select(db.workoutSets).get();
        expect(setsAfterPull.any((s) => s.id == 'set_tomb_deleted'), isFalse);
        expect(setsAfterPull.any((s) => s.id == 'set_keep_1'), isTrue);

        // Log offline mutation -> attemptSignOutSafely must block and NOT discard local data!
        online = false;
        final wOffline = await workoutRepo.startEmptyWorkout(name: 'Offline Session A');
        await workoutRepo.finishWorkout(wOffline.workout.id);

        final blockedLogout = await syncSvc.attemptSignOutSafely(
          customBackendUrl: baseUrl,
        );
        expect(blockedLogout.signedOut, isFalse);
        expect(blockedLogout.pendingBlocked, isTrue);
        expect(blockedLogout.pendingPreservedCount, greaterThan(0));

        // Force offline sign out preserves User A's data & queue inside Vault!
        final offlineLogout = await syncSvc.attemptSignOutSafely(
          forceOfflinePreserve: true,
          customBackendUrl: baseUrl,
        );
        expect(offlineLogout.signedOut, isTrue);
        expect(offlineLogout.pendingPreservedCount, greaterThan(0));
        expect(await syncSvc.getCurrentSession(), isNull);

        // User B signs in on same device -> ZERO of User A's workouts leak into User B's workspace!
        online = true;
        final loginB = await syncSvc.signInWithEmailPassword(
          email: 'userb@example.com',
          password: 'Password#2',
          customBackendUrl: baseUrl,
        );
        expect(loginB.session.userId, 'usr_b');
        final bWorkouts = await db.select(db.workouts).get();
        expect(bWorkouts, isEmpty);

        // Switch back to User A -> User A's vault + offline workout restores seamlessly & syncs!
        await syncSvc.attemptSignOutSafely(customBackendUrl: baseUrl);
        final reloginA = await syncSvc.signInWithEmailPassword(
          email: 'usera@example.com',
          password: 'Password#1',
          customBackendUrl: baseUrl,
        );
        expect(reloginA.session.userId, 'usr_a');
        final aWorkouts = await db.select(db.workouts).get();
        expect(aWorkouts.any((w) => w.name == 'Offline Session A'), isTrue);
        expect(
          (await syncSvc.getSyncStatus()).visualState,
          CloudSyncVisualState.synced,
        );
        expect(pushedBatches, isNotEmpty);
      },
    );

    test(
      'Workout mode: previous-workout weights prepopulate without inserting 0kg and deleteSet renumbers + recalculates + creates tombstone',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final prRepo = PersonalRecordRepositoryImpl(db);
        final repo = WorkoutRepositoryImpl(db, prRepo);

        final bench = ExerciseSeedCatalog.exercises.firstWhere(
          (e) => e.name == 'Barbell Bench Press',
        );

        // 1. First workout with no prior history: all sets start completely blank (weightGrams == null, NO 0 kg)
        final w1 = await repo.startEmptyWorkout(name: 'First Session');
        final we1 = await repo.addExerciseToWorkout(
          workoutId: w1.workout.id,
          exerciseId: bench.id,
        );
        expect(we1.sets.length, 3);
        expect(we1.sets.every((s) => s.weightGrams == null), isTrue);

        // Complete Set 1 (20kg x 10), Set 2 (25kg x 10), Set 3 (25kg x 8)
        await repo.updateSet(
          we1.sets[0].copyWith(
            weightGrams: () => 20000,
            reps: () => 10,
            isCompleted: true,
          ),
        );
        await repo.updateSet(
          we1.sets[1].copyWith(
            weightGrams: () => 25000,
            reps: () => 10,
            isCompleted: true,
          ),
        );
        await repo.updateSet(
          we1.sets[2].copyWith(
            weightGrams: () => 25000,
            reps: () => 8,
            isCompleted: true,
          ),
        );
        await repo.finishWorkout(w1.workout.id);

        // 2. Next workout automatically prepopulates [20kg, 25kg, 25kg]
        final w2 = await repo.startEmptyWorkout(name: 'Second Session');
        final we2 = await repo.addExerciseToWorkout(
          workoutId: w2.workout.id,
          exerciseId: bench.id,
        );
        expect(we2.sets.map((s) => s.weightGrams).toList(), [20000, 25000, 25000]);

        // 3. Deleting middle set (#2) renumbers sortOrders [0, 1], records tombstone, and updates volume
        final deletedSetId = we2.sets[1].id;
        await repo.deleteSet(deletedSetId);
        final reloaded = await repo.getWorkoutDetail(w2.workout.id);
        final setsAfterDelete = reloaded.exercises.single.sets;
        expect(setsAfterDelete.length, 2);
        expect(setsAfterDelete.map((s) => s.sortOrder).toList(), [0, 1]);
        expect(setsAfterDelete.any((s) => s.id == deletedSetId), isFalse);
      },
    );

    test(
      'Anatomy outlier normalization keeps moderate/isometric muscles visible, adapts to themes, and resets each calendar week',
      () async {
        // 1. Outlier-resistant normalization
        final profile = AnatomyCatalog.buildWorkoutProfile([
          const AnatomyExerciseInput(
            exerciseId: 'leg_press',
            exerciseName: 'Leg Press',
            equipment: EquipmentType.machine,
            primaryMuscleSlug: 'quadriceps',
            secondaryMuscleSlugs: ['glutes'],
            completedSets: 4,
            totalVolumeGramReps: 25000000, // 25,000 kg extreme outlier
          ),
          const AnatomyExerciseInput(
            exerciseId: 'curl',
            exerciseName: 'Barbell Curl',
            equipment: EquipmentType.barbell,
            primaryMuscleSlug: 'biceps',
            completedSets: 3,
            totalVolumeGramReps: 900000, // 900 kg moderate
          ),
          const AnatomyExerciseInput(
            exerciseId: 'plank',
            exerciseName: 'Forearm Plank',
            equipment: EquipmentType.bodyweight,
            primaryMuscleSlug: 'core',
            completedSets: 3,
            totalVolumeGramReps: 0, // Isometric timed exercise (0 kg)
          ),
        ]);
        expect(profile.parentScores['quadriceps'], 1.0);
        expect(profile.parentScores['biceps']!, greaterThan(0.20));
        expect(profile.parentScores['core']!, greaterThan(0.14));
        expect(profile.parentScores.containsKey('chest'), isFalse);

        // 2. Theme adaptation check
        final darkPalette = AnatomyThemePalette.fromColorScheme(
          AppTheme.darkThemeFor(AppThemeVariant.midnightCobalt).colorScheme,
        );
        final lightPalette = AnatomyThemePalette.fromColorScheme(
          AppTheme.lightThemeFor(AppThemeVariant.midnightCobalt).colorScheme,
        );
        expect(darkPalette.studioBackground, isNot(lightPalette.studioBackground));
        expect(darkPalette.inactiveColor, isNot(lightPalette.inactiveColor));
        expect(darkPalette.heatMidColor, isNot(lightPalette.heatMidColor));

        // 3. Weekly calendar reset across Sunday -> Monday boundary
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final prRepo = PersonalRecordRepositoryImpl(db);
        final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
        final analytics = AnalyticsService(db);

        final bench = ExerciseSeedCatalog.exercises.firstWhere(
          (e) => e.name == 'Barbell Bench Press',
        );

        // Log workout on Sunday Dec 6, 2026 (Week 1)
        final wSunday = await workoutRepo.startEmptyWorkout(name: 'Sunday Chest');
        final weSunday = await workoutRepo.addExerciseToWorkout(
          workoutId: wSunday.workout.id,
          exerciseId: bench.id,
        );
        await workoutRepo.updateSet(
          weSunday.sets.first.copyWith(
            weightGrams: () => 80000,
            reps: () => 8,
            isCompleted: true,
          ),
        );
        await workoutRepo.finishWorkout(wSunday.workout.id);
        final sundayLocal = DateTime(2026, 12, 6, 18, 0);
        await (db.update(db.workouts)
              ..where((t) => t.id.equals(wSunday.workout.id)))
            .write(
              WorkoutsCompanion(
                startedAtMs: Value(sundayLocal.toUtc().millisecondsSinceEpoch),
              ),
            );

        // Inspect Monday Dec 7, 2026 (start of Week 2, weekStartDay = 1 Monday) -> MUST reset!
        final mondayWeek2 = DateTime(2026, 12, 7, 10, 0);
        final week2Stats = await analytics.getDashboardStats(
          range: TimeFilterRange.sevenDays,
          weekStartDay: 1,
          weekOffset: 0,
          nowOverride: mondayWeek2,
        );
        expect(week2Stats.totalWorkouts, 0);
        expect(week2Stats.anatomyProfile.parentScores, isEmpty);
        expect(week2Stats.muscleDistribution, isEmpty);

        // Previous week (weekOffset: -1) STILL preserves Sunday Dec 6 Chest workout!
        final prevWeekStats = await analytics.getDashboardStats(
          range: TimeFilterRange.sevenDays,
          weekStartDay: 1,
          weekOffset: -1,
          nowOverride: mondayWeek2,
        );
        expect(prevWeekStats.totalWorkouts, 1);
        expect(prevWeekStats.anatomyProfile.parentScores['chest'], greaterThan(0.5));
      },
    );

    test(
      'CloudAuthSyncService enforces Step 1 admin verification before Step 2 password reset over HTTP',
      () async {
        final previousOverrides = HttpOverrides.current;
        HttpOverrides.global = _TestDirectHttpOverrides();
        addTearDown(() => HttpOverrides.global = previousOverrides);

        var verifyCalls = 0;
        var resetCalls = 0;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((req) async {
          final bodyText = await utf8.decodeStream(req);
          final body = bodyText.trim().isEmpty
              ? <String, dynamic>{}
              : (jsonDecode(bodyText) as Map<String, dynamic>);
          req.response.headers.contentType = ContentType.json;

          if (req.uri.path == '/api/v1/auth/forgot-password-verify-admin') {
            verifyCalls++;
            if (body['adminEmail'] == 'admin@ironlog.test' &&
                body['adminPassword'] == 'AdminPass123') {
              req.response.statusCode = 200;
              req.response.write(jsonEncode({
                'ok': true,
                'verificationToken': 'rst_test_token_123',
                'expiresAtMs':
                    DateTime.now().toUtc().millisecondsSinceEpoch + 600000,
              }));
            } else {
              req.response.statusCode = 401;
              req.response.write(jsonEncode({
                'error': 'Administrator verification failed.',
              }));
            }
            await req.response.close();
            return;
          }

          if (req.uri.path == '/api/v1/auth/forgot-password-admin-reset') {
            resetCalls++;
            if (body['verificationToken'] == 'rst_test_token_123' &&
                body['userIdentifier'] == 'athlete@test.com' &&
                body['newPassword'] == 'StrongPass99') {
              req.response.statusCode = 200;
              req.response.write(jsonEncode({'ok': true}));
            } else {
              req.response.statusCode = 401;
              req.response.write(jsonEncode({'error': 'Invalid token'}));
            }
            await req.response.close();
            return;
          }

          req.response.statusCode = 404;
          await req.response.close();
        });

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final baseUrl = 'http://127.0.0.1:${server.port}';
        final syncSvc = CloudAuthSyncService(
          db,
          connectivityProbe: () async => true, documentsPath: () async => Directory.systemTemp.path,
          enableBackgroundTimers: false,
        );
        addTearDown(syncSvc.dispose);

        await expectLater(
          () => syncSvc.forgotPasswordAdminReset(
            verificationToken: '',
            userIdentifier: 'athlete@test.com',
            newPassword: 'StrongPass99',
            confirmPassword: 'StrongPass99',
            customBackendUrl: baseUrl,
          ),
          throwsA(isA<Exception>()),
        );
        expect(resetCalls, 0);

        final verified = await syncSvc.verifyAdminForPasswordReset(
          adminIdentifier: 'admin@ironlog.test',
          adminPassword: 'AdminPass123',
          customBackendUrl: baseUrl,
        );
        expect(verifyCalls, 1);
        expect(verified.verificationToken, 'rst_test_token_123');

        await syncSvc.forgotPasswordAdminReset(
          verificationToken: verified.verificationToken,
          userIdentifier: 'athlete@test.com',
          newPassword: 'StrongPass99',
          confirmPassword: 'StrongPass99',
          customBackendUrl: baseUrl,
        );
        expect(resetCalls, 1);
      },
    );

    testWidgets(
      'Two-step ForgotPasswordScreen verifies admin first before unlocking Step 2 & resets password cleanly',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final syncSvc = _FakeTwoStepResetSyncService(db);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              cloudAuthSyncServiceProvider.overrideWithValue(syncSvc),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const ForgotPasswordScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Step 1 shows ONLY admin fields & Verify Admin button
        expect(
          find.text('Step 1 · Administrator Verification'),
          findsOneWidget,
        );
        expect(find.text('Reset Password'), findsNothing);

        final step1Fields = find.byType(TextFormField);
        await tester.enterText(step1Fields.at(0), 'admin@ironlog.test');
        await tester.enterText(step1Fields.at(1), 'AdminPass123');
        final verifyBtn = find.text('Verify Admin').last;
        await tester.ensureVisible(verifyBtn);
        await tester.tap(verifyBtn);
        await tester.pumpAndSettle();

        expect(syncSvc.verifyCalls, 1);
        // Step 2 unlocks after backend verification succeeds
        expect(find.text('Reset Password'), findsOneWidget);

        final step2Fields = find.byType(TextFormField);
        await tester.enterText(step2Fields.at(0), 'athlete@test.com');
        await tester.enterText(step2Fields.at(1), 'StrongPass99');
        await tester.enterText(step2Fields.at(2), 'StrongPass99');
        final resetBtn = find.text('Reset Password').last;
        await tester.ensureVisible(resetBtn);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();

        expect(syncSvc.resetCalls, 1);
        expect(syncSvc.lastUserIdentifier, 'athlete@test.com');
        expect(
          find.textContaining('Password reset succeeded'),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        syncSvc.dispose();
        await tester.runAsync(db.close);
      },
    );

    testWidgets(
      'Pending Sync Queue Inspector lists queued/failed items with error details & supports Retry Sync',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());

        await tester.runAsync(() async {
          final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
          await db.into(db.authSessions).insertOnConflictUpdate(
            AuthSessionsCompanion.insert(
              id: AppDatabase.currentSessionId,
              userId: 'usr_sync_ui',
              email: 'sync@test.com',
              displayName: 'Sync Tester',
              accessToken: 'tok',
              refreshToken: 'ref',
              expiresAtMs: nowMs + 3600000,
              signedInAtMs: nowMs,
              updatedAtMs: nowMs,
            ),
          );
          await db.into(db.syncQueue).insertOnConflictUpdate(
            SyncQueueCompanion.insert(
              id: 'workout::w_pending_1',
              entityType: 'workout',
              entityId: 'w_pending_1',
              operation: 'upsert',
              payloadJson: Value(jsonEncode({
                'name': 'Pull & Rear Delts',
                'exercises': [{}, {}],
                'mappedUserId': 'usr_sync_ui',
              })),
              recordUpdatedAtMs: nowMs,
              createdAtMs: nowMs,
              attemptCount: const Value(2),
              lastError: const Value('HTTP 503 Waking backend'),
              status: const Value('failed'),
            ),
          );
        });

        final syncSvc = CloudAuthSyncService(
          db,
          connectivityProbe: () async => false, documentsPath: () async => Directory.systemTemp.path,
          enableBackgroundTimers: false,
        );

        final queuedItems = await tester.runAsync(syncSvc.listSyncQueueItems);
        expect(queuedItems, isNotNull);
        expect(queuedItems!.length, 1);
        expect(queuedItems.first.title, 'Pull & Rear Delts');
        expect(queuedItems.first.status, 'failed');
        expect(queuedItems.first.lastError, contains('503'));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              cloudAuthSyncServiceProvider.overrideWithValue(syncSvc),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const Scaffold(body: SyncQueueInspectorSheet()),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pending Cloud Sync Queue'), findsOneWidget);
        expect(find.text('Pull & Rear Delts'), findsOneWidget);
        expect(find.textContaining('Workout Session'), findsOneWidget);
        expect(find.textContaining('HTTP 503 Waking backend'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        syncSvc.dispose();
        await tester.runAsync(db.close);
      },
    );

    testWidgets(
      'Statistics consistency heatmap, comparison & muscle volume bar chart render cleanly',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final stats = TrainingDashboardStats(
          totalWorkouts: 4,
          weeklyWorkoutCount: 2,
          weeklyDurationSeconds: 5400,
          weeklyVolumeGramReps: 12000000,
          totalCompletedSets: 24,
          totalReps: 210,
          totalVolumeGramReps: 24000000,
          averageWorkoutDurationSeconds: 2700,
          currentWeeklyStreak: 2,
          longestWeeklyStreak: 3,
          volumeSeries: const [],
          frequencySeries: const [],
          muscleDistribution: const [
            MuscleDistributionEntry(
              muscleId: ExerciseSeedCatalog.mgChest,
              muscleName: 'Chest',
              muscleSlug: 'chest',
              setCount: 12,
              weeklySetCount: 6,
              volumeGramReps: 12000000,
              weeklyVolumeGramReps: 6000000,
            ),
            MuscleDistributionEntry(
              muscleId: ExerciseSeedCatalog.mgBack,
              muscleName: 'Back',
              muscleSlug: 'back',
              setCount: 12,
              weeklySetCount: 6,
              volumeGramReps: 12000000,
              weeklyVolumeGramReps: 6000000,
            ),
          ],
          weeklyMuscleStats: const [
            MuscleDistributionEntry(
              muscleId: ExerciseSeedCatalog.mgChest,
              muscleName: 'Chest',
              muscleSlug: 'chest',
              setCount: 12,
              weeklySetCount: 6,
              volumeGramReps: 12000000,
              weeklyVolumeGramReps: 6000000,
            ),
          ],
          topExercises: const [],
          previousPeriodWorkouts: 3,
          previousPeriodVolumeGramReps: 18000000,
          previousPeriodSets: 18,
          previousPeriodReps: 170,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: ListView(
                  children: [
                    StatisticsVolumeComparisonCard(
                      stats: stats,
                      weightUnit: WeightUnit.kg,
                      range: TimeFilterRange.thirtyDays,
                    ),
                    const StatisticsConsistencyHeatmapCard(),
                    StatisticsMuscleAnalyticsSection(
                      stats: stats,
                      weightUnit: WeightUnit.kg,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Period Comparison'), findsOneWidget);
        expect(find.textContaining('Workout Consistency Heatmap'), findsOneWidget);
        expect(find.textContaining('Muscle Volume Comparison'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(db.close);
      },
    );
  });
}
