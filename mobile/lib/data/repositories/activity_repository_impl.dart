import 'dart:math';

import 'package:drift/drift.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:ironlog/domain/services/activity_validation.dart';
import 'package:uuid/uuid.dart';

/// Cardio and sports entries. Changes reach the cloud through the record scan that
/// watches this table (see CloudRecordSync).
class ActivityRepositoryImpl implements ActivityRepository {
  const ActivityRepositoryImpl(this._db);

  final AppDatabase _db;

  static ActivityLogEntity entityOf(ActivityLogRow r) => ActivityLogEntity(
    id: r.id,
    type: ActivityType.fromDb(r.activityType, ActivityKind.fromDb(r.kind)),
    name: r.name,
    startedAtMs: r.startedAtMs,
    hasStartTime: r.dateOnly != true,
    dateKey: r.dateKey,
    durationSeconds: r.durationSeconds,
    distanceMeters: r.distanceMeters,
    elevationGainMm: r.elevationGainMm,
    poolLengthMm: r.poolLengthMm,
    laps: r.laps,
    steps: r.steps,
    cadencePerMinute: r.cadencePerMinute,
    caloriesKcal: r.caloriesKcal,
    avgHeartRateBpm: r.avgHeartRateBpm,
    maxHeartRateBpm: r.maxHeartRateBpm,
    notes: r.notes,
    createdAtMs: r.createdAtMs,
  );

  @override
  Stream<List<ActivityLogEntity>> watchActivities() =>
      (_db.select(_db.activityLogs)..orderBy([
            (t) => OrderingTerm.desc(t.startedAtMs),
            (t) => OrderingTerm.desc(t.createdAtMs),
            (t) => OrderingTerm.asc(t.id),
          ]))
          .watch()
          .map((rows) => rows.map(entityOf).toList());

  @override
  Future<ActivityLogEntity> saveActivity(ActivityLogEntity activity) async {
    final a = activity.fitted;
    final problems = activityProblems(a, now: DateTime.now());
    if (problems.isNotEmpty) throw ValidationFailure(problems.values.first);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final id = a.id.isEmpty ? const Uuid().v4() : a.id;
    final row = await _db.transaction(() async {
      final existing = await (_db.select(_db.activityLogs)..where((t) => t.id.equals(id))).getSingleOrNull();
      // An activity only a newer app knows is shown as "Other" here: it stays what it is.
      final unknown =
          existing != null &&
          ActivityType.byId(existing.activityType) == null &&
          a.type == ActivityType.fromDb(existing.activityType, ActivityKind.fromDb(existing.kind));
      // A row from before version 16 may have details in the cloud that never reached
      // this phone. Null tells the server so; anything else means "these are all".
      final hasDetails = [
        a.elevationGainMm,
        a.poolLengthMm,
        a.laps,
        a.cadencePerMinute,
        a.maxHeartRateBpm,
      ].any((v) => v != null);
      final incomplete = a.hasStartTime && !hasDetails && existing != null && existing.dateOnly == null;
      await _db
          .into(_db.activityLogs)
          .insertOnConflictUpdate(
            ActivityLogsCompanion.insert(
              id: id,
              kind: a.kind.dbValue,
              activityType: unknown ? existing.activityType : a.type.dbValue,
              name: a.name,
              // Without a start time: noon, or now if that is still to come.
              startedAtMs: a.hasStartTime ? a.startedAtMs : min(a.startedLocal.millisecondsSinceEpoch, now),
              dateKey: nutritionDateKey(a.startedLocal),
              dateOnly: Value(incomplete ? null : !a.hasStartTime),
              durationSeconds: a.durationSeconds,
              distanceMeters: Value(a.distanceMeters),
              elevationGainMm: Value(a.elevationGainMm),
              poolLengthMm: Value(a.poolLengthMm),
              laps: Value(a.laps),
              steps: Value(a.steps),
              cadencePerMinute: Value(a.cadencePerMinute),
              caloriesKcal: Value(a.caloriesKcal),
              avgHeartRateBpm: Value(a.avgHeartRateBpm),
              maxHeartRateBpm: Value(a.maxHeartRateBpm),
              notes: Value(a.notes),
              createdAtMs: existing?.createdAtMs ?? now,
              updatedAtMs: now,
            ),
          );
      return (_db.select(_db.activityLogs)..where((t) => t.id.equals(id))).getSingle();
    });
    return entityOf(row);
  }

  @override
  Future<void> deleteActivity(String id) => (_db.delete(_db.activityLogs)..where((t) => t.id.equals(id))).go();
}
