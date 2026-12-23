import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/config/app_env_config.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/features/settings/settings_backup_screen.dart';
import 'package:ironlog/features/workouts/active_workout_screen.dart';
import 'package:path/path.dart' as p;

class _TestDirectHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)..findProxy = (_) => 'DIRECT';
  }
}

void main() {
  group('Phase 5 Verification: Defaults, RPE Removal, Offline-First, OAuth & Sync', () {
    test('default sets: strength/BW exercises get 3 sets [12, 10, 8], duration gets 3x30s without forcing 12/10/8 reps', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final w = await workoutRepo.startEmptyWorkout(name: 'Defaults Verification');

      final benchId = ExerciseSeedCatalog.exercises
          .firstWhere((e) => e.name == 'Barbell Bench Press')
          .id;
      final pushUpId = ExerciseSeedCatalog.exercises
          .firstWhere((e) => e.name == 'Push-Up')
          .id;
      final plankId = ExerciseSeedCatalog.exercises
          .firstWhere((e) => e.name == 'Forearm Plank')
          .id;

      final weBench = await workoutRepo.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: benchId,
      );
      expect(weBench.sets.map((s) => s.reps).toList(), [12, 10, 8]);

      final wePush = await workoutRepo.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: pushUpId,
      );
      expect(wePush.sets.map((s) => s.reps).toList(), [12, 10, 8]);

      final wePlank = await workoutRepo.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: plankId,
      );
      expect(wePlank.sets.length, 3);
      expect(wePlank.sets.every((s) => s.reps == null), isTrue);
      expect(wePlank.sets.every((s) => s.durationSeconds == 30), isTrue);
    });

    testWidgets('RPE UI is completely removed from ActiveWorkoutScreen and SettingsScreen', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);

      await tester.runAsync(() async {
        final w = await workoutRepo.startEmptyWorkout(name: 'No RPE Workout');
        await workoutRepo.addExerciseToWorkout(
          workoutId: w.workout.id,
          exerciseId: ExerciseSeedCatalog.exercises.first.id,
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: ActiveWorkoutScreen()),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('RPE'), findsNothing);
      expect(find.text('Clear RPE'), findsNothing);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Account & Profile'), findsOneWidget);
      expect(find.text('Workout Preferences'), findsOneWidget);
      expect(find.text('Show RPE Column'), findsNothing);
      expect(find.text('Sign in with Google'), findsNothing);
      await tester.tap(find.text('Account & Profile'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Sign in with Google'), findsNothing);
      expect(find.text('Sign In / Create Account'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(db.close);
    });

    test('offline-first pre-account strict no-upload gate, account registration maps local data, noon catch-up, retry & dedup sync', () async {
      final tempDir = await Directory.systemTemp.createTemp('ironlog_sync_test_');
      addTearDown(() => tempDir.delete(recursive: true));
      final dbFile = File(p.join(tempDir.path, 'ironlog_sync.sqlite'));

      var isOnline = false;
      var failedPushesLeft = 0;
      var partialAckMode = false;
      final receivedBatches = <Map<String, dynamic>>[];
      var authCalls = 0;

      final mockServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => mockServer.close(force: true));
      mockServer.listen((req) async {
        final bodyStr = await utf8.decodeStream(req);
        final body = bodyStr.trim().isEmpty
            ? <String, dynamic>{}
            : jsonDecode(bodyStr) as Map<String, dynamic>;

        if (req.uri.path == '/api/v1/auth/register' ||
            req.uri.path == '/api/v1/auth/login') {
          authCalls++;
          final now = DateTime.now().toUtc().millisecondsSinceEpoch;
          req.response
            ..statusCode = req.uri.path.endsWith('register') ? 201 : 200
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode({
                'accessToken': 'expired-jwt',
                'refreshToken': 'refresh-tok-1',
                'expiresAtMs': now - 5000,
                'user': {
                  'userId': 'usr_test_1',
                  'email': body['email'] ?? 'athlete@example.com',
                  'displayName': body['displayName'] ?? 'Offline Athlete',
                  'role': 'user',
                },
              }),
            );
        } else if (req.uri.path == '/api/v1/auth/refresh') {
          final now = DateTime.now().toUtc().millisecondsSinceEpoch;
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode({
                'accessToken': 'refreshed-jwt-token',
                'refreshToken': 'refresh-tok-2',
                'expiresAtMs': now + 3600000,
                'user': {
                  'userId': 'usr_test_1',
                  'email': 'athlete@example.com',
                  'displayName': 'Athlete One',
                  'role': 'user',
                },
              }),
            );
        } else if (req.uri.path == '/api/v1/sync/push') {
          final auth = req.headers.value('authorization') ?? '';
          if (!auth.contains('refreshed-jwt-token')) {
            req.response
              ..statusCode = 401
              ..write(jsonEncode({'error': 'Token expired'}));
          } else if (failedPushesLeft > 0) {
            failedPushesLeft--;
            req.response
              ..statusCode = 503
              ..write(jsonEncode({'error': 'Temporary outage'}));
          } else {
            receivedBatches.add(body);
            final recs = (body['records'] as List<dynamic>? ?? const []);
            final ackedIds = partialAckMode
                ? [recs.first['queueId']]
                : recs.map((r) => r['queueId']).toList();
            req.response
              ..statusCode = 200
              ..headers.contentType = ContentType.json
              ..write(
                jsonEncode({
                  'ok': true,
                  'deduplicated': false,
                  'processedCount': ackedIds.length,
                  'ackedIds': ackedIds,
                }),
              );
          }
        } else if (req.uri.path == '/api/v1/sync/pull') {
          // A new account: nothing in the cloud yet.
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'ok': true, 'workouts': [], 'exercises': [], 'foodEntries': [], 'tombstones': []}));
        } else if (req.uri.path == '/api/v1/auth/logout') {
          req.response
            ..statusCode = 200
            ..write(jsonEncode({'ok': true}));
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });

      final backendUrl = 'http://127.0.0.1:${mockServer.port}';

      // 1. Open DB OFFLINE, log workout + food completely offline
      var db = AppDatabase(NativeDatabase(dbFile));
      addTearDown(() async {
        try {
          await db.close();
        } catch (_) {}
      });
      final prRepo = PersonalRecordRepositoryImpl(db);
      final workoutRepo = WorkoutRepositoryImpl(db, prRepo);
      final nutRepo = NutritionRepositoryImpl(db);
      final settingsRepo = SettingsRepositoryImpl(db);
      await settingsRepo.saveProfile(
        (await settingsRepo.ensureProfile()).copyWith(
          displayName: 'Offline Athlete',
          currentWeightGrams: 70000,
        ),
      );

      final w = await workoutRepo.startEmptyWorkout(name: 'Offline Session');
      final exPush = await workoutRepo.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: ExerciseSeedCatalog.exercises
            .firstWhere((e) => e.name == 'Push-Up')
            .id,
      );
      await workoutRepo.updateSet(
        exPush.sets[0].copyWith(isCompleted: true),
      );
      await workoutRepo.finishWorkout(w.workout.id);

      await nutRepo.addFoodEntry(
        const FoodEntryEntity(
          id: '',
          loggedDateKey: '2026-12-09',
          loggedAtMs: 1796780000000,
          mealCategory: MealCategory.lunch,
          foodName: 'Steamed White Rice',
          quantity: 150,
          unit: FoodMeasurementUnit.grams,
          caloriesKcal: 195,
          proteinGrams: 4.1,
          carbsGrams: 42.3,
          fatGrams: 0.4,
          createdAtMs: 1796780000000,
          updatedAtMs: 1796780000000,
        ),
      );

      var syncSvc = CloudAuthSyncService(
        db,
        connectivityProbe: () async => isOnline, documentsPath: () async => Directory.systemTemp.path,
        httpClientFactory: () => HttpOverrides.runWithHttpOverrides(
          () => HttpClient(),
          _TestDirectHttpOverrides(),
        ),
      );

      // 1b. Strict pre-account no-upload invariant: even if online with existing
      // workouts & food logs, ZERO records enter sync_queue or upload before an account exists!
      isOnline = true;
      final preAuthSync = await syncSvc.runDueSyncIfNeeded(
        forceImmediate: true,
        customBackendUrl: backendUrl,
      );
      expect(preAuthSync.skippedUnauthenticated, isTrue);
      expect(receivedBatches.isEmpty, isTrue);

      isOnline = false;
      // Creating account offline gives clear failure without blocking local data
      await expectLater(
        () => syncSvc.registerAccount(
          email: 'athlete@example.com',
          password: 'Password#123',
          displayName: 'Offline Athlete',
          customBackendUrl: backendUrl,
        ),
        throwsA(isA<OfflineConnectivityFailure>()),
      );

      // Restart DB while STILL offline -> all local workouts & foods preserved, queue still empty!
      await db.close();
      db = AppDatabase(NativeDatabase(dbFile));
      syncSvc = CloudAuthSyncService(
        db,
        connectivityProbe: () async => isOnline, documentsPath: () async => Directory.systemTemp.path,
        httpClientFactory: () => HttpOverrides.runWithHttpOverrides(
          () => HttpClient(),
          _TestDirectHttpOverrides(),
        ),
      );
      final reloadedWorkouts = await WorkoutRepositoryImpl(
        db,
        PersonalRecordRepositoryImpl(db),
      ).watchCompletedWorkouts(const WorkoutHistoryFilter()).first;
      expect(reloadedWorkouts.length, 1);
      expect(reloadedWorkouts.first.name, 'Offline Session');

      final pendingBeforeAuth = await syncSvc.getSyncStatus();
      expect(pendingBeforeAuth.pendingCount, 0);
      expect(pendingBeforeAuth.localDataCount, greaterThanOrEqualTo(2));

      // 2. Come online -> create account for existing data -> maps ALL existing records
      // to usr_test_1 and pushes to cloud cleanly!
      isOnline = true;
      final outcome = await syncSvc.registerAccount(
        email: 'athlete@example.com',
        password: 'Password#123',
        displayName: 'Offline Athlete',
        customBackendUrl: backendUrl,
        pushExistingDataImmediately: false,
      );
      expect(authCalls, 1);
      expect(outcome.session.email, 'athlete@example.com');
      final mappedAfterRegister = await syncSvc.getSyncStatus();
      expect(mappedAfterRegister.pendingCount, greaterThanOrEqualTo(4));
      final firstQueueRow = await db.select(db.syncQueue).get();
      expect(
        firstQueueRow.every((q) => q.payloadJson.contains('"mappedUserId":"usr_test_1"')),
        isTrue,
      );

      // Go OFFLINE at 12:00 PM noon schedule -> preserves mapped queue safely!
      isOnline = false;
      final offlineNoonRes = await syncSvc.runDueSyncIfNeeded(
        nowOverrideLocal: DateTime(2026, 12, 9, 12, 5),
        customBackendUrl: backendUrl,
      );
      expect(offlineNoonRes.skippedOffline, isTrue);
      expect((await syncSvc.getSyncStatus()).pendingCount, greaterThan(0));

      // 3. Reconnect at 2:30 PM -> noon sync catches up, refreshes expired JWT & pushes partial failure backoff cleanly
      isOnline = true;
      failedPushesLeft = 2; // outlasts the automatic push's one quick retry
      final outageRes = await syncSvc.runDueSyncIfNeeded(
        nowOverrideLocal: DateTime(2026, 12, 9, 14, 30),
        customBackendUrl: backendUrl,
      );
      expect(outageRes.success, isFalse);
      final afterOutage = await syncSvc.getSyncStatus();
      expect(failedPushesLeft, 0);
      expect(afterOutage.failedCount, greaterThan(0));

      // Next retry with partial ACK: leaves un-acked items queued with backoff while acked deleted
      partialAckMode = true;
      await syncSvc.syncNow(customBackendUrl: backendUrl);
      partialAckMode = false;
      final partialStatus = await syncSvc.getSyncStatus();
      expect(partialStatus.failedCount, greaterThan(0));

      // Full retry clears entire remaining queue and records lastSuccessfulSyncMs!
      final finalRes = await syncSvc.syncNow(customBackendUrl: backendUrl);
      expect(finalRes.success, isTrue);
      expect(finalRes.remainingPendingCount, 0);
      final syncedStatus = await syncSvc.getSyncStatus();
      expect(syncedStatus.lastSuccessfulSyncMs, isNotNull);

      // Repeating syncNow when queue is empty sends ZERO duplicate requests
      final beforeRepeatCount = receivedBatches.length;
      await syncSvc.syncNow(customBackendUrl: backendUrl);
      expect(receivedBatches.length, beforeRepeatCount);

      // Everything is in the cloud, so signing out removes it from this phone.
      final signedOut = await syncSvc.attemptSignOutSafely(customBackendUrl: backendUrl);
      expect(signedOut.signedOut, isTrue, reason: signedOut.message);
      expect(await syncSvc.getCurrentSession(), isNull);
      final workoutsAfterLogout = await WorkoutRepositoryImpl(
        db,
        PersonalRecordRepositoryImpl(db),
      ).watchCompletedWorkouts(const WorkoutHistoryFilter()).first;
      expect(workoutsAfterLogout, isEmpty);

      await db.close();
    });

    test('AppEnvConfig parses .env files, normalizes schemes, and honors precedence', () async {
      final parsed = AppEnvConfig.parseDotEnv('''
# Comment line
export IRONLOG_API_BASE_URL="http://ironlog-jgxq.onrender.com/"
LOCAL_LAN=http://192.168.6.163:8787/health # inline comment
''');
      expect(parsed['IRONLOG_API_BASE_URL'], 'http://ironlog-jgxq.onrender.com/');
      expect(parsed['LOCAL_LAN'], 'http://192.168.6.163:8787/health');

      expect(
        AppEnvConfig.normalizeBackendBaseUrl('http://ironlog-jgxq.onrender.com/'),
        'https://ironlog-jgxq.onrender.com',
      );
      expect(
        AppEnvConfig.normalizeBackendBaseUrl('192.168.6.163:8787/health'),
        'http://192.168.6.163:8787',
      );

      final fakeBundle = _InMemoryTextAssetBundle({
        '.env': 'IRONLOG_API_BASE_URL=https://from-env.example.com/\n',
      });
      expect(
        await AppEnvConfig.resolveBackendBaseUrl(bundle: fakeBundle),
        'https://from-env.example.com',
      );
      expect(
        await AppEnvConfig.resolveBackendBaseUrl(
          savedSettingsUrl: 'http://192.168.1.25:8787/',
          bundle: fakeBundle,
        ),
        'http://192.168.1.25:8787',
      );
      expect(
        await AppEnvConfig.resolveBackendBaseUrl(
          overrideBaseUrl: 'http://10.0.2.2:8787/health',
          savedSettingsUrl: 'http://192.168.1.25:8787/',
          bundle: fakeBundle,
        ),
        'http://10.0.2.2:8787',
      );
    });

    testWidgets(
      'Bundled root .env is automatically loaded by CloudAuthSyncService when DB override is blank',
      (WidgetTester tester) async {
        AppEnvConfig.resetCacheForTesting();
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(() async => tester.runAsync(db.close));

        final syncSvc = CloudAuthSyncService(db);
        final resolved = await tester.runAsync(
          () => syncSvc.resolveBackendBaseUrl(),
        );
        expect(resolved, isNotNull);
        expect(resolved, 'https://ironlog-jgxq.onrender.com');
      },
    );

    test(
      'wakeBackend triggers /health?warm=1 even unauthenticated and debounces repeat calls',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final hitPaths = <String>[];
        final server = await HttpServer.bind('127.0.0.1', 0);
        addTearDown(() => server.close(force: true));
        server.listen((req) async {
          hitPaths.add('${req.method} ${req.uri.path}?${req.uri.query}');
          req.response.statusCode = 200;
          req.response.write('{"status":"ok"}');
          await req.response.close();
        });

        final syncSvc = CloudAuthSyncService(
          db,
          connectivityProbe: () async => true, documentsPath: () async => Directory.systemTemp.path,
          httpClientFactory: () => HttpOverrides.runWithHttpOverrides(
            () => HttpClient(),
            _TestDirectHttpOverrides(),
          ),
        );
        final url = 'http://127.0.0.1:${server.port}';

        final first = await syncSvc.wakeBackend(customBackendUrl: url);
        final second = await syncSvc.wakeBackend(customBackendUrl: url);
        expect(first, isTrue);
        expect(second, isTrue);
        expect(hitPaths.length, 1);
        expect(hitPaths.first, 'GET /health?warm=1');
      },
    );
  });
}

class _InMemoryTextAssetBundle extends CachingAssetBundle {
  _InMemoryTextAssetBundle(this.files);
  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final text = files[key];
    if (text == null) {
      throw FlutterError('Missing asset $key');
    }
    final bytes = Uint8List.fromList(utf8.encode(text));
    return ByteData.sublistView(bytes);
  }
}
