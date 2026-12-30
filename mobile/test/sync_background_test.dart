// The sync works behind the app: it never holds the database for long, goes on where it
// was interrupted, waits quietly without a connection and sends once there is one.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/data/services/cloud_record_sync.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:path/path.dart' as p;

import 'support/training_seed.dart';

typedef _Row = Map<String, dynamic>;

class _Direct extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)..findProxy = (_) => 'DIRECT';
}

FoodEntryEntity _food(String id, {int at = 1796780000000}) => FoodEntryEntity(
  id: id,
  loggedDateKey: '2026-12-19',
  loggedAtMs: at,
  mealSlot: MealSlot.first,
  foodName: 'Idli',
  quantity: 2,
  unit: FoodMeasurementUnit.piece,
  caloriesKcal: 120,
  proteinGrams: 4,
  carbsGrams: 24,
  fatGrams: 1,
  createdAtMs: at,
  updatedAtMs: at,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  /// A database in a file with a thread of its own, like on the phone.
  Future<AppDatabase> phone() async {
    final dir = await Directory.systemTemp.createTemp('ironlog_background_');
    final db = AppDatabase(NativeDatabase.createInBackground(File(p.join(dir.path, 'db.sqlite'))));
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
    await db.select(db.exercises).get();
    return db;
  }

  /// What the cloud sends for [workouts] workouts and as many activities.
  Future<_Row> cloud(int workouts) async {
    final db = await phone();
    final bench = await exerciseIdOf(db, 'Barbell Bench Press');
    for (var i = 0; i < workouts; i++) {
      await insertWorkout(
        db,
        id: 'w$i',
        start: DateTime(2026, 6).add(Duration(days: i)),
        exercises: {
          bench: [SeedSet(60.0 + i, 8), SeedSet(60.0 + i, 7)],
        },
      );
      await db.customInsert(
        'INSERT INTO activity_logs (id, kind, activity_type, name, started_at_ms, date_key, duration_seconds, created_at_ms, updated_at_ms) '
        "VALUES ('a$i', 'cardio', 'running', 'Running', ${1796000000000 + i}, '2026-12-01', 1800, 1796000000000, 1796000000000);",
      );
    }
    await CloudRecordSync(db).queueChanges('usr_1');
    final queue = await db.select(db.syncQueue).get();
    _Row read(SyncQueueData q) => (jsonDecode(q.payloadJson) as _Row)..remove('mappedUserId');
    return {
      'workouts': [
        for (final q in queue)
          if (q.entityType == 'workout') {...read(q), 'updatedAtMs': q.recordUpdatedAtMs},
      ],
      'records': [
        for (final q in queue)
          if (q.entityType == 'activity')
            {'entityType': 'activity', 'entityId': q.entityId, 'updatedAtMs': q.recordUpdatedAtMs, 'payload': read(q)},
      ],
      'cursorMs': 77,
    };
  }

  Future<List<String>> waiting(AppDatabase db) async => [for (final q in await db.select(db.syncQueue).get()) q.id];
  Future<int> count(AppDatabase db, String table) async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM $table;').getSingle()).read<int>('n');

  group('while cloud data comes in', () {
    test('an edit of a record that has just arrived is not lost', () async {
      final snapshot = await cloud(60);
      final db = await phone();
      final sync = CloudRecordSync(db);
      final applied = sync.applySnapshot(
        snapshot,
        userId: 'usr_1',
        restoring: true,
        documentsPath: Directory.systemTemp.path,
      );

      // The user changes the first activity and the first workout as soon as they are there.
      while (await count(db, 'workouts') == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(await count(db, 'workouts'), lessThan(60), reason: 'the app can be used before everything has arrived');
      await db.customUpdate(
        "UPDATE activity_logs SET notes = 'mine', updated_at_ms = updated_at_ms + 5 WHERE id = 'a0';",
      );
      final edited = DateTime.now().millisecondsSinceEpoch;
      await db.customUpdate("UPDATE workouts SET notes = 'mine', updated_at_ms = $edited WHERE id = 'w0';");
      await applied;

      expect((await count(db, 'workouts'), await count(db, 'activity_logs')), (60, 60));
      expect((await db.getPullState()).cursorMs, 77);
      final notes = await db
          .customSelect(
            "SELECT notes FROM workouts WHERE id = 'w0' UNION ALL SELECT notes FROM activity_logs WHERE id = 'a0';",
          )
          .get();
      expect([for (final n in notes) n.read<String>('notes')], ['mine', 'mine']);
      await sync.queueChanges('usr_1');
      expect(await waiting(db), containsAll(['activity::a0', 'workout::w0']));
      expect(
        (await waiting(db)).where((id) => id.startsWith('workout::') || id.startsWith('activity::')),
        hasLength(2),
        reason: 'what the cloud sent is not sent back',
      );
    });

    test('an interrupted restore goes on with the next sync', () async {
      final snapshot = await cloud(12);
      final db = await phone();
      await db.setPullState(cursorMs: 0, restorePending: true);
      final sync = CloudRecordSync(db);
      Future<void> apply(_Row what) =>
          sync.applySnapshot(what, userId: 'usr_1', restoring: true, documentsPath: Directory.systemTemp.path);

      // The app is closed in the middle; here a row without an id stops it.
      await expectLater(
        apply({
          ...snapshot,
          'foodEntries': [
            {'id': null, 'updatedAtMs': 5},
          ],
        }),
        throwsA(anything),
      );
      expect(await count(db, 'workouts'), 12, reason: 'what had arrived stays');
      final state = await db.getPullState();
      expect((state.cursorMs, state.restorePending), (0, true), reason: 'the rest is asked for again');

      await apply(snapshot);
      expect((await db.getPullState()).restorePending, isFalse);
      expect((await count(db, 'workouts'), await count(db, 'activity_logs')), (12, 12), reason: 'nothing twice');
      expect(await count(db, 'personal_records'), greaterThan(0));
    });

    test('personal records are renewed after an interruption, also when no workout is new any more', () async {
      final snapshot = await cloud(6);
      final db = await phone();
      final sync = CloudRecordSync(db);
      Future<void> apply(_Row what) =>
          sync.applySnapshot(what, userId: 'usr_1', restoring: false, documentsPath: Directory.systemTemp.path);
      await expectLater(
        apply({
          ...snapshot,
          'foodEntries': [
            {'id': null, 'updatedAtMs': 5},
          ],
        }),
        throwsA(anything),
      );
      expect(await count(db, 'personal_records'), 0);
      await apply(snapshot);
      expect(await count(db, 'personal_records'), greaterThan(0));
    });
  });

  test('looking for changes and queueing them leaves the database free for others', () async {
    final db = await phone();
    final bench = await exerciseIdOf(db, 'Barbell Bench Press');
    for (var i = 0; i < 40; i++) {
      await insertWorkout(
        db,
        id: 'w$i',
        start: DateTime(2026, 6).add(Duration(days: i)),
        exercises: {
          bench: const [SeedSet(60, 8)],
        },
      );
    }
    var done = false;
    final queueing = CloudRecordSync(db).queueChanges('usr_1').whenComplete(() => done = true);
    var between = 0;
    while (!done) {
      await db.customUpdate(
        'UPDATE workout_sets SET reps = 9 WHERE workout_exercise_id = ?;',
        variables: [Variable.withString('w0-0')],
      );
      between++;
    }
    expect(await queueing, greaterThanOrEqualTo(40));
    expect(between, greaterThan(5), reason: 'other writes got their turn between the groups');
    expect(await CloudRecordSync(db).queueChanges('usr_1'), 0, reason: 'nothing is queued twice');
  });

  group('without a connection', () {
    late HttpServer server;
    late String url;
    final sent = <String>[];

    setUp(() async {
      sent.clear();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      url = 'http://127.0.0.1:${server.port}';
      server.listen((req) async {
        final text = await utf8.decodeStream(req);
        final path = req.uri.path;
        final Object answer;
        if (path.contains('/auth/')) {
          answer = {
            'accessToken': 'tok',
            'refreshToken': 'ref',
            'expiresAtMs': DateTime.now().millisecondsSinceEpoch + 3600000,
            'user': {'userId': 'usr_1', 'email': 'a@b.io', 'displayName': 'A', 'role': 'user'},
          };
        } else if (path.endsWith('/sync/push')) {
          final ids = [for (final r in (jsonDecode(text) as _Row)['records'] as List) '${(r as Map)['queueId']}'];
          sent.addAll(ids);
          answer = {'ok': true, 'ackedIds': ids};
        } else {
          answer = {'ok': true};
        }
        req.response
          ..statusCode = path.endsWith('/auth/register') ? 201 : 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(answer));
        await req.response.close();
      });
    });
    tearDown(() => server.close(force: true));

    test('changes wait without constant tries, and are sent as soon as it is back', () async {
      final db = await phone();
      var online = true;
      var asked = 0;
      final sync = CloudAuthSyncService(
        db,
        enableBackgroundTimers: true,
        documentsPath: () async => Directory.systemTemp.path,
        connectivityProbe: () async {
          asked++;
          return online;
        },
        httpClientFactory: () => HttpOverrides.runWithHttpOverrides(() => HttpClient(), _Direct()),
      );
      addTearDown(sync.dispose);
      await sync.registerAccount(email: 'a@b.io', password: 'Password#123', displayName: 'A', customBackendUrl: url);
      // Never the real server, also for what the timers start.
      await db.customStatement('UPDATE nutrition_targets SET nutrition_api_base_url = ?;', [url]);
      expect(await sync.resolveBackendBaseUrl(), url);
      await sync.runDueSyncIfNeeded(forceImmediate: true, customBackendUrl: url);
      sync.startEventDrivenSync();
      sent.clear();

      online = false;
      await NutritionRepositoryImpl(db).addFoodEntry(_food('f1'));
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(asked, greaterThan(0));
      expect((await sync.getSyncStatus()).isOnline, isFalse);
      asked = 0;
      await Future<void>.delayed(const Duration(milliseconds: 3000));
      expect(asked, lessThanOrEqualTo(1), reason: 'the battery is not spent on tries that cannot work');
      expect(await waiting(db), contains('food_entry::f1'));
      expect(sent, isEmpty);

      online = true;
      sync.onConnectionBack();
      for (var i = 0; i < 40 && sent.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(sent, ['food_entry::f1']);
      // That sync still has to write down its result before the database may be closed.
      for (var i = 0; i < 100 && (await sync.getSyncStatus()).isSyncing; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect((await sync.getSyncStatus()).isSyncing, isFalse);
      expect(await waiting(db), isEmpty);
    });
  });
}
