import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:path/path.dart' as p;

/// One record as it is sent and received.
typedef SyncRow = Map<String, dynamic>;
typedef _Record = ({SyncRow payload, int updatedAtMs});
typedef _Shadow = ({String content, int updatedAtMs});

/// An image that belongs to a record and is stored next to it in the cloud.
typedef CloudFile = ({String cloudId, String path});

/// Compares every record on this phone with what the cloud confirmed it holds
/// (`sync_shadow`), so no screen has to remember to queue its changes, and writes
/// cloud records back into the local tables.
class CloudRecordSync {
  const CloudRecordSync(this._db);

  final AppDatabase _db;

  /// Compared by content. The rest (workouts, food, measurements, profile,
  /// settings, targets) is compared by its last-changed time.
  static const contentTypes = {
    'routine_folder',
    'exercise',
    'routine',
    'workout_split',
    'exercise_note',
    'exercise_pref',
    'custom_food',
    'progress_photo',
    'activity',
  };

  /// Records with one copy per user, versioned by the server's `syncClock`.
  static const _singletons = {
    'profile': AppDatabase.defaultProfileId,
    'user_settings': AppDatabase.defaultSettingsId,
    'nutrition_targets': AppDatabase.defaultNutritionTargetsId,
  };

  static const _plainTables = {
    'routine_folder': 'routine_folders',
    'exercise_note': 'exercise_notes',
    'custom_food': 'custom_foods',
    'activity': 'activity_logs',
  };

  /// Compared by its last-changed time.
  static const _versionedTables = {
    'workout': 'workouts',
    'food_entry': 'food_entries',
    'body_measurement': 'body_measurements',
  };

  /// So many records are written at once: whatever the user does waits for no more.
  static const _batch = 20;
  static const _workoutBatch = 4; // each with its exercises and sets

  static String _typeOf(String key) => key.substring(0, key.indexOf('::'));
  static String _idOf(String key) => key.substring(key.indexOf('::') + 2);
  static int _nowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;
  static int? _int(Object? v) => (v as num?)?.toInt();
  static double? _double(Object? v) => (v as num?)?.toDouble();

  Future<List<SyncRow>> _rows(String sql, [List<Variable> variables = const []]) async =>
      (await _db.customSelect(sql, variables: variables).get()).map((r) => Map<String, dynamic>.of(r.data)).toList();

  // ---------------------------------------------------------------------------
  // Reading local records
  // ---------------------------------------------------------------------------

  Future<Map<String, _Record>> _readContentRecords() async {
    final out = <String, _Record>{};
    void add(String type, SyncRow payload, {Object? id, Object? at}) {
      out['$type::${id ?? payload['id']}'] = (payload: payload, updatedAtMs: _int(at) ?? 0);
    }

    for (final MapEntry(key: type, value: table) in _plainTables.entries) {
      for (final row in await _rows('SELECT * FROM $table;')) {
        add(type, row, at: row['updated_at_ms'] ?? row['created_at_ms']);
      }
    }
    for (final row in await _rows('SELECT * FROM workout_splits WHERE is_built_in = 0;')) {
      add('workout_split', row, at: row['updated_at_ms']);
    }

    final sets = <String, List<SyncRow>>{};
    for (final s in await _rows('SELECT * FROM routine_sets ORDER BY sort_order, id;')) {
      (sets['${s['routine_exercise_id']}'] ??= []).add(s);
    }
    final routineExercises = <String, List<SyncRow>>{};
    for (final e in await _rows('''
      SELECT re.*, e.name AS exercise_name, e.equipment, e.exercise_type, e.primary_muscle_id
      FROM routine_exercises re JOIN exercises e ON e.id = re.exercise_id ORDER BY re.sort_order, re.id;
    ''')) {
      (routineExercises['${e['routine_id']}'] ??= []).add({...e, 'sets': sets['${e['id']}'] ?? const []});
    }
    for (final r in await _rows('SELECT * FROM routines;')) {
      add('routine', {...r, 'exercises': routineExercises['${r['id']}'] ?? const []}, at: r['updated_at_ms']);
    }

    for (final e in await _rows('''
      SELECT id, is_favorite, archived_at_ms, resistance_ratio_bps, machine_base_weight_grams, updated_at_ms
      FROM exercises WHERE ${AppDatabase.builtInMarkedWhere};
    ''')) {
      final at = e.remove('updated_at_ms');
      add('exercise_pref', e, at: at);
    }

    for (final photo in await _rows('SELECT * FROM progress_photos;')) {
      add('progress_photo', {...photo, 'file_path': p.basename('${photo['file_path']}')}, at: photo['updated_at_ms']);
    }

    final muscles = <String, List<SyncRow>>{};
    for (final m in await _rows('''
      SELECT em.exercise_id, em.muscle_group_id, em.role FROM exercise_muscles em
      JOIN exercises e ON e.id = em.exercise_id WHERE e.is_custom = 1 ORDER BY em.role, em.muscle_group_id;
    ''')) {
      (muscles['${m.remove('exercise_id')}'] ??= []).add(m);
    }
    final images = {for (final f in await _exerciseImages()) f.cloudId: p.basename(f.path)};
    for (final e in await _rows('''
      SELECT e.*, mg.slug AS muscle_slug FROM exercises e
      LEFT JOIN muscle_groups mg ON mg.id = e.primary_muscle_id WHERE e.is_custom = 1;
    ''')) {
      final slug = e.remove('muscle_slug');
      final mine = muscles['${e['id']}'] ?? const <SyncRow>[];
      add('exercise', {
        'id': e['id'],
        'name': e['name'],
        'exerciseType': e['exercise_type'],
        'equipment': e['equipment'],
        'primaryMuscleId': e['primary_muscle_id'],
        'primaryMuscleSlug': slug,
        'secondaryMuscleIds': [
          for (final m in mine)
            if (m['role'] == 'secondary') m['muscle_group_id'],
        ],
        'isCustom': true,
        'details': {'row': e, 'muscles': mine, 'image': images['exercise_${e['id']}']},
      }, at: e['updated_at_ms']);
    }
    return out;
  }

  Future<List<CloudFile>> _exerciseImages() async => [
    for (final m in await _rows('''
      SELECT m.exercise_id, m.asset_path FROM exercise_media m JOIN exercises e ON e.id = m.exercise_id
      WHERE e.is_custom = 1 AND m.media_type = 'custom_image' ORDER BY m.sort_order;
    '''))
      (cloudId: 'exercise_${m['exercise_id']}', path: '${m['asset_path']}'),
  ];

  Future<List<CloudFile>> files() async => [
    for (final f in await _rows('SELECT id, file_path FROM progress_photos;'))
      (cloudId: '${f['id']}', path: '${f['file_path']}'),
    ...await _exerciseImages(),
  ];

  // ---------------------------------------------------------------------------
  // Queueing what the cloud does not have yet
  // ---------------------------------------------------------------------------

  static const _ofFiles = "id LIKE 'photo_file::%'";
  static final _ofContent =
      "substr(id, 1, instr(id, '::') - 1) IN (${contentTypes.map((type) => "'$type'").join(', ')})";

  Future<Map<String, _Shadow>> _shadows(String where, [List<Variable> variables = const []]) async => {
    for (final r in await _rows('SELECT * FROM sync_shadow WHERE $where;', variables))
      '${r['id']}': (content: '${r['content']}', updatedAtMs: _int(r['updated_at_ms'])!),
  };

  /// Queues every change and deletion the cloud has not confirmed. Safe to call any
  /// time: a record that is already queued in its current form is left alone.
  ///
  /// Looking for changes does not lock the database, and what is found is written a
  /// few records at a time, so nothing the user does has to wait for it.
  Future<int> queueChanges(String userId) async {
    var count = 0;
    final content = _changedContent(await _readContent());
    for (final keys in content.slices(_batch)) {
      count += await _db.transaction(() => _queueContent(userId, keys.toSet()));
    }
    for (final type in _versionedTables.keys) {
      final unsent = await _unsentIds(type);
      if (unsent.isEmpty) continue;
      final days = {
        for (final r in await _rows("SELECT entity_id FROM sync_queue WHERE entity_type = 'daily_activity';"))
          '${r['entity_id']}',
      };
      for (final ids in unsent.slices(type == 'workout' ? _workoutBatch : _batch)) {
        count += await _db.transaction(() => _queueVersioned(userId, type, ids, queuedDays: days));
      }
    }
    return count + await _queueSingletons(userId);
  }

  Future<void> _upsert(String userId, String key, SyncRow payload, int updatedAtMs) => SyncOutboxWriter(_db)
      .enqueueMapped(
        userId: userId,
        entityType: _typeOf(key),
        entityId: _idOf(key),
        payload: payload,
        recordUpdatedAtMs: updatedAtMs,
      );

  /// The marks are read before the records: a record that arrives in between looks
  /// new for a moment, but never deleted.
  Future<({Map<String, _Shadow> shadows, Map<String, SyncQueueData> queued, Map<String, _Record> records})>
  _readContent() async => (
    shadows: await _shadows(_ofContent),
    queued: {
      for (final q in await (_db.select(_db.syncQueue)..where((q) => q.entityType.isIn(contentTypes))).get()) q.id: q,
    },
    records: await _readContentRecords(),
  );

  /// Keys of the records that changed or are gone.
  static List<String> _changedContent(
    ({Map<String, _Shadow> shadows, Map<String, SyncQueueData> queued, Map<String, _Record> records}) state,
  ) {
    final (:shadows, :queued, :records) = state;
    bool isKnown(String key, _Record record) {
      final content = jsonEncode(record.payload);
      final waiting = queued[key];
      if (waiting != null) return waiting.operation == 'upsert' && _isSame(_contentOf(waiting), content);
      final shadow = shadows[key];
      return shadow != null && _isSame(shadow.content, content);
    }

    return [
      for (final MapEntry(:key, :value) in records.entries)
        if (!isKnown(key, value)) key,
      for (final key in {...shadows.keys, ...queued.values.where((q) => q.operation == 'upsert').map((q) => q.id)})
        if (!records.containsKey(key) && queued[key]?.operation != 'delete') key,
    ];
  }

  Future<int> _queueContent(String userId, Set<String> keys) async {
    // Read again: something may have changed since.
    final state = await _readContent();
    final (:shadows, :queued, :records) = state;
    final tombstones = await _db.deletedTombstoneTimes();
    var count = 0;
    for (final key in _changedContent(state).where(keys.contains)) {
      final record = records[key];
      if (record == null) {
        final last = shadows[key]?.updatedAtMs ?? queued[key]?.recordUpdatedAtMs ?? 0;
        await SyncOutboxWriter(_db).enqueueDelete(
          entityType: _typeOf(key),
          entityId: _idOf(key),
          ownerUserId: userId,
          recordUpdatedAtMs: last >= _nowMs() ? last + 1 : _nowMs(),
        );
      } else {
        // A first upload keeps the record's own time, so it cannot overrule a newer
        // edit from another phone; a change made here is newer than what it replaces.
        final known = [?shadows[key]?.updatedAtMs, ?queued[key]?.recordUpdatedAtMs, ?tombstones[key]];
        final at = known.isEmpty
            ? (record.updatedAtMs > 0 ? record.updatedAtMs : _nowMs())
            : [_nowMs(), for (final k in known) k + 1].reduce((a, b) => a > b ? a : b);
        await _upsert(userId, key, record.payload, at);
      }
      count++;
    }
    return count;
  }

  /// Joins what the cloud and the queue know about a record with the key `k`, and
  /// says whether its version `at` still has to be sent.
  static const _joinKnown = '''
    LEFT JOIN sync_queue q ON q.id = k.key
    LEFT JOIN deleted_tombstones t ON t.id = k.key
    LEFT JOIN sync_shadow s ON s.id = k.key
    WHERE CASE WHEN q.id IS NOT NULL THEN q.record_updated_at_ms < k.at
      WHEN t.deleted_at_ms >= k.at THEN 0
      ELSE s.updated_at_ms IS NOT k.at END''';

  /// Compared inside the database: with years of data there are thousands of records.
  Future<List<String>> _unsentIds(String type, {List<String>? among}) async {
    final conditions = [
      if (type == 'workout') "status = 'completed'",
      if (among != null) 'id IN (SELECT value FROM json_each(?))',
    ];
    final rows = await _rows(
      '''
      SELECT k.id FROM (
        SELECT id, '$type::' || id AS key, updated_at_ms AS at FROM ${_versionedTables[type]}
        ${conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}'}
      ) k $_joinKnown;
      ''',
      [if (among != null) Variable.withString(jsonEncode(among))],
    );
    return [for (final r in rows) '${r['id']}'];
  }

  Future<bool> _isUnsent(String key, int updatedAtMs) async => (await _rows(
    'SELECT 1 FROM (SELECT ? AS key, ? AS at) k $_joinKnown;',
    [Variable.withString(key), Variable.withInt(updatedAtMs)],
  )).isNotEmpty;

  Future<int> _queueVersioned(String userId, String type, List<String> found, {required Set<String> queuedDays}) async {
    final ids = await _unsentIds(type, among: found);
    switch (type) {
      case 'workout':
        final workoutRepo = WorkoutRepositoryImpl(_db, PersonalRecordRepositoryImpl(_db));
        for (final id in ids) {
          final detail = await workoutRepo.getWorkoutDetail(id);
          await _upsert(
            userId,
            'workout::$id',
            SyncOutboxWriter.serializeWorkoutDetail(detail),
            detail.workout.updatedAtMs,
          );
        }
      case 'food_entry':
        for (final f in await (_db.select(_db.foodEntries)..where((f) => f.id.isIn(ids))).get()) {
          await _upsert(userId, 'food_entry::${f.id}', foodPayload(f), f.updatedAtMs);
        }
      case 'body_measurement':
        for (final m in await (_db.select(_db.bodyMeasurements)..where((m) => m.id.isIn(ids))).get()) {
          await _upsert(userId, 'body_measurement::${m.id}', _measurementPayload(m), m.updatedAtMs);
          final day = nutritionDateKey(DateTime.fromMillisecondsSinceEpoch(m.measuredAtMs, isUtc: true).toLocal());
          if (queuedDays.contains(day)) continue;
          await _upsert(userId, 'daily_activity::$day', {
            'dateKey': day,
            'bodyWeightGrams': m.bodyWeightGrams,
            'notes': m.notes,
          }, m.updatedAtMs);
        }
    }
    return ids.length;
  }

  Future<int> _queueSingletons(String userId) async {
    // Version 0 marks defaults nobody chose; uploading them could replace real ones.
    final settingsRepo = SettingsRepositoryImpl(_db);
    final profile = await settingsRepo.ensureProfile();
    final settings = await settingsRepo.getSettings();
    final targets = await NutritionRepositoryImpl(_db).getNutritionTargets();
    var count = 0;
    for (final (type, at, payload) in [
      ('profile', profile.updatedAtMs, SyncOutboxWriter.serializeProfile(profile)),
      ('user_settings', settings.updatedAtMs, SyncOutboxWriter.serializeUserSettings(settings)),
      ('nutrition_targets', targets.updatedAtMs, SyncOutboxWriter.serializeNutritionTargets(targets)),
    ]) {
      final key = '$type::${_singletons[type]}';
      if (at <= 0 || !await _isUnsent(key, at)) continue;
      await _upsert(userId, key, payload, at);
      count++;
    }
    return count;
  }

  /// Whether [content] says what was [sent] before. A column added by an app update
  /// is empty here and missing there: that is no change, and uploading every record
  /// again because of it would overrule newer edits from another phone.
  static bool _isSame(String sent, String content) {
    if (sent == content) return true;
    final before = sent.isEmpty ? null : jsonDecode(sent);
    if (before is! SyncRow) return false;
    final now = (jsonDecode(content) as SyncRow)
      ..removeWhere((key, value) => value == null && !before.containsKey(key));
    return const DeepCollectionEquality().equals(before, now);
  }

  static String _contentOf(SyncQueueData row) {
    final payload = jsonDecode(row.payloadJson) as SyncRow..remove('mappedUserId');
    return jsonEncode(payload);
  }

  /// Remembers that the cloud stored [row], exactly as it was sent.
  Future<void> confirm(SyncQueueData row) async {
    if (row.operation == 'delete') {
      await _db.customStatement('DELETE FROM sync_shadow WHERE id = ?;', [row.id]);
    } else {
      await _setShadow(row.id, contentTypes.contains(row.entityType) ? _contentOf(row) : '', row.recordUpdatedAtMs);
    }
  }

  Future<void> _setShadow(String key, String content, int updatedAtMs) => _db.customStatement(
    'INSERT OR REPLACE INTO sync_shadow (id, content, updated_at_ms) VALUES (?, ?, ?);',
    [key, content, updatedAtMs],
  );

  /// Checks the cloud's own list against everything it confirmed earlier. Whatever
  /// is missing or older there is treated as unsent again. Returns how many.
  Future<int> requeueMissing(SyncRow inventory, String userId) async {
    final items = inventory['items'];
    if (items is! Map) return 0;
    var missing = 0;
    await _db.transaction(() async {
      for (final r in await _rows('SELECT id, updated_at_ms AS at FROM sync_shadow;')) {
        final key = '${r['id']}';
        final type = _typeOf(key);
        if (!contentTypes.contains(type) && !_versionedTables.containsKey(type)) continue;
        if ((_int(items[key]) ?? -1) >= (r['at'] as int)) continue;
        await _db.customStatement('DELETE FROM sync_shadow WHERE id = ?;', [key]);
        missing++;
      }
      final photos = (inventory['photoFiles'] as List? ?? const []).toSet();
      for (final r in await _rows("SELECT id, content FROM sync_shadow WHERE id LIKE 'photo_file::%';")) {
        if (r['content'] == '' || photos.contains(_idOf('${r['id']}'))) continue;
        await _db.customStatement('DELETE FROM sync_shadow WHERE id = ?;', [r['id']]);
        missing++;
      }
    });
    if (missing > 0) await queueChanges(userId);
    return missing;
  }

  // ---------------------------------------------------------------------------
  // Image files
  // ---------------------------------------------------------------------------

  /// Images whose transfer is not confirmed. An empty mark means the cloud did not
  /// have the image when this phone asked for it.
  Future<List<CloudFile>> unsettledFiles({bool includeAbsent = false}) async {
    final marks = await _shadows(_ofFiles);
    return [
      for (final f in await files())
        if (marks['photo_file::${f.cloudId}'] case final mark
            when mark == null ||
                (mark.content != f.path && (mark.content.isNotEmpty || includeAbsent || File(f.path).existsSync())))
          f,
    ];
  }

  Future<void> markFile(CloudFile file, {required bool stored}) =>
      _setShadow('photo_file::${file.cloudId}', stored ? file.path : '', _nowMs());

  // ---------------------------------------------------------------------------
  // Writing cloud records into the local tables
  // ---------------------------------------------------------------------------

  /// Set while workouts changed and the personal records do not know it yet.
  static const _outdatedRecords = 'local::personal_records';

  /// Applies a full or incremental snapshot. With [restoring] (first sign-in on this
  /// phone) cloud values replace local placeholders.
  ///
  /// It is written a few records at a time, together with the marks of what the cloud
  /// holds, so the app can be used while years of training come in. If the app is
  /// closed meanwhile, the next sync goes on: the place in the cloud's list of changes
  /// only moves on at the end.
  Future<void> applySnapshot(
    SyncRow snapshot, {
    required String userId,
    required bool restoring,
    required String documentsPath,
  }) async {
    // Catch edits made while the request was under way: they are newer.
    if (!restoring) await queueChanges(userId);
    final writer = _Writer(_db);
    final tombstones = await _db.deletedTombstoneTimes();
    var changed = restoring;
    List<SyncRow> list(String name) => (snapshot[name] as List? ?? const []).whereType<SyncRow>().toList();
    void recordsAreOutdated() => writer.run(
      'INSERT OR REPLACE INTO sync_shadow (id, content, updated_at_ms) VALUES (?, ?, ?);',
      [_outdatedRecords, '', _nowMs()],
    );
    void confirmed(String key, String content, int at) => writer.run(
      'INSERT OR REPLACE INTO sync_shadow (id, content, updated_at_ms) VALUES (?, ?, ?);',
      [key, content, at],
    );

    /// Writes one group. The newest change wins: `keepsLocal` says that a change made
    /// here is still waiting and newer than the cloud's.
    Future<void> group(
      List<String> keys,
      Future<void> Function(Future<bool> Function(String key, int cloudAt) keepsLocal) write,
    ) => _db.transaction(() async {
      final content = keys.where((k) => contentTypes.contains(_typeOf(k))).toSet();
      if (!restoring && content.isNotEmpty) await _queueContent(userId, content);
      final queued = {
        for (final r in await _rows(
          'SELECT id, record_updated_at_ms AS at FROM sync_queue WHERE id IN (SELECT value FROM json_each(?));',
          [Variable.withString(jsonEncode(keys))],
        ))
          '${r['id']}': r['at'] as int,
      };
      await write((key, cloudAt) async {
        final waiting = queued[key];
        if (waiting == null) return false;
        if (waiting >= cloudAt) return true;
        writer.run('DELETE FROM sync_queue WHERE id = ?;', [key]);
        queued.remove(key);
        return false;
      });
      await writer.flush();
    });

    for (final some in list('tombstones').slices(_batch)) {
      final keys = [for (final t in some) '${t['entityType']}::${t['entityId']}'];
      await group(keys, (keepsLocal) async {
        final versions = await _localVersions(keys);
        for (final (i, t) in some.indexed) {
          final key = keys[i];
          final at = _int(t['deletedAtMs']) ?? 0;
          if ((tombstones[key] ?? -1) >= at || await keepsLocal(key, at) || (versions[key] ?? -1) > at) continue;
          await _db.recordDeletedTombstone(
            entityType: _typeOf(key),
            entityId: _idOf(key),
            userId: userId,
            deletedAtMs: at,
          );
          tombstones[key] = at;
          await _deleteLocal(key);
          writer.run('DELETE FROM sync_shadow WHERE id = ?;', [key]);
          if (key.startsWith('workout')) recordsAreOutdated();
          changed = true;
        }
      });
    }

    /// Records that are compared by content.
    Future<void> contents(
      String type,
      List<SyncRow> rows,
      Object? Function(SyncRow r) idOf,
      Future<bool> Function(SyncRow r, int at) apply,
    ) async {
      for (final some in rows.slices(_batch)) {
        await group([for (final r in some) '$type::${idOf(r)}'], (keepsLocal) async {
          final applied = <String, int>{};
          for (final r in some) {
            final key = '$type::${idOf(r)}';
            final at = _int(r['updatedAtMs']) ?? 0;
            if ((tombstones[key] ?? -1) >= at || await keepsLocal(key, at)) continue;
            if (await apply(r, at)) applied[key] = at;
          }
          if (applied.isEmpty) return;
          changed = true;
          await writer.flush();
          // What was stored here is what the cloud is known to hold.
          final local = await _readContentRecords();
          for (final MapEntry(:key, value: at) in applied.entries) {
            if (local[key] case final record?) confirmed(key, jsonEncode(record.payload), at);
          }
        });
      }
    }

    /// Records that are compared by their last-changed time.
    Future<void> versioned(
      String type,
      List<SyncRow> rows,
      int Function(SyncRow r) versionOf,
      Future<void> Function(SyncRow r, int at) apply,
    ) async {
      for (final some in rows.slices(type == 'workout' ? _workoutBatch : _batch * 5)) {
        final keys = [for (final r in some) '$type::${r['id']}'];
        await group(keys, (keepsLocal) async {
          final versions = await _localVersions(keys);
          for (final (i, r) in some.indexed) {
            final key = keys[i];
            final at = versionOf(r);
            if ((tombstones[key] ?? -1) >= at || await keepsLocal(key, at)) continue;
            final local = versions[key] ?? -1;
            if (local < at) {
              await apply(r, at);
              if (type == 'workout') recordsAreOutdated();
              changed = true;
            }
            if (local <= at) confirmed(key, '', at);
          }
        });
      }
    }

    await contents('exercise', list('exercises'), (r) => r['id'], (ex, at) async {
      await _applyExercise(writer, ex, at, documentsPath);
      return true;
    });
    // Measurements come before the photos that point to them.
    await versioned(
      'body_measurement',
      list('bodyMeasurements'),
      (m) => _int(m['updatedAtMs']) ?? _int(m['measuredAtMs']) ?? 0,
      (m, at) => _applyMeasurement(writer, m, at),
    );
    final records = list('records');
    for (final type in contentTypes) {
      await contents(type, records.where((r) => r['entityType'] == type).toList(), (r) => r['entityId'], (r, at) async {
        final payload = r['payload'];
        if (payload is! SyncRow) return false;
        await _applyContent(writer, type, payload, documentsPath);
        return true;
      });
    }
    await versioned(
      'workout',
      list('workouts'),
      (w) => _int(w['updatedAtMs']) ?? _int(w['startedAtMs']) ?? 0,
      (w, at) => _applyWorkout(writer, w, at, tombstones),
    );
    await versioned(
      'food_entry',
      list('foodEntries'),
      (f) => _int(f['updatedAtMs']) ?? _int(f['loggedAtMs']) ?? 0,
      (f, at) => _applyFood(writer, f, at),
    );

    if (!restoring) await _queueSingletons(userId);
    await group([for (final MapEntry(:key, :value) in _singletons.entries) '$key::$value'], (keepsLocal) async {
      final countedWarmups = await _countsWarmups();
      if (await _applySingletons(writer, snapshot, keepsLocal: keepsLocal, restoring: restoring)) changed = true;
      await writer.flush();
      // Records depend on this setting, also when another phone changed it.
      if (await _countsWarmups() != countedWarmups) recordsAreOutdated();
    });

    if ((await _shadows("id = '$_outdatedRecords'")).isNotEmpty) {
      await _db.convertLegacyPhaseMinutes();
      await _db.backfillHistoricalCalculationData();
      await PersonalRecordRepositoryImpl(_db).recalculateAllRecords();
      await _db.customStatement('DELETE FROM sync_shadow WHERE id = ?;', [_outdatedRecords]);
    }
    await _db.setPullState(cursorMs: _int(snapshot['cursorMs']) ?? 0, lastPullAtMs: _nowMs(), restorePending: false);
    if (changed) _db.markTablesUpdated(_db.allTables);
  }

  Future<bool> _countsWarmups() async =>
      (await _rows('SELECT 1 FROM user_settings WHERE include_warmups_in_pr = 1;')).isNotEmpty;

  /// When the local copies were changed last. Records compared by content have the time
  /// the cloud confirmed.
  Future<Map<String, int>> _localVersions(List<String> keys) async {
    final out = <String, int>{};
    for (final MapEntry(key: type, value: some) in groupBy(keys, _typeOf).entries) {
      final table = _versionedTables[type];
      final ids = [for (final key in some) table == null ? key : _idOf(key)];
      for (final r in await _rows(
        'SELECT id, updated_at_ms AS at FROM ${table ?? 'sync_shadow'} WHERE id IN (SELECT value FROM json_each(?));',
        [Variable.withString(jsonEncode(ids))],
      )) {
        out[table == null ? '${r['id']}' : '$type::${r['id']}'] = r['at'] as int;
      }
    }
    return out;
  }

  Future<void> _deleteLocal(String key) async {
    final id = _idOf(key);
    final type = _typeOf(key);
    if (type == 'exercise_pref') {
      await _db.customStatement(
        'UPDATE exercises SET is_favorite = 0, archived_at_ms = NULL, resistance_ratio_bps = NULL, '
        'machine_base_weight_grams = NULL WHERE id = ? AND is_custom = 0;',
        [id],
      );
      return;
    }
    if (type == 'exercise') {
      // An exercise that history still uses stays, hidden from the lists.
      final used = await _rows(
        'SELECT 1 FROM workout_exercises WHERE exercise_id = ?1 UNION SELECT 1 FROM routine_exercises WHERE exercise_id = ?1;',
        [Variable.withString(id)],
      );
      await _db.customStatement(
        used.isEmpty ? 'DELETE FROM exercises WHERE id = ? AND is_custom = 1;' : 'UPDATE exercises SET archived_at_ms = COALESCE(archived_at_ms, updated_at_ms) WHERE id = ? AND is_custom = 1;',
        [id],
      );
      return;
    }
    if (type == 'progress_photo') {
      for (final photo in await _rows('SELECT file_path FROM progress_photos WHERE id = ?;', [
        Variable.withString(id),
      ])) {
        final file = File('${photo['file_path']}');
        if (file.existsSync()) file.deleteSync();
      }
    }
    final table = switch (type) {
      'workout' => 'workouts',
      'workout_set' => 'workout_sets',
      'food_entry' => 'food_entries',
      'body_measurement' => 'body_measurements',
      'routine' => 'routines',
      'workout_split' => 'workout_splits',
      'progress_photo' => 'progress_photos',
      _ => _plainTables[type],
    };
    if (table != null) await _db.customStatement('DELETE FROM $table WHERE id = ?;', [id]);
  }

  Future<String> _muscleOrDefault(_Writer writer, Object? id) async =>
      await writer.exists('muscle_groups', id) ? '$id' : ExerciseSeedCatalog.mgChest;

  /// History can refer to an exercise this phone does not have (an old custom one,
  /// or one built into a newer app version): keep the history, with its name.
  Future<void> _ensureExercise(
    _Writer writer,
    Object? id, {
    Object? name,
    Object? equipment,
    Object? type,
    Object? muscleId,
  }) async {
    if (await writer.exists('exercises', id)) return;
    await writer.upsert('exercises', {
      'id': id,
      'name': '${name ?? 'Exercise'}',
      'equipment': '${equipment ?? 'other'}',
      'exercise_type': '${type ?? 'weighted_reps'}',
      'primary_muscle_id': await _muscleOrDefault(writer, muscleId),
      'is_custom': '$id'.startsWith('10000000-0000-4000-8000-') ? 0 : 1,
      'created_at_ms': 1,
      'updated_at_ms': 1,
    });
  }

  Future<void> _applyExercise(_Writer writer, SyncRow ex, int at, String documentsPath) async {
    final id = '${ex['id']}';
    final details = ex['details'] as SyncRow? ?? const {};
    final row = <String, dynamic>{
      'created_at_ms': at,
      'updated_at_ms': at,
      ...(details['row'] as SyncRow? ?? const {}),
      'id': id,
      'name': '${ex['name'] ?? 'Custom Exercise'}',
      'equipment': '${ex['equipment'] ?? 'other'}',
      'exercise_type': '${ex['exerciseType'] ?? 'weighted_reps'}',
      'is_custom': 1,
    };
    row['primary_muscle_id'] = await _muscleOrDefault(writer, ex['primaryMuscleId'] ?? row['primary_muscle_id']);
    await writer.upsert('exercises', row);

    final muscles =
        (details['muscles'] as List?)?.whereType<SyncRow>().toList() ??
        [
          {'muscle_group_id': row['primary_muscle_id'], 'role': 'primary'},
          for (final m in ex['secondaryMuscleIds'] as List? ?? const []) {'muscle_group_id': m, 'role': 'secondary'},
        ];
    writer.run('DELETE FROM exercise_muscles WHERE exercise_id = ?;', [id]);
    for (final m in muscles) {
      if (!await writer.exists('muscle_groups', m['muscle_group_id'])) continue;
      writer.run('INSERT OR IGNORE INTO exercise_muscles (exercise_id, muscle_group_id, role) VALUES (?, ?, ?);', [
        id,
        m['muscle_group_id'],
        m['role'],
      ]);
    }
    final image = details['image'] as String?;
    writer.run('DELETE FROM exercise_media WHERE exercise_id = ?;', [id]);
    await writer.upsert('exercise_media', {
      'id': 'media-$id',
      'exercise_id': id,
      'media_type': image == null ? 'anatomical_rig' : 'custom_image',
      'asset_path': image == null
          ? ExerciseAnimationRegistry.rigUriForExercise(id)
          : p.join(documentsPath, 'exercise_media', p.basename(image)),
      'caption': '',
      'sort_order': 0,
    });
  }

  Future<void> _applyContent(_Writer writer, String type, SyncRow payload, String documentsPath) async {
    final row = {...payload};
    switch (type) {
      case 'routine':
        if (!await writer.exists('routine_folders', row['folder_id'])) row['folder_id'] = null;
        await writer.upsert('routines', row);
        writer.run('DELETE FROM routine_exercises WHERE routine_id = ?;', [row['id']]);
        for (final e in (payload['exercises'] as List? ?? const []).whereType<SyncRow>()) {
          await _ensureExercise(
            writer,
            e['exercise_id'],
            name: e['exercise_name'],
            equipment: e['equipment'],
            type: e['exercise_type'],
            muscleId: e['primary_muscle_id'],
          );
          await writer.upsert('routine_exercises', e);
          for (final s in (e['sets'] as List? ?? const []).whereType<SyncRow>()) {
            await writer.upsert('routine_sets', s);
          }
        }
      case 'workout_split':
        if (!await writer.exists('routine_folders', row['folder_id'])) row['folder_id'] = null;
        await writer.upsert('workout_splits', row);
      case 'exercise_note':
        await _ensureExercise(writer, row['exercise_id']);
        await writer.upsert('exercise_notes', row);
      case 'exercise_pref':
        if (!await writer.exists('exercises', row['id'])) return;
        writer.run(
          'UPDATE exercises SET is_favorite = ?, archived_at_ms = ?, resistance_ratio_bps = ?, '
          'machine_base_weight_grams = ? WHERE id = ?;',
          [
            row['is_favorite'],
            row['archived_at_ms'],
            row['resistance_ratio_bps'],
            row['machine_base_weight_grams'],
            row['id'],
          ],
        );
      case 'progress_photo':
        if (!await writer.exists('body_measurements', row['measurement_id'])) row['measurement_id'] = null;
        row['file_path'] = p.join(documentsPath, 'progress_photos', p.basename('${row['file_path']}'));
        await writer.upsert('progress_photos', row);
      default:
        final table = _plainTables[type];
        if (table != null) await writer.upsert(table, row);
    }
  }

  Future<void> _applyWorkout(_Writer writer, SyncRow w, int at, Map<String, int> tombstones) async {
    final id = '${w['id']}';
    final started = _int(w['startedAtMs']) ?? at;
    await writer.upsert('workouts', {
      'id': id,
      'routine_id': await writer.exists('routines', w['routineId']) ? w['routineId'] : null,
      'name': '${w['name'] ?? 'Workout'}',
      'notes': '${w['notes'] ?? ''}',
      'status': '${w['status'] ?? 'completed'}',
      'started_at_ms': started,
      'ended_at_ms': _int(w['endedAtMs']),
      'duration_seconds': _int(w['durationSeconds']) ?? 0,
      'warmup_minutes': _int(w['warmupMinutes']) ?? 0,
      'cooldown_minutes': _int(w['cooldownMinutes']) ?? 0,
      'bodyweight_grams_snapshot': _int(w['bodyweightGramsSnapshot']),
      'created_at_ms': _int(w['createdAtMs']) ?? started,
      'updated_at_ms': at,
    });

    writer.run('DELETE FROM workout_phase_activities WHERE workout_id = ?;', [id]);
    for (final (phase, field) in const [('warmup', 'warmupActivities'), ('cooldown', 'cooldownActivities')]) {
      for (final (i, a) in (w[field] as List? ?? const []).whereType<SyncRow>().indexed) {
        await writer.upsert('workout_phase_activities', {
          'id': a['id'],
          'workout_id': id,
          'phase': phase,
          'name': '${a['name']}',
          'duration_seconds': _int(a['durationSeconds']),
          'distance_mm': _int(a['distanceMm']),
          'notes': '${a['notes'] ?? ''}',
          'sort_order': _int(a['sortOrder']) ?? i,
          'created_at_ms': started,
          'updated_at_ms': at,
        });
      }
    }

    writer.run('DELETE FROM workout_tag_links WHERE workout_id = ?;', [id]);
    for (final tag in w['tagIds'] as List? ?? const []) {
      if (!await writer.exists('workout_tags', tag)) continue;
      writer.run('INSERT OR IGNORE INTO workout_tag_links (workout_id, tag_id) VALUES (?, ?);', [id, tag]);
    }

    final exercises = (w['exercises'] as List? ?? const []).whereType<SyncRow>().toList();
    // The cloud copy is the newer one: what it no longer contains was removed.
    writer.run('DELETE FROM workout_exercises WHERE workout_id = ? AND id NOT IN (SELECT value FROM json_each(?));', [
      id,
      jsonEncode([for (final e in exercises) e['id']]),
    ]);
    for (final (i, e) in exercises.indexed) {
      if (e['id'] == null || e['exerciseId'] == null) continue;
      await _ensureExercise(
        writer,
        e['exerciseId'],
        name: e['exerciseName'],
        equipment: e['equipment'],
        type: e['exerciseType'],
        muscleId: e['primaryMuscleId'],
      );
      final calc = e['calculation'] as SyncRow?;
      await writer.upsert('workout_exercises', {
        'id': e['id'],
        'workout_id': id,
        'exercise_id': e['exerciseId'],
        'exercise_name_snapshot': '${e['exerciseName'] ?? 'Exercise'}',
        'exercise_type_snapshot': '${e['exerciseType'] ?? 'weighted_reps'}',
        'equipment_snapshot': '${e['equipment'] ?? 'other'}',
        'primary_muscle_id_snapshot': await _muscleOrDefault(writer, e['primaryMuscleId']),
        'sort_order': _int(e['sortOrder']) ?? i,
        if (e.containsKey('restSeconds')) 'rest_seconds': _int(e['restSeconds']) ?? 90,
        if (e.containsKey('notes')) 'notes': '${e['notes'] ?? ''}',
        if (e.containsKey('supersetGroupId')) 'superset_group_id': e['supersetGroupId'],
        if (e.containsKey('supersetOrder')) 'superset_order': _int(e['supersetOrder']),
        if (e['loadInputMode'] is String) 'load_input_mode': e['loadInputMode'],
        if (calc != null) ...{
          'resistance_mode_snapshot': calc['resistanceMode'],
          'bodyweight_factor_bps_snapshot': calc['bodyweightFactorBps'],
          'resistance_ratio_bps_snapshot': calc['resistanceRatioBps'],
          'machine_base_weight_grams_snapshot': calc['machineBaseWeightGrams'],
          'is_unilateral_snapshot': calc['isUnilateral'] == null ? null : (calc['isUnilateral'] == true ? 1 : 0),
        },
      });
      final sets = (e['sets'] as List? ?? const [])
          .whereType<SyncRow>()
          .where((s) => s['id'] != null && (tombstones['workout_set::${s['id']}'] ?? -1) < at)
          .toList();
      writer.run(
        'DELETE FROM workout_sets WHERE workout_exercise_id = ? AND id NOT IN (SELECT value FROM json_each(?));',
        [
          e['id'],
          jsonEncode([for (final s in sets) s['id']]),
        ],
      );
      for (final (j, s) in sets.indexed) {
        await writer.upsert('workout_sets', {
          'id': s['id'],
          'workout_exercise_id': e['id'],
          'sort_order': _int(s['sortOrder']) ?? j,
          'set_type': '${s['setType'] ?? 'normal'}',
          'weight_grams': _int(s['weightGrams']),
          'reps': _int(s['reps']),
          'duration_seconds': _int(s['durationSeconds']),
          'distance_mm': _int(s['distanceMm']),
          'is_completed': s['isCompleted'] == true ? 1 : 0,
          'completed_at_ms': _int(s['completedAtMs']),
          if (s.containsKey('rpeTenths')) 'rpe_tenths': _int(s['rpeTenths']),
          if (s.containsKey('notes')) 'notes': '${s['notes'] ?? ''}',
          if (s.containsKey('assistanceGrams')) 'assistance_grams': _int(s['assistanceGrams']),
          if (s.containsKey('manualEffectiveLoadGrams'))
            'manual_effective_load_grams': _int(s['manualEffectiveLoadGrams']),
        });
      }
    }
  }

  static SyncRow foodPayload(FoodEntry f) => {
    'id': f.id,
    'loggedDateKey': f.loggedDateKey,
    'loggedAtMs': f.loggedAtMs,
    'mealCategory': f.mealType,
    'foodId': f.foodId,
    'foodName': f.foodName,
    'quantity': f.quantity,
    'unit': f.unit,
    'estimatedGrams': f.estimatedGrams,
    'caloriesKcal': f.caloriesKcal,
    'proteinGrams': f.proteinGrams,
    'carbsGrams': f.carbsGrams,
    'fatGrams': f.fatGrams,
    'fiberGrams': f.fiberGrams,
    'source': f.source,
    'isEstimated': f.isEstimated,
    'confidenceLevel': f.confidenceLevel,
    'uncertaintyNote': f.uncertaintyNote,
    'aiRequestKey': f.aiRequestKey,
    'notes': f.notes,
    'createdAtMs': f.createdAtMs,
  };

  Future<void> _applyFood(_Writer writer, SyncRow f, int at) async {
    final logged = _int(f['loggedAtMs']) ?? at;
    await writer.upsert('food_entries', {
      'id': f['id'],
      'logged_date_key': '${f['loggedDateKey'] ?? nutritionDateKey(DateTime.fromMillisecondsSinceEpoch(logged))}',
      'logged_at_ms': logged,
      'meal_type': '${f['mealCategory'] ?? MealSlot.first.dbValue}',
      'food_id': f['foodId'],
      'food_name': '${f['foodName'] ?? 'Food'}',
      'quantity': _double(f['quantity']) ?? 1.0,
      'unit': '${f['unit'] ?? 'serving'}',
      'estimated_grams': _double(f['estimatedGrams']),
      'calories_kcal': _double(f['caloriesKcal']) ?? 0.0,
      'protein_grams': _double(f['proteinGrams']) ?? 0.0,
      'carbs_grams': _double(f['carbsGrams']) ?? 0.0,
      'fat_grams': _double(f['fatGrams']) ?? 0.0,
      'fiber_grams': _double(f['fiberGrams']),
      'source': '${f['source'] ?? 'manual_catalog'}',
      'is_estimated': f['isEstimated'] == true ? 1 : 0,
      if (f.containsKey('confidenceLevel')) 'confidence_level': f['confidenceLevel'],
      if (f.containsKey('uncertaintyNote')) 'uncertainty_note': f['uncertaintyNote'],
      if (f.containsKey('aiRequestKey')) 'ai_request_key': f['aiRequestKey'],
      'notes': '${f['notes'] ?? ''}',
      'created_at_ms': _int(f['createdAtMs']) ?? logged,
      'updated_at_ms': at,
    });
  }

  /// Measurement columns that travel under their camelCase name.
  static const _measurementFields = {
    'measuredAtMs': 'measured_at_ms',
    'bodyWeightGrams': 'body_weight_grams',
    'bodyFatBasisPoints': 'body_fat_basis_points',
    'neckMm': 'neck_mm',
    'shouldersMm': 'shoulders_mm',
    'chestMm': 'chest_mm',
    'leftBicepsMm': 'left_biceps_mm',
    'rightBicepsMm': 'right_biceps_mm',
    'leftForearmMm': 'left_forearm_mm',
    'rightForearmMm': 'right_forearm_mm',
    'waistMm': 'waist_mm',
    'abdomenMm': 'abdomen_mm',
    'hipsMm': 'hips_mm',
    'leftThighMm': 'left_thigh_mm',
    'rightThighMm': 'right_thigh_mm',
    'leftCalfMm': 'left_calf_mm',
    'rightCalfMm': 'right_calf_mm',
  };

  static SyncRow _measurementPayload(BodyMeasurement m) {
    final json = m.toJson();
    return {
      'id': m.id,
      for (final name in _measurementFields.keys) name: json[name],
      'notes': m.notes,
      'createdAtMs': m.createdAtMs,
      'updatedAtMs': m.updatedAtMs,
    };
  }

  Future<void> _applyMeasurement(_Writer writer, SyncRow m, int at) => writer.upsert('body_measurements', {
    'id': m['id'],
    for (final MapEntry(key: name, value: column) in _measurementFields.entries) column: _int(m[name]),
    'measured_at_ms': _int(m['measuredAtMs']) ?? at,
    'notes': '${m['notes'] ?? ''}',
    'created_at_ms': _int(m['createdAtMs']) ?? at,
    'updated_at_ms': at,
  });

  /// Returns whether anything here changed.
  Future<bool> _applySingletons(
    _Writer writer,
    SyncRow snapshot, {
    required Future<bool> Function(String key, int cloudAt) keepsLocal,
    required bool restoring,
  }) async {
    final clock = snapshot['syncClock'] as Map? ?? const {};
    var changed = false;

    /// Returns the version to store, or null when the local copy stays.
    Future<int?> newer(String type, String table) async {
      final key = '$type::${_singletons[type]}';
      final at = _int(clock[type]) ?? 0;
      if (await keepsLocal(key, at)) return null;
      final rows = await _rows('SELECT updated_at_ms AS at FROM $table WHERE id = ?;', [
        Variable.withString(_singletons[type]!),
      ]);
      final local = rows.isEmpty ? -1 : rows.first['at'] as int;
      if (!restoring && local > 0 && local >= at) {
        if (local == at) await _setShadow(key, '', at);
        return null;
      }
      changed = true;
      return at;
    }

    final profile = snapshot['profile'];
    if (profile is SyncRow) {
      final at = await newer('profile', 'user_profiles');
      if (at != null) {
        final hasHistory =
            (snapshot['workouts'] as List? ?? const []).isNotEmpty ||
            profile['heightMm'] != null ||
            profile['currentWeightGrams'] != null ||
            await _db.hasUnclaimedLocalData();
        await writer.upsert('user_profiles', {
          'id': AppDatabase.defaultProfileId,
          'display_name': '${profile['displayName'] ?? 'Athlete'}',
          'gender': '${profile['gender'] ?? 'male'}',
          'dob_ms': _int(profile['dobMs']),
          'height_mm': _int(profile['heightMm']),
          'current_weight_grams': _int(profile['currentWeightGrams']),
          'target_weight_grams': _int(profile['targetWeightGrams']),
          'weekly_workout_goal': _int(profile['weeklyWorkoutGoal']) ?? 4,
          if (hasHistory) 'onboarding_completed': 1,
          'created_at_ms': _nowMs(),
          'updated_at_ms': at,
        });
        if (at > 0) await _setShadow('profile::${AppDatabase.defaultProfileId}', '', at);
      }
    }

    final s = snapshot['settings'];
    if (s is SyncRow && s.isNotEmpty) {
      final at = await newer('user_settings', 'user_settings');
      if (at != null) {
        // Only what the cloud has: a setting it never received keeps its default.
        const fields = {
          'themeMode': 'theme_mode',
          'themeVariant': 'theme_variant',
          'weightUnit': 'weight_unit',
          'distanceUnit': 'distance_unit',
          'measurementUnit': 'measurement_unit',
          'weekStartDay': 'week_start_day',
          'defaultRestSeconds': 'default_rest_seconds',
          'betweenExercisesRestSeconds': 'between_exercises_rest_seconds',
          'timerSoundEnabled': 'timer_sound_enabled',
          'timerSoundKey': 'timer_sound_key',
          'timerVolume': 'timer_volume',
          'previousValueMode': 'previous_value_mode',
          'keepScreenAwake': 'keep_screen_awake',
          'smartSupersetScrolling': 'smart_superset_scrolling',
          'hapticFeedback': 'haptic_feedback',
          'prNotifications': 'pr_notifications',
          'prSoundKey': 'pr_sound_key',
          'prSoundEnabled': 'pr_sound_enabled',
          'prSoundVolume': 'pr_sound_volume',
          'includeWarmupsInPr': 'include_warmups_in_pr',
          'restTimerEnabled': 'rest_timer_enabled',
          'restTimerMode': 'rest_timer_mode',
          'bodyModel': 'body_model',
          'restCompletionNotification': 'rest_completion_notification',
          'vibrationPattern': 'vibration_pattern',
        };
        await writer.upsert('user_settings', {
          'id': AppDatabase.defaultSettingsId,
          for (final MapEntry(key: name, value: column) in fields.entries)
            if (s[name] != null) column: s[name] is bool ? (s[name] == true ? 1 : 0) : s[name],
          'active_split_id': s['activeSplitId'],
          'active_split_folder_id': s['activeSplitFolderId'],
          'updated_at_ms': at,
        });
        if (at > 0) await _setShadow('user_settings::${AppDatabase.defaultSettingsId}', '', at);
      }
    }

    final t = snapshot['nutritionTargets'];
    if (t is SyncRow && t.isNotEmpty) {
      final at = await newer('nutrition_targets', 'nutrition_targets');
      if (at != null) {
        await writer.upsert('nutrition_targets', {
          'id': AppDatabase.defaultNutritionTargetsId,
          'calories_kcal': (t['caloriesKcal'] as num?)?.round() ?? 2200,
          'protein_grams': _double(t['proteinGrams']) ?? 140.0,
          'carbs_grams': _double(t['carbsGrams']) ?? 240.0,
          'fat_grams': _double(t['fatGrams']) ?? 70.0,
          'fiber_grams': _double(t['fiberGrams']) ?? 30.0,
          'updated_at_ms': at,
        });
        if (at > 0) await _setShadow('nutrition_targets::${AppDatabase.defaultNutritionTargetsId}', '', at);
      }
    }
    return changed;
  }

  /// A workout that is still running lives only on this phone until it is finished.
  Future<bool> hasUnfinishedWorkout() async => (await _rows('SELECT 1 FROM workouts WHERE status = ? LIMIT 1;', [
    Variable.withString(WorkoutStatus.inProgress.dbValue),
  ])).isNotEmpty;
}

/// Collects what a group of records changes and writes it with one request, and knows
/// which rows exist by then: asking for every set of every workout takes minutes.
class _Writer {
  _Writer(this._db);

  final AppDatabase _db;
  final _columns = <String, Set<String>>{};
  final _ids = <String, Set<String>>{};
  final _statements = <(String, List<Object?>)>[];

  void run(String sql, List<Object?> values) => _statements.add((sql, values));

  Future<void> flush() async {
    if (_statements.isEmpty) return;
    final statements = [..._statements];
    _statements.clear();
    await _db.batch((batch) {
      for (final (sql, values) in statements) {
        batch.customStatement(sql, values);
      }
    });
  }

  Future<bool> exists(String table, Object? id) async {
    if (id == null) return false;
    var ids = _ids[table];
    if (ids == null) {
      await flush();
      ids = _ids[table] = {for (final r in await _db.customSelect('SELECT id FROM $table;').get()) '${r.data['id']}'};
    }
    return ids.contains('$id');
  }

  /// Inserts or updates one row, keeping only columns this app version has.
  Future<void> upsert(String table, SyncRow row) async {
    final columns = _columns[table] ??= {
      for (final c in await _db.customSelect('PRAGMA table_info($table);').get()) '${c.data['name']}',
    };
    final names = row.keys.where(columns.contains).toList();
    final updates = names.where((n) => n != 'id').map((n) => '$n = excluded.$n').join(', ');
    run(
      'INSERT INTO $table (${names.join(', ')}) VALUES (${List.filled(names.length, '?').join(', ')}) '
      'ON CONFLICT(id) DO UPDATE SET $updates;',
      [for (final n in names) row[n]],
    );
    _ids[table]?.add('${row['id']}');
  }
}
