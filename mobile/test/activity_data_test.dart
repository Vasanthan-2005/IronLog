// Cardio and sports in the database: the upgrade of an installed version 15, saving,
// sync with old and new versions of the app, backups and exports.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/activity_repository_impl.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/backup_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/services/cloud_record_sync.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:path/path.dart' as p;

typedef _Row = Map<String, dynamic>;

/// The table exactly as version 15 created it.
const _tableOfVersion15 = [
  'CREATE TABLE "activity_logs" ("id" TEXT NOT NULL, "kind" TEXT NOT NULL, "activity_type" TEXT NOT NULL, '
      '"name" TEXT NOT NULL, "started_at_ms" INTEGER NOT NULL, "date_key" TEXT NOT NULL, '
      '"duration_seconds" INTEGER NOT NULL, "distance_meters" INTEGER NULL, "calories_kcal" INTEGER NULL, '
      '"avg_heart_rate_bpm" INTEGER NULL, "steps" INTEGER NULL, "notes" TEXT NOT NULL DEFAULT \'\', '
      '"created_at_ms" INTEGER NOT NULL, "updated_at_ms" INTEGER NOT NULL, PRIMARY KEY ("id"));',
  'CREATE INDEX idx_activity_logs_started ON activity_logs (started_at_ms);',
];

final _morning = DateTime(2026, 6, 10, 7, 5);

/// A row as version 15 stores and sends it.
_Row _oldRow(
  String id,
  String type, {
  String? name,
  String kind = 'cardio',
  int? meters,
  int? kcal,
  int? hr,
  int? steps,
}) => {
  'id': id,
  'kind': kind,
  'activity_type': type,
  'name': name ?? type,
  'started_at_ms': _morning.millisecondsSinceEpoch,
  'date_key': '2026-06-10',
  'duration_seconds': 1800,
  'distance_meters': meters,
  'calories_kcal': kcal,
  'avg_heart_rate_bpm': hr,
  'steps': steps,
  'notes': 'Old "note"',
  'created_at_ms': 1000,
  'updated_at_ms': 2000,
};

ActivityLogEntity _entry(
  ActivityType type, {
  String id = '',
  String name = '',
  String? day,
  DateTime? at,
  int seconds = 1800,
  int? meters,
  int? climb,
  int? pool,
  int? laps,
  int? steps,
  int? cadence,
  int? kcal,
  int? hr,
  int? maxHr,
  String notes = '',
}) => ActivityLogEntity(
  id: id,
  type: type,
  name: name,
  startedAtMs: (at ?? _morning).millisecondsSinceEpoch,
  hasStartTime: day == null,
  dateKey: day ?? '',
  durationSeconds: seconds,
  distanceMeters: meters,
  elevationGainMm: climb,
  poolLengthMm: pool,
  laps: laps,
  steps: steps,
  cadencePerMinute: cadence,
  caloriesKcal: kcal,
  avgHeartRateBpm: hr,
  maxHeartRateBpm: maxHr,
  notes: notes,
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  AppDatabase memory() {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    return db;
  }

  Future<List<_Row>> rows(AppDatabase db) async => [
    for (final r in await db.customSelect('SELECT * FROM activity_logs ORDER BY id;').get()) _Row.of(r.data),
  ];
  Future<List<ActivityLogEntity>> entries(AppDatabase db) => ActivityRepositoryImpl(db).watchActivities().first;

  Future<void> insert(AppDatabase db, _Row row) => db.customInsert(
    'INSERT INTO activity_logs (${row.keys.join(', ')}) VALUES '
    "(${row.values.map((v) => v == null ? 'NULL' : (v is num ? '$v' : "'${'$v'.replaceAll("'", "''")}'")).join(', ')});",
  );

  /// Everything waiting to be sent for activities.
  Future<List<_Row>> queue(AppDatabase db) async {
    await CloudRecordSync(db).queueChanges('usr_1');
    return [
      for (final q in await db.select(db.syncQueue).get())
        if (q.entityType == 'activity')
          {
            'entityType': 'activity',
            'entityId': q.entityId,
            'operation': q.operation,
            'updatedAtMs': q.recordUpdatedAtMs,
            'payload': (jsonDecode(q.payloadJson) as _Row)..remove('mappedUserId'),
          },
    ];
  }

  /// What happens when the cloud confirmed everything.
  Future<void> confirmAll(AppDatabase db) async {
    final sync = CloudRecordSync(db);
    await sync.queueChanges('usr_1');
    for (final q in await db.select(db.syncQueue).get()) {
      await sync.confirm(q);
    }
    await db.delete(db.syncQueue).go();
  }

  Future<void> receive(AppDatabase db, List<_Row> records, {Map<String, int> deleted = const {}}) =>
      CloudRecordSync(db).applySnapshot(
        {
          'records': records,
          'tombstones': [
            for (final MapEntry(key: id, value: at) in deleted.entries)
              {'entityType': 'activity', 'entityId': id, 'deletedAtMs': at},
          ],
          'cursorMs': 5,
        },
        userId: 'usr_1',
        restoring: false,
        documentsPath: Directory.systemTemp.path,
      );

  group('an installed version 15', () {
    late File file;
    final old = [
      _oldRow('a', 'running', name: 'Lunch run', meters: 5000, kcal: 310, hr: 150),
      _oldRow('b', 'walking', meters: 3000, steps: 4100),
      _oldRow('c', 'badminton', kind: 'sport', kcal: 420),
      _oldRow('d', 'other_cardio', name: 'Yoga'),
    ];

    /// Opens what version 15 left behind, everything synced, with this version.
    Future<AppDatabase> upgraded() async {
      final dir = Directory.systemTemp.createTempSync('ironlog_v15_');
      addTearDown(() => dir.deleteSync(recursive: true));
      file = File(p.join(dir.path, 'db.sqlite'));
      var db = AppDatabase(NativeDatabase(file));
      await db.customStatement('DROP TABLE activity_logs;');
      for (final statement in _tableOfVersion15) {
        await db.customStatement(statement);
      }
      for (final row in old) {
        await insert(db, row);
        await db.customStatement('INSERT INTO sync_shadow (id, content, updated_at_ms) VALUES (?, ?, ?);', [
          'activity::${row['id']}',
          jsonEncode(row),
          2000,
        ]);
      }
      await confirmAll(db);
      await db.setPullState(cursorMs: 123456, lastPullAtMs: 123456, restorePending: false);
      await db.customStatement('PRAGMA user_version = 15;');
      await db.close();
      db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      return db;
    }

    Future<int> cursor(AppDatabase db) async =>
        (await db.customSelect('SELECT pull_cursor_ms AS c FROM sync_metadata;').getSingle()).read<int>('c');

    test('keeps every entry as it was', () async {
      final db = await upgraded();
      expect(db.schemaVersion, 16);
      final after = await rows(db);
      expect(after, hasLength(old.length));
      for (final (i, row) in after.indexed) {
        for (final MapEntry(:key, :value) in row.entries) {
          expect(value, old[i][key], reason: '${old[i]['id']}.$key'); // The new columns are empty.
        }
        expect(row.keys, containsAll(['date_only', 'elevation_gain_mm', 'max_heart_rate_bpm']));
      }
      final run = (await entries(db)).firstWhere((a) => a.id == 'a');
      expect((run.hasStartTime, run.startedLocal, run.name), (true, _morning, 'Lunch run'));
      expect((run.paceSecondsPerKm, run.maxHeartRateBpm, run.elevationGainMm), (360, null, null));
    });

    test('uploads nothing again, and reads the whole cloud once', () async {
      final db = await upgraded();
      expect(await queue(db), isEmpty);
      expect(await db.select(db.syncQueue).get(), isEmpty, reason: 'no other record either');
      expect(await cursor(db), 0);
      // That brings in what version 15 received but had no place for.
      await receive(db, [
        {
          'entityType': 'activity',
          'entityId': 'a',
          'updatedAtMs': 2000,
          'payload': {...old.first, 'date_only': 0, 'elevation_gain_mm': 42000},
        },
      ]);
      expect((await entries(db)).firstWhere((a) => a.id == 'a').elevationGainMm, 42000);
      expect(await queue(db), isEmpty);
      await db.setPullState(cursorMs: 99, lastPullAtMs: 99, restorePending: false);
      await db.close();
      final again = AppDatabase(NativeDatabase(file));
      addTearDown(again.close);
      expect(await cursor(again), 99, reason: 'only the upgrade starts over');
      expect(await rows(again), hasLength(old.length));
    });

    test('sends an old entry once it is edited, and says that details may be missing here', () async {
      final db = await upgraded();
      final repo = ActivityRepositoryImpl(db);
      final run = (await entries(db)).firstWhere((a) => a.id == 'a');
      ActivityLogEntity edited({int? climb, String? day}) =>
          _entry(run.type, id: run.id, name: run.name, at: run.startedLocal, meters: 6000, climb: climb, day: day);
      await repo.saveActivity(edited());
      var sent = (await queue(db)).single['payload'] as _Row;
      expect((sent['id'], sent['distance_meters'], sent['date_only']), ('a', 6000, null));
      expect(sent.containsKey('date_only'), isTrue, reason: 'an old app does not send it at all');
      // As soon as there is something this version added, the entry is complete.
      await repo.saveActivity(edited(climb: 80000));
      sent = (await queue(db)).single['payload'] as _Row;
      expect((sent['elevation_gain_mm'], sent['date_only']), (80000, 0));
      await repo.saveActivity(edited(day: '2026-06-09'));
      sent = (await queue(db)).single['payload'] as _Row;
      expect((sent['date_key'], sent['date_only']), ('2026-06-09', 1));
    });
  });

  group('saving', () {
    test('keeps every detail that fits the activity', () async {
      final db = memory();
      final repo = ActivityRepositoryImpl(db);
      final hike = await repo.saveActivity(
        _entry(
          ActivityType.hiking,
          name: ' Table Mountain ',
          seconds: 9000,
          meters: 9800,
          climb: 540000,
          steps: 15240,
          kcal: 900,
          hr: 121,
          maxHr: 164,
          notes: ' Windy ',
        ),
      );
      expect((hike.name, hike.notes, hike.startedLocal), ('Table Mountain', 'Windy', _morning));
      final read = (await entries(db)).single;
      expect((read.distanceMeters, read.elevationGainMm, read.steps), (9800, 540000, 15240));
      expect((read.caloriesKcal, read.avgHeartRateBpm, read.maxHeartRateBpm), (900, 121, 164));

      // Another activity: what it cannot have is gone, the rest stays.
      final swim = await repo.saveActivity(
        _entry(
          ActivityType.poolSwimming,
          id: hike.id,
          seconds: 2400,
          meters: 1000,
          pool: 25000,
          laps: 40,
          climb: 540000,
          steps: 15240,
          hr: 121,
        ),
      );
      expect((swim.id, swim.createdAtMs), (hike.id, hike.createdAtMs));
      final row = (await rows(db)).single;
      expect((row['activity_type'], row['kind'], row['name']), ('pool_swimming', 'cardio', 'Pool Swimming'));
      expect((row['pool_length_mm'], row['laps'], row['distance_meters']), (25000, 40, 1000));
      expect((row['elevation_gain_mm'], row['steps'], row['max_heart_rate_bpm']), (null, null, null));
    });

    test('an entry without a start time has a day and nothing more', () async {
      final db = memory();
      final repo = ActivityRepositoryImpl(db);
      final saved = await repo.saveActivity(_entry(ActivityType.running, day: '2026-06-09', meters: 5000));
      expect((saved.hasStartTime, saved.day), (false, DateTime(2026, 6, 9)));
      final row = (await rows(db)).single;
      expect(
        (row['date_only'], row['date_key'], row['started_at_ms']),
        (1, '2026-06-09', DateTime(2026, 6, 9, 12).millisecondsSinceEpoch),
      );

      // Today, before noon as well: never a moment that is still to come.
      final now = DateTime.now();
      final today = await repo.saveActivity(
        _entry(
          ActivityType.running,
          day: DateTime(now.year, now.month, now.day).toIso8601String().substring(0, 10),
          seconds: 60,
        ),
      );
      expect(today.day, DateTime(now.year, now.month, now.day));
      expect(today.startedAtMs, lessThanOrEqualTo(DateTime.now().millisecondsSinceEpoch));

      // The time can be added and taken away again.
      final timed = await repo.saveActivity(
        _entry(ActivityType.running, id: saved.id, at: DateTime(2026, 6, 9, 18, 30)),
      );
      expect((timed.hasStartTime, timed.startedLocal), (true, DateTime(2026, 6, 9, 18, 30)));
      expect(
        (await repo.saveActivity(_entry(ActivityType.running, id: saved.id, day: '2026-06-09'))).hasStartTime,
        isFalse,
      );
      expect(await entries(db), hasLength(2));
    });

    test('refuses what cannot be true and says why, without writing anything', () async {
      final db = memory();
      final repo = ActivityRepositoryImpl(db);
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      for (final (entry, message) in [
        (_entry(ActivityType.running, at: tomorrow), 'This day is still to come. Log activities after doing them.'),
        (_entry(ActivityType.running, seconds: 0), 'Enter how long it took.'),
        (_entry(ActivityType.running, seconds: 90000), 'An activity can last at most 24 hours.'),
        (_entry(ActivityType.otherSport), 'Give the activity a name.'),
        (_entry(ActivityType.running, meters: 0), 'Enter more than 0, or leave it empty.'),
        (_entry(ActivityType.running, meters: 60000), 'Too fast to be true. Check distance and duration.'),
        (_entry(ActivityType.running, meters: 5), 'Too slow to be true. Check distance, unit and duration.'),
        (_entry(ActivityType.running, hr: 170, maxHr: 160), 'The maximum cannot be lower than the average.'),
        (_entry(ActivityType.running, hr: 20), 'A heart rate is between 30 and 250 bpm.'),
        (_entry(ActivityType.swimming, pool: 1000), 'A pool is between 5 and 200 m long.'),
      ]) {
        await expectLater(
          repo.saveActivity(entry),
          throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', message)),
        );
      }
      expect(await rows(db), isEmpty);
    });

    test('totals and records follow every change', () async {
      final db = memory();
      final repo = ActivityRepositoryImpl(db);
      final five = await repo.saveActivity(_entry(ActivityType.running, meters: 5000, seconds: 1500));
      final ten = await repo.saveActivity(
        _entry(ActivityType.running, day: '2026-06-01', meters: 10000, seconds: 3600),
      );
      Future<List<String>> now() async {
        final all = await entries(db);
        final totals = ActivityTotals.of(all);
        return [
          '${totals.durationSeconds} s, ${totals.distanceMeters} m',
          for (final r in activityRecords(all, ActivityProfile.run))
            '${[r.kind.name, ?r.minMeters].join(' ')}: ${r.entry.distanceMeters}',
        ];
      }

      expect(await now(), [
        '5100 s, 15000 m',
        'distance: 10000',
        'duration: 10000',
        'pace 5000: 5000',
        'pace 10000: 10000',
      ]);
      // 7 km in 25 minutes, corrected from 5 km.
      await repo.saveActivity(_entry(ActivityType.running, id: five.id, meters: 7000, seconds: 1500));
      expect(await now(), [
        '5100 s, 17000 m',
        'distance: 10000',
        'duration: 10000',
        'pace 5000: 7000',
        'pace 10000: 10000',
      ]);
      await repo.deleteActivity(ten.id);
      expect(await now(), ['1500 s, 7000 m', 'distance: 7000', 'duration: 7000', 'pace 5000: 7000']);
      await repo.deleteActivity(five.id);
      expect(await now(), ['0 s, 0 m']);
    });
  });

  group('sync', () {
    test('every detail reaches another phone unchanged', () async {
      final a = memory(), b = memory();
      final repo = ActivityRepositoryImpl(a);
      await repo.saveActivity(
        _entry(
          ActivityType.trailRunning,
          day: '2026-06-09',
          meters: 12000,
          seconds: 5400,
          climb: 640000,
          cadence: 168,
          hr: 151,
          maxHr: 178,
          kcal: 820,
          notes: 'Mud',
        ),
      );
      await repo.saveActivity(_entry(ActivityType.poolSwimming, seconds: 2400, meters: 1000, pool: 25000, laps: 40));
      final sent = await queue(a);
      expect(sent, hasLength(2));
      // Through JSON, as over the network.
      await receive(b, [for (final r in sent) jsonDecode(jsonEncode(r)) as _Row]);
      expect(await rows(b), await rows(a));
      expect(await queue(b), isEmpty, reason: 'what was received is not sent back');

      final swim = (await entries(a)).first;
      await confirmAll(a);
      await repo.deleteActivity(swim.id);
      final removed = (await queue(a)).single;
      expect((removed['operation'], removed['entityId']), ('delete', swim.id));
      await receive(b, const [], deleted: {swim.id: removed['updatedAtMs'] as int});
      expect(await rows(b), await rows(a));
      expect((await entries(b)).single.type, ActivityType.trailRunning);
    });

    test('an entry of an old app version is taken as it is', () async {
      final db = memory();
      await receive(db, [
        {
          'entityType': 'activity',
          'entityId': 'a',
          'updatedAtMs': 2000,
          'payload': _oldRow('a', 'running', meters: 5000, hr: 150),
        },
      ]);
      final a = (await entries(db)).single;
      expect((a.hasStartTime, a.startedLocal, a.distanceMeters, a.avgHeartRateBpm), (true, _morning, 5000, 150));
      expect((a.elevationGainMm, a.maxHeartRateBpm, a.laps), (null, null, null));
      expect(await queue(db), isEmpty);
    });

    test('an activity only a newer app knows is shown as "Other" and stays what it is', () async {
      final db = memory();
      await receive(db, [
        {
          'entityType': 'activity',
          'entityId': 'n',
          'updatedAtMs': 2000,
          'payload': {..._oldRow('n', 'parkour', name: 'Parkour'), 'date_only': 0, 'wind_speed': 12},
        },
      ]);
      final a = (await entries(db)).single;
      expect((a.type, a.name), (ActivityType.otherCardio, 'Parkour'));
      expect(await queue(db), isEmpty, reason: 'the column it does not have is no change');
      final repo = ActivityRepositoryImpl(db);
      await repo.saveActivity(_entry(a.type, id: a.id, name: a.name, seconds: 2400, notes: 'Longer'));
      expect((await queue(db)).single['payload'], containsPair('activity_type', 'parkour'));
      // Choosing an activity from the list is a decision.
      await repo.saveActivity(_entry(ActivityType.hiit, id: a.id));
      expect((await queue(db)).single['payload'], containsPair('activity_type', 'hiit'));
    });
  });

  group('backup', () {
    BackupRepositoryImpl backup(AppDatabase db) =>
        BackupRepositoryImpl(db, PersonalRecordRepositoryImpl(db), AnalyticsService(db));

    Future<void> logSome(AppDatabase db) async {
      final repo = ActivityRepositoryImpl(db);
      await repo.saveActivity(
        _entry(
          ActivityType.running,
          meters: 5000,
          climb: 42500,
          cadence: 172,
          kcal: 310,
          hr: 150,
          maxHr: 171,
          notes: 'Wet, "windy"',
        ),
      );
      await repo.saveActivity(
        _entry(ActivityType.swimming, day: '2026-06-09', seconds: 2400, meters: 1000, pool: 25000, laps: 40),
      );
      await repo.saveActivity(_entry(ActivityType.football, day: '2026-05-31', seconds: 5400, meters: 7200));
      await repo.saveActivity(_entry(ActivityType.otherSport, name: 'Squash', day: '2026-06-01', seconds: 2700));
    }

    List<_Row> untimed(List<_Row> rows) => [
      for (final r in rows) {...r}..remove('updated_at_ms'),
    ];

    test('contains every detail and says how many entries it has', () async {
      final db = memory(), other = memory();
      await logSome(db);
      final json = await backup(db).exportFullJsonBackup();
      final counts = (await db.select(db.backupMetadata).get()).single.recordCountsJson;
      expect(jsonDecode(counts), containsPair('activityLogs', 4));
      await ActivityRepositoryImpl(other).saveActivity(_entry(ActivityType.tennis)); // Replaced by the backup.
      final result = await backup(other).importFullJsonBackup(json, confirmedOverwrite: true);
      expect(result.importedRecords['activityLogs'], 4);
      expect(untimed(await rows(other)), untimed(await rows(db)));
    });

    test('of an older version restores with the details empty', () async {
      final db = memory(), other = memory();
      await logSome(db);
      final json = jsonDecode(await backup(db).exportFullJsonBackup()) as _Row;
      for (final row in ((json['data'] as _Row)['activityLogs'] as List).cast<_Row>()) {
        for (final key in [
          'dateOnly',
          'elevationGainMm',
          'poolLengthMm',
          'laps',
          'cadencePerMinute',
          'maxHeartRateBpm',
        ]) {
          expect(row.containsKey(key), isTrue, reason: key);
          row.remove(key);
        }
      }
      await backup(other).importFullJsonBackup(jsonEncode(json), confirmedOverwrite: true);
      final run = (await entries(other)).firstWhere((a) => a.type == ActivityType.running);
      expect((run.hasStartTime, run.startedLocal, run.distanceMeters), (true, _morning, 5000));
      expect((run.avgHeartRateBpm, run.maxHeartRateBpm, run.elevationGainMm), (150, null, null));

      // And one from before there were activities at all.
      (json['data'] as _Row).remove('activityLogs');
      final result = await backup(other).importFullJsonBackup(jsonEncode(json), confirmedOverwrite: true);
      expect(result.importedRecords['activityLogs'], 0);
      expect(await rows(other), isEmpty);
    });

    test('a damaged one changes nothing', () async {
      final db = memory();
      await logSome(db);
      final json = jsonDecode(await backup(db).exportFullJsonBackup()) as _Row;
      final logs = (json['data'] as _Row)['activityLogs'] as List;
      logs.add(logs.first);
      final before = await rows(db);
      await expectLater(
        backup(db).importFullJsonBackup(jsonEncode(json), confirmedOverwrite: true),
        throwsA(isA<BackupFailure>().having((e) => e.message, 'message', contains('Duplicate'))),
      );
      expect(await rows(db), before);
    });

    test('clearing all data removes them from the phone', () async {
      final db = memory();
      await logSome(db);
      await backup(db).clearAllData();
      expect(await rows(db), isEmpty);
    });

    test('the CSV file lists them with what was entered and what follows from it', () async {
      final db = memory();
      await logSome(db);
      final lines = const LineSplitter().convert(await backup(db).exportActivitiesCsv());
      expect(lines.first, startsWith('activity_id,kind,activity,name,date,start_time,duration_seconds,distance_km'));
      final columns = lines.first.split(',').length;
      expect(columns, 19);
      expect(lines.skip(1).map((l) => l.substring(l.indexOf(',') + 1)), [
        '"cardio","running","Running",2026-06-10,07:05,1800,5.000,360,10.00,42.5,,,,172,310,150,171,"Wet, ""windy"""',
        '"cardio","swimming","Swimming",2026-06-09,,2400,1.000,2400,1.50,,25.00,40,,,,,,""',
        '"sport","other_sport","Squash",2026-06-01,,2700,,,,,,,,,,,,""',
        '"sport","football","Football",2026-05-31,,5400,7.200,,,,,,,,,,,""',
      ]);
      for (final line in lines.skip(2)) {
        expect(line.split(','), hasLength(columns));
      }
    });

    test('the month report counts cardio and sports beside the workouts', () async {
      final db = memory();
      await logSome(db);
      final june = const LineSplitter().convert(await backup(db).exportMonthlyReportCsv(year: 2026, month: 6));
      expect(
        june,
        containsAll([
          'workouts_completed,0',
          'cardio_activities,2',
          'cardio_duration_seconds,4200',
          'cardio_distance_km,6.00',
          'sport_activities,1',
          'sport_duration_seconds,2700',
          'sport_distance_km,0.00',
        ]),
      );
      final may = const LineSplitter().convert(await backup(db).exportMonthlyReportCsv(year: 2026, month: 5));
      expect(may, containsAll(['cardio_activities,0', 'sport_activities,1', 'sport_distance_km,7.20']));
    });
  });
}
