// Regression tests for sync data-loss fixes:
//  * an edit made while its push is in flight must not be lost (audit I1)
//  * an empty ackedIds response must not delete the chunk (audit I8)
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:path/path.dart' as p;

class _Direct extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)..findProxy = (_) => 'DIRECT';
}

FoodEntryEntity _food(String id, double calories, int updatedAtMs) => FoodEntryEntity(
  id: id,
  loggedDateKey: '2026-12-19',
  loggedAtMs: 1796780000000,
  mealSlot: MealSlot.first,
  foodName: 'Oats',
  quantity: 1,
  unit: FoodMeasurementUnit.values.first,
  caloriesKcal: calories,
  proteinGrams: 10,
  carbsGrams: 50,
  fatGrams: 5,
  createdAtMs: 1796780000000,
  updatedAtMs: updatedAtMs,
);

void main() {
  late HttpServer server;
  late String backendUrl;
  final pushed = <Map<String, dynamic>>[];
  Completer<void>? holdFirstPush;
  var emptyAcks = false;
  var pushStatus = 200;
  var connections = <int>{};

  setUp(() async {
    pushed.clear();
    holdFirstPush = null;
    emptyAcks = false;
    pushStatus = 200;
    connections = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    backendUrl = 'http://127.0.0.1:${server.port}';
    server.listen((req) async {
      final text = await utf8.decodeStream(req);
      final body = text.trim().isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>;
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      Object response = {'ok': true};
      if (req.uri.path.endsWith('/auth/register') || req.uri.path.endsWith('/auth/login')) {
        response = {
          'accessToken': 'tok',
          'refreshToken': 'ref',
          'expiresAtMs': now + 3600000,
          'user': {'userId': 'usr_1', 'email': 'a@b.io', 'displayName': 'A', 'role': 'user'},
        };
      } else if (req.uri.path.endsWith('/sync/pull')) {
        response = {
          'ok': true,
          'profile': {},
          'nutritionTargets': {},
          'settings': {},
          'workouts': [],
          'exercises': [],
          'bodyMeasurements': [],
          'foodEntries': [],
          'tombstones': [],
        };
      } else if (req.uri.path.endsWith('/sync/push')) {
        connections.add(req.connectionInfo!.remotePort);
        if (pushStatus != 200) {
          req.response.statusCode = pushStatus;
          await req.response.close();
          return;
        }
        final records = (body['records'] as List).cast<Map<String, dynamic>>();
        pushed.addAll(records);
        final hold = holdFirstPush;
        if (hold != null && !hold.isCompleted) await hold.future;
        response = {'ok': true, 'ackedIds': emptyAcks ? [] : records.map((r) => r['queueId']).toList()};
      }
      req.response
        ..statusCode = req.uri.path.endsWith('/auth/register') ? 201 : 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(response));
      await req.response.close();
    });
  });

  tearDown(() => server.close(force: true));

  Future<(AppDatabase, CloudAuthSyncService, NutritionRepositoryImpl)> signedInDevice() async {
    final dir = await Directory.systemTemp.createTemp('ironlog_inflight_');
    addTearDown(() => dir.delete(recursive: true));
    final db = AppDatabase(NativeDatabase(File(p.join(dir.path, 'db.sqlite'))));
    addTearDown(db.close);
    final svc = CloudAuthSyncService(
      db,
      connectivityProbe: () async => true,
      documentsPath: () async => Directory.systemTemp.path,
      httpClientFactory: () => HttpOverrides.runWithHttpOverrides(() => HttpClient(), _Direct()),
    );
    await svc.registerAccount(
      email: 'a@b.io',
      password: 'Password#123',
      displayName: 'A',
      customBackendUrl: backendUrl,
    );
    await svc.runDueSyncIfNeeded(forceImmediate: true, customBackendUrl: backendUrl); // drain the login baseline
    pushed.clear();
    return (db, svc, NutritionRepositoryImpl(db));
  }

  Future<int> queued(AppDatabase db, String key) async =>
      (await (db.select(db.syncQueue)..where((t) => t.id.equals(key))).get()).length;

  test('an edit made while its push is in flight is not lost', () async {
    final (db, svc, nutrition) = await signedInDevice();
    await nutrition.addFoodEntry(_food('f1', 300, 1796780000001));

    holdFirstPush = Completer<void>();
    final firstRun = svc.runDueSyncIfNeeded(forceImmediate: true, customBackendUrl: backendUrl);
    while (pushed.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    // The user corrects the calories while the first push waits on the network.
    await nutrition.updateFoodEntry(_food('f1', 450, 1796780000999));
    holdFirstPush!.complete();
    await firstRun;

    // Either already pushed in the same run, or still queued for the next one: never dropped.
    if (await queued(db, 'food_entry::f1') > 0) {
      await svc.runDueSyncIfNeeded(forceImmediate: true, customBackendUrl: backendUrl);
    }
    final lastSent = pushed.where((r) => r['entityId'] == 'f1').last;
    expect((lastSent['payload'] as Map)['caloriesKcal'], 450);
    expect(await queued(db, 'food_entry::f1'), 0);
  });

  test('records of another account on this phone are neither sent, counted nor marked failed', () async {
    final (db, svc, nutrition) = await signedInDevice();
    await SyncOutboxWriter(db)
        .enqueueMapped(userId: 'usr_other', entityType: 'food_entry', entityId: 'theirs', payload: {'id': 'theirs'});
    expect((await svc.getSyncStatus()).totalPendingOrFailed, 0, reason: 'not "queued" for the signed-in account');

    await nutrition.addFoodEntry(_food('mine', 200, 1796780000002));
    final res = await svc.runDueSyncIfNeeded(forceImmediate: true, customBackendUrl: backendUrl);
    expect(res.remainingPendingCount, 0);
    expect(pushed.map((r) => r['entityId']), ['mine']);
    final status = await svc.getSyncStatus();
    expect(status.lastSyncError, isNull);
    expect(status.visualState, CloudSyncVisualState.synced);
    final kept = await (db.select(db.syncQueue)..where((t) => t.id.equals('food_entry::theirs'))).getSingle();
    expect(kept.attemptCount, 0, reason: 'kept untouched until that account signs in');
  });

  test('an unavailable server is retried within minutes, and at once when the app is opened', () async {
    final (db, svc, nutrition) = await signedInDevice();
    await nutrition.addFoodEntry(_food('f3', 200, 1796780000003));
    pushStatus = 500;
    for (var i = 0; i < 8; i++) {
      await svc.runDueSyncIfNeeded(forceImmediate: true, customBackendUrl: backendUrl);
    }
    final row = await (db.select(db.syncQueue)..where((t) => t.id.equals('food_entry::f3'))).getSingle();
    final wait = row.nextRetryAtMs - DateTime.now().millisecondsSinceEpoch;
    expect(wait, lessThanOrEqualTo(5 * 60 * 1000));
    expect(
      (await svc.listSyncQueueItems()).single.status,
      'failed',
      reason: 'not "syncing" while nothing is being sent',
    );

    pushStatus = 200;
    final notDue = await svc.runDueSyncIfNeeded(customBackendUrl: backendUrl);
    expect(notDue.remainingPendingCount, 1);
    expect(notDue.success, isFalse, reason: 'nothing was sent, so nothing was synced');
    expect((await svc.getSyncStatus()).visualState, CloudSyncVisualState.syncFailed);
    expect((await svc.getSyncStatus()).lastSyncError, isNotNull, reason: 'waiting to retry is not reported as synced');
    await svc.runDueSyncIfNeeded(triggerSource: 'app_resumed', customBackendUrl: backendUrl);
    expect(await queued(db, 'food_entry::f3'), 0);
  });

  test('pushes share one connection', () async {
    final (_, svc, nutrition) = await signedInDevice();
    connections.clear();
    for (var i = 0; i < 4; i++) {
      await nutrition.addFoodEntry(_food('k$i', 200, 1796780000010 + i));
      await svc.runDueSyncIfNeeded(forceImmediate: true, customBackendUrl: backendUrl);
    }
    expect(pushed.length, 4);
    expect(connections.length, 1);
  });

  test('an empty acknowledgement never deletes queued records', () async {
    final (db, svc, nutrition) = await signedInDevice();
    await nutrition.addFoodEntry(_food('f2', 200, 1796780000002));
    emptyAcks = true;
    await svc.runDueSyncIfNeeded(forceImmediate: true, customBackendUrl: backendUrl);
    expect(await queued(db, 'food_entry::f2'), 1, reason: 'nothing was acknowledged, so nothing may be removed');
  });
}
