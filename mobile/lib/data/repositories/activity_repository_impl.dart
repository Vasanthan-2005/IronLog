import 'package:drift/drift.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:uuid/uuid.dart';

/// Cardio and sports entries. Changes reach the cloud through the record scan that
/// watches this table (see CloudRecordSync).
class ActivityRepositoryImpl implements ActivityRepository {
  const ActivityRepositoryImpl(this._db);

  final AppDatabase _db;

  static ActivityLogEntity _map(ActivityLogRow r) => ActivityLogEntity(
    id: r.id,
    type: ActivityType.fromDb(r.activityType, ActivityKind.fromDb(r.kind)),
    name: r.name,
    startedAtMs: r.startedAtMs,
    durationSeconds: r.durationSeconds,
    distanceMeters: r.distanceMeters,
    caloriesKcal: r.caloriesKcal,
    avgHeartRateBpm: r.avgHeartRateBpm,
    steps: r.steps,
    notes: r.notes,
  );

  @override
  Stream<List<ActivityLogEntity>> watchActivities() => (_db.select(_db.activityLogs)
        ..orderBy([(t) => OrderingTerm.desc(t.startedAtMs), (t) => OrderingTerm.asc(t.id)]))
      .watch()
      .map((rows) => rows.map(_map).toList());

  @override
  Future<ActivityLogEntity> saveActivity(ActivityLogEntity a) async {
    final name = a.name.trim().isEmpty ? a.type.label : a.name.trim();
    if (a.type.isCustom && a.name.trim().isEmpty) {
      throw const ValidationFailure('Give the activity a name.');
    }
    if (a.durationSeconds <= 0) throw const ValidationFailure('Enter how long it took.');
    if (a.durationSeconds > 24 * 3600) throw const ValidationFailure('An activity can last at most 24 hours.');
    if ([a.distanceMeters, a.caloriesKcal, a.avgHeartRateBpm, a.steps].any((v) => v != null && v < 0)) {
      throw const ValidationFailure('Values cannot be negative.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final id = a.id.isEmpty ? const Uuid().v4() : a.id;
    // A value that does not belong to the type (after changing it) is not kept.
    int? only(ActivityField field, int? value) => a.type.fields.contains(field) ? value : null;
    final row = await _db.transaction(() async {
      final existing = await (_db.select(_db.activityLogs)..where((t) => t.id.equals(id))).getSingleOrNull();
      await _db.into(_db.activityLogs).insertOnConflictUpdate(ActivityLogsCompanion.insert(
        id: id,
        kind: a.kind.dbValue,
        activityType: a.type.dbValue,
        name: name,
        startedAtMs: a.startedAtMs,
        dateKey: nutritionDateKey(a.startedLocal),
        durationSeconds: a.durationSeconds,
        distanceMeters: Value(only(ActivityField.distance, a.distanceMeters)),
        caloriesKcal: Value(only(ActivityField.calories, a.caloriesKcal)),
        avgHeartRateBpm: Value(only(ActivityField.heartRate, a.avgHeartRateBpm)),
        steps: Value(only(ActivityField.steps, a.steps)),
        notes: Value(a.notes.trim()),
        createdAtMs: existing?.createdAtMs ?? now,
        updatedAtMs: now,
      ));
      return (_db.select(_db.activityLogs)..where((t) => t.id.equals(id))).getSingle();
    });
    return _map(row);
  }

  @override
  Future<void> deleteActivity(String id) =>
      (_db.delete(_db.activityLogs)..where((t) => t.id.equals(id))).go();
}
