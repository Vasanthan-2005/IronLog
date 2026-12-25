import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show mapEquals, visibleForTesting;
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/database/workout_rows.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/domain/services/workout_idle_rule.dart';
import 'package:uuid/uuid.dart';

class WorkoutRepositoryImpl implements WorkoutRepository {
  WorkoutRepositoryImpl(this._db, this._prRepository);

  final AppDatabase _db;
  final PersonalRecordRepository _prRepository;
  static const _uuid = Uuid();

  @override
  Stream<WorkoutDetailEntity?> watchActiveWorkout() {
    return _db
        .customSelect(
          "SELECT id FROM workouts WHERE status = 'in_progress' ORDER BY started_at_ms DESC LIMIT 1;",
          readsFrom: {
            _db.workouts,
            _db.workoutExercises,
            _db.workoutSets,
            _db.workoutPhaseActivities,
            _db.userSettings,
          },
        )
        .watch()
        .asyncMap((rows) async {
          if (rows.isEmpty) return null;
          return getWorkoutDetail(rows.first.read<String>('id'));
        });
  }

  @override
  Future<WorkoutDetailEntity?> getActiveWorkout() async {
    final row =
        await (_db.select(_db.workouts)
              ..where((t) => t.status.equals(WorkoutStatus.inProgress.dbValue))
              ..orderBy([(t) => OrderingTerm.desc(t.startedAtMs)])
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    return getWorkoutDetail(row.id);
  }

  @override
  Future<AutoFinishedWorkout?> finishIdleWorkout({int? nowMs}) async {
    final now = nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    final open = _db.select(_db.workouts)
      ..where((t) => t.status.equals(WorkoutStatus.inProgress.dbValue))
      ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]);
    bool canBeOver(Workout w) =>
        w.lastEntryAtMs == null || WorkoutIdleRule.isOver(lastEntryMs: w.lastEntryAtMs!, nowMs: now);
    if (!(await open.get()).any(canBeOver)) return null;

    // The app and the background job can come here at the same time. Read again inside the
    // transaction, a workout is still open only for the first of them.
    return _db.transaction(() async {
      AutoFinishedWorkout? finished;
      for (final row in await open.get()) {
        if (!canBeOver(row)) continue;
        final detail = await getWorkoutDetail(row.id);
        final lastEntryMs = detail.lastEntryMs;
        if (!WorkoutIdleRule.isOver(lastEntryMs: lastEntryMs, nowMs: now)) continue;
        if (detail.exercises.isEmpty && detail.phaseActivities.isEmpty && row.notes.trim().isEmpty) {
          await discardWorkout(row.id); // Opened and left again: there is nothing to keep.
          continue;
        }
        final endedAtMs = WorkoutIdleRule.endMs(lastEntryMs);
        await _complete(
          row,
          now: now,
          endedAtMs: endedAtMs,
          automatically: true,
          durationSeconds: row.durationSeconds > 0
              ? row.durationSeconds
              : WorkoutIdleRule.activeSeconds(
                  startedAtMs: row.startedAtMs,
                  endedAtMs: endedAtMs,
                  pausedMs: row.accumulatedPausedMs,
                  pauses: await _pausesOf(row.id),
                  openPauseAtMs: row.pausedAtMs,
                ),
        );
        await _logEvent(row.id, _autoFinished, {'endedAtMs': endedAtMs}, now);
        finished = AutoFinishedWorkout(workoutId: row.id, name: row.name, endedAtMs: endedAtMs);
      }
      return finished;
    });
  }

  static const _autoFinished = 'auto_finished';

  @override
  Stream<AutoFinishedWorkout?> watchAutoFinished() => _db
      .customSelect(
        'SELECT w.id, w.name, w.ended_at_ms FROM workout_events e JOIN workouts w ON w.id = e.workout_id '
        "WHERE e.event_type = '$_autoFinished' AND w.status = 'completed' ORDER BY e.occurred_at_ms DESC LIMIT 1;",
        readsFrom: {_db.workoutEvents, _db.workouts},
      )
      .watchSingleOrNull()
      .map(
        (row) => row == null
            ? null
            : AutoFinishedWorkout(
                workoutId: row.read<String>('id'),
                name: row.read<String>('name'),
                endedAtMs: row.readNullable<int>('ended_at_ms') ?? 0,
              ),
      )
      .distinct();

  @override
  Future<void> dismissAutoFinished() => (_db.update(_db.workoutEvents)
        ..where((t) => t.eventType.equals(_autoFinished)))
      .write(const WorkoutEventsCompanion(eventType: Value('${_autoFinished}_seen')));

  /// The pauses of a workout that are over.
  Future<List<({int fromMs, int toMs})>> _pausesOf(String workoutId) async {
    final rows = await (_db.select(_db.workoutEvents)
          ..where((t) => t.workoutId.equals(workoutId) & t.eventType.equals('resumed')))
        .get();
    return [
      for (final row in rows)
        if (jsonDecode(row.payloadJson) case {'pausedAtMs': final int from}) (fromMs: from, toMs: row.occurredAtMs),
    ];
  }

  /// The workout was changed. One that is under way remembers it as its last entry.
  Future<void> _changed(String workoutId, int now) => _db.customUpdate(
    "UPDATE workouts SET updated_at_ms = ?1, last_entry_at_ms = CASE status WHEN 'in_progress' THEN ?1 END WHERE id = ?2;",
    variables: [Variable.withInt(now), Variable.withString(workoutId)],
    updates: {_db.workouts},
    updateKind: UpdateKind.update,
  );

  /// Remembers when something was logged. Call it inside the transaction that logs it.
  Future<void> _logged(String workoutExerciseId, int now) async {
    final open = await _db.customUpdate(
      "UPDATE workouts SET last_entry_at_ms = ?1 WHERE status = 'in_progress' "
      'AND id = (SELECT workout_id FROM workout_exercises WHERE id = ?2);',
      variables: [Variable.withInt(now), Variable.withString(workoutExerciseId)],
      updates: {_db.workouts},
      updateKind: UpdateKind.update,
    );
    if (open > 0) return;
    // The workout was finished while a set was being typed in. It belongs to it all the same,
    // so the records and the cloud have to know it too.
    final exercise = await (_db.select(_db.workoutExercises)..where((t) => t.id.equals(workoutExerciseId)))
        .getSingleOrNull();
    if (exercise == null) return;
    await (_db.update(_db.workouts)..where((t) => t.id.equals(exercise.workoutId)))
        .write(WorkoutsCompanion(updatedAtMs: Value(now)));
    await _prRepository.recalculateAllRecords();
    await _enqueueIfCompleted(exercise.workoutId, now);
  }

  /// Call this inside the transaction that inserts the workout: checked outside
  /// it, a double tap passes twice and starts two workouts.
  Future<void> _ensureNoActiveWorkout() async {
    // One that was forgotten is over; it does not stand in the way of a new one.
    await finishIdleWorkout();
    final existing =
        await (_db.select(_db.workouts)
              ..where((t) => t.status.equals(WorkoutStatus.inProgress.dbValue))
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) {
      throw const ValidationFailure(
        'An active workout is already in progress. Finish or discard it before starting a new one.',
      );
    }
  }

  Future<int?> _resolveCurrentBodyweightGrams() async {
    final profile =
        await (_db.select(_db.userProfiles)
              ..where((t) => t.id.equals(AppDatabase.defaultProfileId)))
            .getSingleOrNull();
    if (profile?.currentWeightGrams != null &&
        profile!.currentWeightGrams! > 0) {
      return profile.currentWeightGrams;
    }
    final latestBw =
        await (_db.select(_db.bodyMeasurements)
              ..where((t) => t.bodyWeightGrams.isNotNull())
              ..orderBy([(t) => OrderingTerm.desc(t.measuredAtMs)])
              ..limit(1))
            .getSingleOrNull();
    if (latestBw?.bodyWeightGrams != null && latestBw!.bodyWeightGrams! > 0) {
      return latestBw.bodyWeightGrams;
    }
    return null;
  }

  ExerciseCalculationProfile _profileFromExerciseRow(Exercise ex) {
    final stabs = <String>[];
    if (ex.stabilizerMuscleIdsJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(ex.stabilizerMuscleIdsJson);
        if (decoded is List) stabs.addAll(decoded.whereType<String>());
      } catch (_) {}
    }
    return ExerciseCalculationEngine.resolveProfile(
      exerciseId: ex.id,
      exerciseName: ex.name,
      equipment: EquipmentType.fromDb(ex.equipment),
      exerciseType: ExerciseType.fromDb(ex.exerciseType),
      primaryMuscleId: ex.primaryMuscleId,
      stabilizerMuscleIds: stabs,
      resistanceModeOverride: ResistanceCalculationMode.fromDbOrNull(
        ex.resistanceMode,
      ),
      bodyweightFactorOverride: ex.bodyweightFactorBps != null
          ? ex.bodyweightFactorBps! / 10000.0
          : null,
      resistanceRatioOverride: ex.resistanceRatioBps != null
          ? ex.resistanceRatioBps! / 10000.0
          : null,
      machineBaseWeightGramsOverride: ex.machineBaseWeightGrams,
      isUnilateralOverride: ex.isUnilateral,
      supportsPerHandPairInputOverride: ex.supportsPerHandPair,
    );
  }

  @override
  Future<WorkoutDetailEntity> startEmptyWorkout({
    String name = 'Workout',
  }) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final id = _uuid.v4();
    final title = name.trim().isEmpty ? 'Workout' : name.trim();
    final bwSnapshot = await _resolveCurrentBodyweightGrams();

    await _db.transaction(() async {
      await _ensureNoActiveWorkout();
      await _db
          .into(_db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              id: id,
              name: title,
              startedAtMs: now,
              status: Value(WorkoutStatus.inProgress.dbValue),
              bodyweightGramsSnapshot: Value(bwSnapshot),
              lastEntryAtMs: Value(now),
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );
      await _logEvent(id, 'started_empty', {'name': title}, now);
    });

    return getWorkoutDetail(id);
  }

  @override
  Future<WorkoutDetailEntity> startRoutineWorkout(String routineId) async {
    final routine = await (_db.select(
      _db.routines,
    )..where((t) => t.id.equals(routineId))).getSingleOrNull();
    if (routine == null) {
      throw NotFoundFailure('Routine not found: $routineId');
    }

    final settingsRow =
        await (_db.select(_db.userSettings)
              ..where((t) => t.id.equals(AppDatabase.defaultSettingsId)))
            .getSingleOrNull();
    final defaultRest = settingsRow?.defaultRestSeconds ?? 90;
    final isAutoRest = (settingsRow?.restTimerMode ?? 'auto') == 'auto';
    final muscleRows = await _db.select(_db.muscleGroups).get();
    final slugByMuscleId = {for (final m in muscleRows) m.id: m.slug};

    final reJoin =
        await (_db.select(_db.routineExercises).join([
                innerJoin(
                  _db.exercises,
                  _db.exercises.id.equalsExp(_db.routineExercises.exerciseId),
                ),
              ])
              ..where(_db.routineExercises.routineId.equals(routineId))
              ..orderBy([OrderingTerm.asc(_db.routineExercises.sortOrder)]))
            .get();

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final workoutId = _uuid.v4();
    final supersetMap = <String, String>{};
    final bwSnapshot = await _resolveCurrentBodyweightGrams();

    await _db.transaction(() async {
      await _ensureNoActiveWorkout();
      await _db
          .into(_db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              id: workoutId,
              routineId: Value(routine.id),
              name: routine.name,
              startedAtMs: now,
              notes: Value(routine.notes),
              status: Value(WorkoutStatus.inProgress.dbValue),
              bodyweightGramsSnapshot: Value(bwSnapshot),
              lastEntryAtMs: Value(now),
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );

      for (var i = 0; i < reJoin.length; i++) {
        final re = reJoin[i].readTable(_db.routineExercises);
        final ex = reJoin[i].readTable(_db.exercises);
        final weId = _uuid.v4();
        final calcProfile = _profileFromExerciseRow(ex);
        final supersetId = re.supersetGroupId == null
            ? null
            : supersetMap.putIfAbsent(re.supersetGroupId!, _uuid.v4);

        final resolvedRest = isAutoRest
            ? TrainingCalculators.recommendRestSeconds(
                exerciseName: ex.name,
                equipment: EquipmentType.fromDb(ex.equipment),
                exerciseType: ExerciseType.fromDb(ex.exerciseType),
                primaryMuscleSlug: slugByMuscleId[ex.primaryMuscleId],
              )
            : (re.restSeconds > 0 ? re.restSeconds : defaultRest);

        await _db
            .into(_db.workoutExercises)
            .insert(
              WorkoutExercisesCompanion.insert(
                id: weId,
                workoutId: workoutId,
                exerciseId: ex.id,
                exerciseNameSnapshot: ex.name,
                exerciseTypeSnapshot: ex.exerciseType,
                equipmentSnapshot: ex.equipment,
                primaryMuscleIdSnapshot: ex.primaryMuscleId,
                sortOrder: i,
                supersetGroupId: Value(supersetId),
                supersetOrder: Value(re.supersetOrder),
                restSeconds: Value(resolvedRest),
                notes: Value(re.notes),
                resistanceModeSnapshot: Value(calcProfile.resistanceMode.dbValue),
                bodyweightFactorBpsSnapshot: Value(
                  calcProfile.bodyweightFactor != null
                      ? (calcProfile.bodyweightFactor! * 10000).round()
                      : ex.bodyweightFactorBps,
                ),
                resistanceRatioBpsSnapshot: Value(
                  calcProfile.resistanceRatio != null
                      ? (calcProfile.resistanceRatio! * 10000).round()
                      : ex.resistanceRatioBps,
                ),
                machineBaseWeightGramsSnapshot: Value(
                  calcProfile.machineBaseWeightGrams ?? ex.machineBaseWeightGrams,
                ),
                isUnilateralSnapshot: Value(calcProfile.isUnilateral),
              ),
            );

        final rSets =
            await (_db.select(_db.routineSets)
                  ..where((t) => t.routineExerciseId.equals(re.id))
                  ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
                .get();

        final exType = ExerciseType.fromDb(ex.exerciseType);
        final prevPerf = await _fetchPreviousPerformanceForExercise(
          exerciseId: ex.id,
          equipment: ex.equipment,
          beforeTimestampMs: now + 1000,
          currentWorkoutId: workoutId,
        );
        final lastPrevReps = prevPerf.isEmpty
            ? null
            : prevPerf.entries
                .where((e) => e.value.reps != null && e.value.reps! > 0)
                .map((e) => e.value.reps)
                .lastOrNull;
        final lastPrevDur = prevPerf.isEmpty
            ? null
            : prevPerf.entries
                .where((e) => e.value.durationSeconds != null && e.value.durationSeconds! > 0)
                .map((e) => e.value.durationSeconds)
                .lastOrNull;

        if (rSets.isEmpty) {
          final defaults = TrainingCalculators.buildDefaultSetSpecs(exType);
          for (var j = 0; j < defaults.length; j++) {
            final resolvedWeight = exType.tracksWeight ? prevPerf[j]?.weightGrams : null;
            final resolvedReps = exType.isBodyweight
                ? (prevPerf[j]?.reps ?? lastPrevReps ?? defaults[j].reps)
                : defaults[j].reps;
            final resolvedDur = exType == ExerciseType.duration
                ? (prevPerf[j]?.durationSeconds ?? lastPrevDur ?? defaults[j].durationSeconds)
                : defaults[j].durationSeconds;
            await _db
                .into(_db.workoutSets)
                .insert(
                  WorkoutSetsCompanion.insert(
                    id: _uuid.v4(),
                    workoutExerciseId: weId,
                    sortOrder: j,
                    setType: Value(SetType.normal.dbValue),
                    weightGrams: Value(resolvedWeight),
                    reps: Value(resolvedReps),
                    durationSeconds: Value(resolvedDur),
                  ),
                );
          }
        } else {
          var workingIndex = 0;
          for (var j = 0; j < rSets.length; j++) {
            final rs = rSets[j];
            // [prevPerf] holds working sets only, so warm-ups are not counted.
            final isWarmup = rs.setType == SetType.warmup.dbValue;
            final prev = isWarmup ? null : prevPerf[workingIndex++];
            final suggestedWeight =
                rs.targetWeightGrams ?? (exType.tracksWeight ? prev?.weightGrams : null);
            final suggestedReps = exType.isBodyweight && !isWarmup
                ? (prev?.reps ?? lastPrevReps ?? rs.targetReps ?? rs.minReps)
                : (rs.targetReps ?? rs.minReps);
            final suggestedDur = exType == ExerciseType.duration && !isWarmup
                ? (prev?.durationSeconds ?? lastPrevDur ?? rs.targetDurationSeconds)
                : rs.targetDurationSeconds;
            await _db
                .into(_db.workoutSets)
                .insert(
                  WorkoutSetsCompanion.insert(
                    id: _uuid.v4(),
                    workoutExerciseId: weId,
                    sortOrder: j,
                    setType: Value(rs.setType),
                    weightGrams: Value(suggestedWeight),
                    reps: Value(suggestedReps),
                    durationSeconds: Value(suggestedDur),
                    distanceMm: Value(rs.targetDistanceMm),
                  ),
                );
          }
        }
      }

      await _logEvent(workoutId, 'started_from_routine', {
        'routineId': routineId,
      }, now);
    });

    return getWorkoutDetail(workoutId);
  }

  @override
  Future<WorkoutDetailEntity> startFromPreviousWorkout(String workoutId) async {
    final source = await getWorkoutDetail(workoutId);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final newId = _uuid.v4();
    final supersetMap = <String, String>{};
    final bwSnapshot = await _resolveCurrentBodyweightGrams();

    await _db.transaction(() async {
      await _ensureNoActiveWorkout();
      await _db
          .into(_db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              id: newId,
              routineId: Value(source.workout.routineId),
              name: source.workout.name,
              startedAtMs: now,
              notes: Value(source.workout.notes),
              status: Value(WorkoutStatus.inProgress.dbValue),
              bodyweightGramsSnapshot: Value(bwSnapshot),
              lastEntryAtMs: Value(now),
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );

      for (var i = 0; i < source.exercises.length; i++) {
        final ex = source.exercises[i];
        final weId = _uuid.v4();
        final supersetId = ex.supersetGroupId == null
            ? null
            : supersetMap.putIfAbsent(ex.supersetGroupId!, _uuid.v4);

        await _db
            .into(_db.workoutExercises)
            .insert(
              WorkoutExercisesCompanion.insert(
                id: weId,
                workoutId: newId,
                exerciseId: ex.exerciseId,
                exerciseNameSnapshot: ex.exerciseName,
                exerciseTypeSnapshot: ex.exerciseType.dbValue,
                equipmentSnapshot: ex.equipment.dbValue,
                primaryMuscleIdSnapshot: ex.primaryMuscleId,
                sortOrder: i,
                supersetGroupId: Value(supersetId),
                supersetOrder: Value(ex.supersetOrder),
                restSeconds: Value(ex.restSeconds),
                notes: Value(ex.notes),
                resistanceModeSnapshot: Value(ex.resistanceModeSnapshot?.dbValue),
                bodyweightFactorBpsSnapshot: Value(ex.bodyweightFactorBpsSnapshot),
                resistanceRatioBpsSnapshot: Value(ex.resistanceRatioBpsSnapshot),
                machineBaseWeightGramsSnapshot: Value(
                  ex.machineBaseWeightGramsSnapshot,
                ),
                isUnilateralSnapshot: Value(ex.isUnilateralSnapshot),
                loadInputMode: Value(ex.loadInputMode.dbValue),
              ),
            );

        for (var j = 0; j < ex.sets.length; j++) {
          final s = ex.sets[j];
          await _db
              .into(_db.workoutSets)
              .insert(
                WorkoutSetsCompanion.insert(
                  id: _uuid.v4(),
                  workoutExerciseId: weId,
                  sortOrder: j,
                  setType: Value(s.setType.dbValue),
                  weightGrams: Value(s.weightGrams),
                  reps: Value(s.reps),
                  durationSeconds: Value(s.durationSeconds),
                  distanceMm: Value(s.distanceMm),
                  assistanceGrams: Value(s.assistanceGrams),
                  manualEffectiveLoadGrams: Value(s.manualEffectiveLoadGrams),
                ),
              );
        }
      }

      await _copyPhases(source, newId, now);

      await _logEvent(newId, 'started_from_previous', {
        'sourceWorkoutId': workoutId,
      }, now);
    });

    return getWorkoutDetail(newId);
  }

  @override
  Future<void> updateWorkoutMeta({
    required String workoutId,
    String? name,
    String? notes,
    int? startedAtMs,
    int? durationSeconds,
  }) async {
    final existing = await (_db.select(
      _db.workouts,
    )..where((t) => t.id.equals(workoutId))).getSingleOrNull();
    if (existing == null) return;

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(
      _db.workouts,
    )..where((t) => t.id.equals(workoutId))).write(
      WorkoutsCompanion(
        name: name != null && name.trim().isNotEmpty
            ? Value(name.trim())
            : const Value.absent(),
        notes: notes != null ? Value(notes) : const Value.absent(),
        startedAtMs: startedAtMs != null
            ? Value(startedAtMs)
            : const Value.absent(),
        durationSeconds: durationSeconds != null
            ? Value(durationSeconds.clamp(0, 864000))
            : const Value.absent(),
        updatedAtMs: Value(now),
      ),
    );
  }

  @override
  Future<void> setPhaseMinutes(String workoutId, WorkoutPhase phase, int minutes) => _db.transaction(() async {
    final before = (await getWorkoutDetail(workoutId)).phase(phase);
    final entry = WorkoutPhaseActivityEntity.ofMinutes(phase, minutes, workoutId: workoutId, before: before);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.delete(_db.workoutPhaseActivities)
          ..where((t) => t.workoutId.equals(workoutId) & t.phase.equals(phase.dbValue)))
        .go();
    if (entry != null) await _writePhaseActivity(entry, sortOrder: 0, now: now);
    await _afterPhaseChange(workoutId, now);
  });

  /// Adds a named activity, as earlier versions logged them and their phones still send them.
  @visibleForTesting
  Future<void> savePhaseActivity(WorkoutPhaseActivityEntity activity) => _db.transaction(() async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final others = (await getWorkoutDetail(activity.workoutId)).phase(activity.phase);
    final same = others.indexWhere((a) => a.id == activity.id);
    await _writePhaseActivity(activity, sortOrder: same < 0 ? others.length : others[same].sortOrder, now: now);
    await _afterPhaseChange(activity.workoutId, now);
  });

  Future<void> _writePhaseActivity(
    WorkoutPhaseActivityEntity a, {
    required int sortOrder,
    required int now,
    int? createdAtMs,
  }) => _db.into(_db.workoutPhaseActivities).insertOnConflictUpdate(
    WorkoutPhaseActivitiesCompanion.insert(
      id: a.id.isEmpty ? _uuid.v4() : a.id,
      workoutId: a.workoutId,
      phase: a.phase.dbValue,
      name: a.name.trim(),
      durationSeconds: Value(a.durationSeconds?.clamp(0, 86400)),
      distanceMm: Value(a.distanceMeters == null ? null : a.distanceMeters! * 1000),
      notes: Value(a.notes.trim()),
      sortOrder: Value(sortOrder),
      createdAtMs: createdAtMs ?? now,
      updatedAtMs: now,
    ),
  );

  Future<void> _copyPhases(WorkoutDetailEntity source, String newWorkoutId, int now) async {
    for (final a in source.phaseActivities) {
      await _writePhaseActivity(a.copyWith(id: '', workoutId: newWorkoutId), sortOrder: a.sortOrder, now: now);
    }
    if (source.phaseActivities.isNotEmpty) await _writePhaseMinutes(newWorkoutId);
  }

  /// Summaries and statistics read whole minutes per phase from the workout itself.
  Future<void> _writePhaseMinutes(String workoutId) => _db.customUpdate(
    '''
    UPDATE workouts SET
      warmup_minutes = (SELECT (COALESCE(SUM(duration_seconds), 0) + 59) / 60 FROM workout_phase_activities WHERE workout_id = ?1 AND phase = 'warmup'),
      cooldown_minutes = (SELECT (COALESCE(SUM(duration_seconds), 0) + 59) / 60 FROM workout_phase_activities WHERE workout_id = ?1 AND phase = 'cooldown')
    WHERE id = ?1;
    ''',
    variables: [Variable.withString(workoutId)],
    updates: {_db.workouts},
  );

  Future<void> _afterPhaseChange(String workoutId, int now) async {
    await _writePhaseMinutes(workoutId);
    await _changed(workoutId, now);
    await _enqueueIfCompleted(workoutId, now);
  }

  Future<void> _enqueueIfCompleted(String workoutId, int now) async {
    final detail = await getWorkoutDetail(workoutId);
    if (detail.workout.status != WorkoutStatus.completed) return;
    await SyncOutboxWriter(_db).enqueueUpsert(
      entityType: 'workout',
      entityId: workoutId,
      payload: SyncOutboxWriter.serializeWorkoutDetail(detail),
      recordUpdatedAtMs: now,
    );
  }

  @override
  Future<void> togglePauseWorkout(String workoutId) async {
    final row = await (_db.select(
      _db.workouts,
    )..where((t) => t.id.equals(workoutId))).getSingleOrNull();
    if (row == null) return;

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    if (row.pausedAtMs == null) {
      await (_db.update(
        _db.workouts,
      )..where((t) => t.id.equals(workoutId))).write(
        WorkoutsCompanion(pausedAtMs: Value(now), updatedAtMs: Value(now)),
      );
    } else {
      // However long the pause was, none of it is training time.
      final delta = now > row.pausedAtMs! ? now - row.pausedAtMs! : 0;
      await _db.transaction(() async {
        await (_db.update(_db.workouts)..where((t) => t.id.equals(workoutId))).write(
          WorkoutsCompanion(
            pausedAtMs: const Value(null),
            accumulatedPausedMs: Value(row.accumulatedPausedMs + delta),
            updatedAtMs: Value(now),
          ),
        );
        await _logEvent(workoutId, 'resumed', {'pausedAtMs': row.pausedAtMs}, now);
      });
    }
  }

  @override
  Future<void> setRestTimer({
    required String workoutId,
    required int? startedAtMs,
    int? targetAtMs,
    required int? durationSeconds,
    required int? remainingSeconds,
    required bool isPaused,
    String? exerciseId,
  }) async {
    await (_db.update(
      _db.workouts,
    )..where((t) => t.id.equals(workoutId))).write(
      WorkoutsCompanion(
        activeTimerStartedAtMs: Value(startedAtMs),
        activeTimerTargetAtMs: Value(targetAtMs),
        activeTimerDurationSeconds: Value(durationSeconds),
        activeTimerRemainingSeconds: Value(remainingSeconds),
        activeTimerPaused: Value(isPaused),
        activeTimerExerciseId: Value(exerciseId),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  /// The rest a newly added exercise starts with, from the user's rest settings.
  Future<int> _defaultRestSecondsFor(Exercise ex) async {
    final settingsRow =
        await (_db.select(_db.userSettings)
              ..where((t) => t.id.equals(AppDatabase.defaultSettingsId)))
            .getSingleOrNull();
    if ((settingsRow?.restTimerMode ?? 'auto') != 'auto') {
      return settingsRow!.defaultRestSeconds;
    }
    final mg = await (_db.select(
      _db.muscleGroups,
    )..where((t) => t.id.equals(ex.primaryMuscleId))).getSingleOrNull();
    return TrainingCalculators.recommendRestSeconds(
      exerciseName: ex.name,
      equipment: EquipmentType.fromDb(ex.equipment),
      exerciseType: ExerciseType.fromDb(ex.exerciseType),
      primaryMuscleSlug: mg?.slug,
    );
  }

  @override
  Future<WorkoutExerciseEntity> addExerciseToWorkout({
    required String workoutId,
    required String exerciseId,
  }) async {
    final ex = await (_db.select(
      _db.exercises,
    )..where((t) => t.id.equals(exerciseId))).getSingleOrNull();
    if (ex == null) {
      throw NotFoundFailure('Exercise not found: $exerciseId');
    }

    final resolvedRest = await _defaultRestSecondsFor(ex);

    final existingExercises = await (_db.select(
      _db.workoutExercises,
    )..where((t) => t.workoutId.equals(workoutId))).get();
    final nextSort = existingExercises.isEmpty
        ? 0
        : existingExercises
                  .map((e) => e.sortOrder)
                  .reduce((a, b) => a > b ? a : b) +
              1;

    final weId = _uuid.v4();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final calcProfile = _profileFromExerciseRow(ex);
    final exType = ExerciseType.fromDb(ex.exerciseType);
    final defaultSpecs = TrainingCalculators.buildDefaultSetSpecs(exType);
    final prevPerf = await _fetchPreviousPerformanceForExercise(
      exerciseId: ex.id,
      equipment: ex.equipment,
      beforeTimestampMs: now + 1000,
      currentWorkoutId: workoutId,
    );
    final lastPrevReps = prevPerf.isEmpty
        ? null
        : prevPerf.entries
            .where((e) => e.value.reps != null && e.value.reps! > 0)
            .map((e) => e.value.reps)
            .lastOrNull;
    final lastPrevDur = prevPerf.isEmpty
        ? null
        : prevPerf.entries
            .where((e) => e.value.durationSeconds != null && e.value.durationSeconds! > 0)
            .map((e) => e.value.durationSeconds)
            .lastOrNull;

    await _db.transaction(() async {
      await _db
          .into(_db.workoutExercises)
          .insert(
            WorkoutExercisesCompanion.insert(
              id: weId,
              workoutId: workoutId,
              exerciseId: ex.id,
              exerciseNameSnapshot: ex.name,
              exerciseTypeSnapshot: ex.exerciseType,
              equipmentSnapshot: ex.equipment,
              primaryMuscleIdSnapshot: ex.primaryMuscleId,
              sortOrder: nextSort,
              restSeconds: Value(resolvedRest),
              resistanceModeSnapshot: Value(calcProfile.resistanceMode.dbValue),
              bodyweightFactorBpsSnapshot: Value(
                calcProfile.bodyweightFactor != null
                    ? (calcProfile.bodyweightFactor! * 10000).round()
                    : ex.bodyweightFactorBps,
              ),
              resistanceRatioBpsSnapshot: Value(
                calcProfile.resistanceRatio != null
                    ? (calcProfile.resistanceRatio! * 10000).round()
                    : ex.resistanceRatioBps,
              ),
              machineBaseWeightGramsSnapshot: Value(
                calcProfile.machineBaseWeightGrams ?? ex.machineBaseWeightGrams,
              ),
              isUnilateralSnapshot: Value(calcProfile.isUnilateral),
            ),
          );
      for (var j = 0; j < defaultSpecs.length; j++) {
        final resolvedWeight = exType.tracksWeight ? prevPerf[j]?.weightGrams : null;
        final resolvedReps = exType.isBodyweight
            ? (prevPerf[j]?.reps ?? lastPrevReps ?? defaultSpecs[j].reps)
            : defaultSpecs[j].reps;
        final resolvedDur = exType == ExerciseType.duration
            ? (prevPerf[j]?.durationSeconds ?? lastPrevDur ?? defaultSpecs[j].durationSeconds)
            : defaultSpecs[j].durationSeconds;
        await _db
            .into(_db.workoutSets)
            .insert(
              WorkoutSetsCompanion.insert(
                id: _uuid.v4(),
                workoutExerciseId: weId,
                sortOrder: j,
                setType: Value(SetType.normal.dbValue),
                weightGrams: Value(resolvedWeight),
                reps: Value(resolvedReps),
                durationSeconds: Value(resolvedDur),
              ),
            );
      }
      await _changed(workoutId, now);
    });

    final detail = await getWorkoutDetail(workoutId);
    return detail.exercises.firstWhere((e) => e.id == weId);
  }

  @override
  Future<void> replaceWorkoutExercise({
    required String workoutExerciseId,
    required String newExerciseId,
  }) async {
    final ex = await (_db.select(
      _db.exercises,
    )..where((t) => t.id.equals(newExerciseId))).getSingleOrNull();
    if (ex == null) {
      throw NotFoundFailure('Exercise not found: $newExerciseId');
    }
    final calcProfile = _profileFromExerciseRow(ex);
    final existingWe = await (_db.select(_db.workoutExercises)
          ..where((t) => t.id.equals(workoutExerciseId)))
        .getSingleOrNull();
    if (existingWe == null) return;
    final sets = await (_db.select(
      _db.workoutSets,
    )..where((t) => t.workoutExerciseId.equals(workoutExerciseId))).get();
    if (sets.any((set) => set.isCompleted)) {
      // What was lifted belongs to the exercise it was done with. The new one comes after it.
      final added = await addExerciseToWorkout(workoutId: existingWe.workoutId, exerciseId: newExerciseId);
      final order = await (_db.select(_db.workoutExercises)
            ..where((t) => t.workoutId.equals(existingWe.workoutId))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();
      final ids = [for (final e in order) if (e.id != added.id) e.id];
      ids.insert(ids.indexOf(workoutExerciseId) + 1, added.id);
      await reorderWorkoutExercises(existingWe.workoutId, ids);
      for (final set in sets) {
        if (!set.isCompleted) await deleteSet(set.id);
      }
      return;
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final newType = ExerciseType.fromDb(ex.exerciseType);
    final restSeconds = await _defaultRestSecondsFor(ex);
    final prevPerf = await _fetchPreviousPerformanceForExercise(
      exerciseId: ex.id,
      equipment: ex.equipment,
      beforeTimestampMs: now + 1000,
      currentWorkoutId: existingWe.workoutId,
    );

    await _db.transaction(() async {
      await (_db.update(
        _db.workoutExercises,
      )..where((t) => t.id.equals(workoutExerciseId))).write(
        WorkoutExercisesCompanion(
          exerciseId: Value(ex.id),
          exerciseNameSnapshot: Value(ex.name),
          exerciseTypeSnapshot: Value(ex.exerciseType),
          equipmentSnapshot: Value(ex.equipment),
          primaryMuscleIdSnapshot: Value(ex.primaryMuscleId),
          restSeconds: Value(restSeconds),
          resistanceModeSnapshot: Value(calcProfile.resistanceMode.dbValue),
          bodyweightFactorBpsSnapshot: Value(
            calcProfile.bodyweightFactor != null
                ? (calcProfile.bodyweightFactor! * 10000).round()
                : ex.bodyweightFactorBps,
          ),
          resistanceRatioBpsSnapshot: Value(
            calcProfile.resistanceRatio != null
                ? (calcProfile.resistanceRatio! * 10000).round()
                : ex.resistanceRatioBps,
          ),
          machineBaseWeightGramsSnapshot: Value(
            calcProfile.machineBaseWeightGrams ?? ex.machineBaseWeightGrams,
          ),
          isUnilateralSnapshot: Value(calcProfile.isUnilateral),
        ),
      );
      // The old exercise's load says nothing about the new one, so the sets still
      // to do start from the new exercise's own history. Ticked sets are kept.
      final currentSets = await (_db.select(_db.workoutSets)
            ..where((t) => t.workoutExerciseId.equals(workoutExerciseId))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();
      final specs = TrainingCalculators.buildDefaultSetSpecs(newType);
      var workingIndex = 0;
      for (final cs in currentSets) {
        final isWarmup = cs.setType == SetType.warmup.dbValue;
        final index = isWarmup ? 0 : workingIndex++;
        if (cs.isCompleted) continue;
        final prev = isWarmup ? null : prevPerf[index];
        final spec = specs.isEmpty
            ? null
            : specs[index < specs.length ? index : specs.length - 1];
        await (_db.update(_db.workoutSets)..where((t) => t.id.equals(cs.id)))
            .write(
              WorkoutSetsCompanion(
                weightGrams: Value(
                  newType.tracksWeight ? prev?.weightGrams : null,
                ),
                reps: Value(
                  newType.tracksReps
                      ? ((newType.isBodyweight ? prev?.reps : null) ??
                            cs.reps ??
                            spec?.reps)
                      : null,
                ),
                durationSeconds: Value(
                  newType.tracksDuration
                      ? ((newType == ExerciseType.duration
                                ? prev?.durationSeconds
                                : null) ??
                            cs.durationSeconds ??
                            spec?.durationSeconds)
                      : null,
                ),
                distanceMm: Value(newType.tracksDistance ? cs.distanceMm : null),
                assistanceGrams: const Value(null),
                manualEffectiveLoadGrams: const Value(null),
              ),
            );
      }
      await _changed(existingWe.workoutId, now);
    });
  }

  @override
  Future<void> updateWorkoutExerciseLoadInputMode(
    String workoutExerciseId,
    LoadInputMode loadInputMode,
  ) async {
    await (_db.update(_db.workoutExercises)
          ..where((t) => t.id.equals(workoutExerciseId)))
        .write(WorkoutExercisesCompanion(
          loadInputMode: Value(loadInputMode.dbValue),
        ));
  }

  @override
  Future<void> updateWorkoutBodyweightSnapshot(
    String workoutId,
    int? bodyweightGrams,
  ) async {
    if (bodyweightGrams != null && bodyweightGrams < 0) {
      throw const ValidationFailure('Bodyweight cannot be negative.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(_db.workouts)..where((t) => t.id.equals(workoutId)))
        .write(
          WorkoutsCompanion(
            bodyweightGramsSnapshot: Value(bodyweightGrams),
            updatedAtMs: Value(now),
          ),
        );
  }

  @override
  Future<void> removeWorkoutExercise(String workoutExerciseId) async {
    final row = await (_db.select(
      _db.workoutExercises,
    )..where((t) => t.id.equals(workoutExerciseId))).getSingleOrNull();
    if (row == null) return;

    await _db.transaction(() async {
      await (_db.delete(
        _db.workoutExercises,
      )..where((t) => t.id.equals(workoutExerciseId))).go();

      if (row.supersetGroupId != null) {
        await _dissolveSupersetIfAlone(row.workoutId, row.supersetGroupId!);
      }
    });
  }

  @override
  Future<void> updateWorkoutExerciseNotes(
    String workoutExerciseId,
    String notes,
  ) async {
    await (_db.update(_db.workoutExercises)
          ..where((t) => t.id.equals(workoutExerciseId)))
        .write(WorkoutExercisesCompanion(notes: Value(notes)));
  }

  @override
  Future<void> updateWorkoutExerciseRest(
    String workoutExerciseId,
    int restSeconds,
  ) async {
    await (_db.update(
      _db.workoutExercises,
    )..where((t) => t.id.equals(workoutExerciseId))).write(
      WorkoutExercisesCompanion(restSeconds: Value(restSeconds.clamp(0, 600))),
    );
  }

  @override
  Future<void> setWorkoutExerciseSuperset({
    required List<String> workoutExerciseIds,
    required String? supersetGroupId,
  }) async {
    await _db.transaction(() async {
      final affected = await (_db.select(
        _db.workoutExercises,
      )..where((t) => t.id.isIn(workoutExerciseIds))).get();

      final group = workoutExerciseIds.length < 2 ? null : supersetGroupId;
      for (var i = 0; i < workoutExerciseIds.length; i++) {
        await (_db.update(
          _db.workoutExercises,
        )..where((t) => t.id.equals(workoutExerciseIds[i]))).write(
          WorkoutExercisesCompanion(
            supersetGroupId: Value(group),
            supersetOrder: Value(group == null ? null : i),
          ),
        );
      }

      final leftGroups = {
        for (final e in affected)
          if (e.supersetGroupId != null && e.supersetGroupId != group)
            (e.workoutId, e.supersetGroupId!),
      };
      for (final (workoutId, oldGroup) in leftGroups) {
        await _dissolveSupersetIfAlone(workoutId, oldGroup);
      }
    });
  }

  /// A superset needs two exercises: frees the one left behind, if any.
  Future<void> _dissolveSupersetIfAlone(String workoutId, String groupId) async {
    final peers =
        await (_db.select(_db.workoutExercises)..where(
              (t) =>
                  t.workoutId.equals(workoutId) &
                  t.supersetGroupId.equals(groupId),
            ))
            .get();
    if (peers.length >= 2) return;
    for (final peer in peers) {
      await (_db.update(
        _db.workoutExercises,
      )..where((t) => t.id.equals(peer.id))).write(
        const WorkoutExercisesCompanion(
          supersetGroupId: Value(null),
          supersetOrder: Value(null),
        ),
      );
    }
  }

  @override
  Future<void> reorderWorkoutExercises(
    String workoutId,
    List<String> orderedWorkoutExerciseIds,
  ) async {
    await _db.transaction(() async {
      for (var i = 0; i < orderedWorkoutExerciseIds.length; i++) {
        await (_db.update(_db.workoutExercises)..where(
              (t) =>
                  t.id.equals(orderedWorkoutExerciseIds[i]) &
                  t.workoutId.equals(workoutId),
            ))
            .write(WorkoutExercisesCompanion(sortOrder: Value(i)));
      }
      await (_db.update(
        _db.workouts,
      )..where((t) => t.id.equals(workoutId))).write(
        WorkoutsCompanion(
          updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
        ),
      );
    });
  }

  @override
  Future<WorkoutSetEntity> addSet(String workoutExerciseId) async {
    final existingSets =
        await (_db.select(_db.workoutSets)
              ..where((t) => t.workoutExerciseId.equals(workoutExerciseId))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

    final last = existingSets.isNotEmpty ? existingSets.last : null;
    final nextSort = last == null ? 0 : last.sortOrder + 1;
    final nextWeightGrams = last?.weightGrams;
    final newId = _uuid.v4();

    await _insertSet(
      WorkoutSetsCompanion.insert(
        id: newId,
        workoutExerciseId: workoutExerciseId,
        sortOrder: nextSort,
        setType: Value(SetType.normal.dbValue),
        weightGrams: Value(nextWeightGrams),
        reps: Value(last?.reps),
        durationSeconds: Value(last?.durationSeconds),
        distanceMm: Value(last?.distanceMm),
        assistanceGrams: Value(last?.assistanceGrams),
        manualEffectiveLoadGrams: Value(last?.manualEffectiveLoadGrams),
      ),
    );

    return WorkoutSetEntity(
      id: newId,
      workoutExerciseId: workoutExerciseId,
      sortOrder: nextSort,
      setType: SetType.normal,
      weightGrams: nextWeightGrams,
      reps: last?.reps,
      durationSeconds: last?.durationSeconds,
      distanceMm: last?.distanceMm,
      assistanceGrams: last?.assistanceGrams,
      manualEffectiveLoadGrams: last?.manualEffectiveLoadGrams,
    );
  }

  Future<void> _insertSet(WorkoutSetsCompanion set) => _db.transaction(() async {
    await _db.into(_db.workoutSets).insert(set);
    await _logged(set.workoutExerciseId.value, DateTime.now().toUtc().millisecondsSinceEpoch);
  });

  @override
  Future<WorkoutSetEntity> duplicateSet(String workoutSetId) async {
    final src = await (_db.select(
      _db.workoutSets,
    )..where((t) => t.id.equals(workoutSetId))).getSingleOrNull();
    if (src == null) {
      throw NotFoundFailure('Set not found: $workoutSetId');
    }

    final existingSets = await (_db.select(
      _db.workoutSets,
    )..where((t) => t.workoutExerciseId.equals(src.workoutExerciseId))).get();
    final nextSort = existingSets.isEmpty
        ? 0
        : existingSets.map((s) => s.sortOrder).reduce((a, b) => a > b ? a : b) +
              1;
    final newId = _uuid.v4();

    await _insertSet(
      WorkoutSetsCompanion.insert(
        id: newId,
        workoutExerciseId: src.workoutExerciseId,
        sortOrder: nextSort,
        setType: Value(src.setType),
        weightGrams: Value(src.weightGrams),
        reps: Value(src.reps),
        durationSeconds: Value(src.durationSeconds),
        distanceMm: Value(src.distanceMm),
        isCompleted: const Value(false),
        notes: Value(src.notes),
        assistanceGrams: Value(src.assistanceGrams),
        manualEffectiveLoadGrams: Value(src.manualEffectiveLoadGrams),
      ),
    );

    return WorkoutSetEntity(
      id: newId,
      workoutExerciseId: src.workoutExerciseId,
      sortOrder: nextSort,
      setType: SetType.fromDb(src.setType),
      weightGrams: src.weightGrams,
      reps: src.reps,
      durationSeconds: src.durationSeconds,
      distanceMm: src.distanceMm,
      isCompleted: false,
      notes: src.notes,
      assistanceGrams: src.assistanceGrams,
      manualEffectiveLoadGrams: src.manualEffectiveLoadGrams,
    );
  }

  @override
  Future<void> deleteSet(String workoutSetId) async {
    final src = await (_db.select(
      _db.workoutSets,
    )..where((t) => t.id.equals(workoutSetId))).getSingleOrNull();
    if (src == null) return;

    final we = await (_db.select(
      _db.workoutExercises,
    )..where((t) => t.id.equals(src.workoutExerciseId))).getSingleOrNull();
    final parentWorkout = we == null
        ? null
        : await (_db.select(
            _db.workouts,
          )..where((t) => t.id.equals(we.workoutId))).getSingleOrNull();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    await _db.transaction(() async {
      await (_db.delete(
        _db.workoutSets,
      )..where((t) => t.id.equals(workoutSetId))).go();
      final remaining =
          await (_db.select(_db.workoutSets)
                ..where(
                  (t) => t.workoutExerciseId.equals(src.workoutExerciseId),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();
      for (var i = 0; i < remaining.length; i++) {
        await (_db.update(_db.workoutSets)
              ..where((t) => t.id.equals(remaining[i].id)))
            .write(WorkoutSetsCompanion(sortOrder: Value(i)));
      }
      if (we != null) {
        await (_db.update(_db.workouts)..where((t) => t.id.equals(we.workoutId)))
            .write(WorkoutsCompanion(updatedAtMs: Value(now)));
      }
      if (parentWorkout != null &&
          parentWorkout.status == WorkoutStatus.completed.dbValue) {
        await _prRepository.recalculateAllRecords();
      }
    });

    await SyncOutboxWriter(_db).enqueueDelete(
      entityType: 'workout_set',
      entityId: workoutSetId,
      payload: {
        'id': workoutSetId,
        if (we != null) 'workoutId': we.workoutId,
        'workoutExerciseId': src.workoutExerciseId,
      },
      recordUpdatedAtMs: now,
    );
    if (parentWorkout != null &&
        parentWorkout.status == WorkoutStatus.completed.dbValue) {
      final updated = await getWorkoutDetail(parentWorkout.id);
      await SyncOutboxWriter(_db).enqueueUpsert(
        entityType: 'workout',
        entityId: parentWorkout.id,
        payload: SyncOutboxWriter.serializeWorkoutDetail(updated),
        recordUpdatedAtMs: now,
      );
    }
  }

  @override
  Future<void> reorderSets(
    String workoutExerciseId,
    List<String> orderedSetIds,
  ) async {
    await _db.transaction(() async {
      for (var i = 0; i < orderedSetIds.length; i++) {
        await (_db.update(_db.workoutSets)..where(
              (t) =>
                  t.id.equals(orderedSetIds[i]) &
                  t.workoutExerciseId.equals(workoutExerciseId),
            ))
            .write(WorkoutSetsCompanion(sortOrder: Value(i)));
      }
    });
  }

  void _assertValidSetInputs(WorkoutSetEntity set) {
    if (set.weightGrams != null && set.weightGrams! < 0) {
      throw const ValidationFailure('Weight cannot be negative.');
    }
    if (set.assistanceGrams != null && set.assistanceGrams! < 0) {
      throw const ValidationFailure('Assistance cannot be negative.');
    }
    if (set.manualEffectiveLoadGrams != null &&
        set.manualEffectiveLoadGrams! < 0) {
      throw const ValidationFailure('Effective load override cannot be negative.');
    }
    if (set.reps != null && set.reps! < 0) {
      throw const ValidationFailure('Reps cannot be negative.');
    }
    if (set.durationSeconds != null && set.durationSeconds! < 0) {
      throw const ValidationFailure('Duration cannot be negative.');
    }
    if (set.distanceMm != null && set.distanceMm! < 0) {
      throw const ValidationFailure('Distance cannot be negative.');
    }
  }

  @override
  Future<void> updateSet(WorkoutSetEntity set) async {
    _assertValidSetInputs(set);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final completedAt = set.isCompleted ? (set.completedAtMs ?? now) : null;
    await _db.transaction(() async {
      await (_db.update(_db.workoutSets)..where((t) => t.id.equals(set.id))).write(
        WorkoutSetsCompanion(
          sortOrder: Value(set.sortOrder),
          setType: Value(set.setType.dbValue),
          weightGrams: Value(set.weightGrams),
          reps: Value(set.reps),
          durationSeconds: Value(set.durationSeconds),
          distanceMm: Value(set.distanceMm),
          isCompleted: Value(set.isCompleted),
          completedAtMs: Value(completedAt),
          notes: Value(set.notes),
          assistanceGrams: Value(set.assistanceGrams),
          manualEffectiveLoadGrams: Value(set.manualEffectiveLoadGrams),
        ),
      );
      await _logged(set.workoutExerciseId, now);
    });
  }

  @override
  Future<void> updateSetAndCascadeWeight({
    required WorkoutSetEntity editedSet,
    required int? weightGrams,
    int stepGrams = 0,
  }) async {
    await _db.transaction(() async {
      await updateSet(editedSet.copyWith(weightGrams: () => weightGrams));
      if (weightGrams == null || weightGrams <= 0) return;

      final siblingSets =
          await (_db.select(_db.workoutSets)
                ..where(
                  (t) =>
                      t.workoutExerciseId.equals(editedSet.workoutExerciseId),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();
      final editedIdx = siblingSets.indexWhere((s) => s.id == editedSet.id);
      if (editedIdx < 0) return;

      for (var i = editedIdx + 1; i < siblingSets.length; i++) {
        final target = siblingSets[i];
        if (target.isCompleted) continue;
        final nextWeight = weightGrams + ((i - editedIdx) * stepGrams);
        await (_db.update(_db.workoutSets)
              ..where((t) => t.id.equals(target.id)))
            .write(WorkoutSetsCompanion(weightGrams: Value(nextWeight)));
      }
    });
  }

  @override
  Future<WorkoutSummaryResult> finishWorkout(String workoutId) async {
    return _db.transaction(() async {
      final row = await (_db.select(
        _db.workouts,
      )..where((t) => t.id.equals(workoutId))).getSingleOrNull();
      if (row == null) {
        throw NotFoundFailure('Workout not found: $workoutId');
      }
      // Finishing again would move the end time and re-stamp the record.
      if (row.status == WorkoutStatus.completed.dbValue) {
        return getWorkoutSummary(workoutId);
      }

      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      var effectiveDuration = row.durationSeconds;
      if (effectiveDuration <= 0) {
        final effectiveEnd = row.pausedAtMs ?? now;
        final elapsedMs =
            effectiveEnd - row.startedAtMs - row.accumulatedPausedMs;
        effectiveDuration = elapsedMs <= 0 ? 1 : (elapsedMs ~/ 1000);
      }

      return _complete(row, now: now, endedAtMs: now, durationSeconds: effectiveDuration);
    });
  }

  /// Closes a workout: the one place where it becomes a finished one. Inside a transaction.
  Future<WorkoutSummaryResult> _complete(
    Workout row, {
    required int now,
    required int endedAtMs,
    required int durationSeconds,
    bool automatically = false,
  }) async {
    final bwSnapshot = await _db.resolveEffectiveWorkoutBodyweight(
      snapshotGrams: row.bodyweightGramsSnapshot,
      startedAtMs: row.startedAtMs,
    );
    await (_db.update(_db.workouts)..where((t) => t.id.equals(row.id))).write(
      WorkoutsCompanion(
        status: Value(WorkoutStatus.completed.dbValue),
        endedAtMs: Value(endedAtMs),
        // Only a workout under way needs it.
        lastEntryAtMs: const Value(null),
        pausedAtMs: const Value(null),
        durationSeconds: Value(durationSeconds),
        bodyweightGramsSnapshot: Value(bwSnapshot),
        activeTimerStartedAtMs: const Value(null),
        activeTimerTargetAtMs: const Value(null),
        activeTimerDurationSeconds: const Value(null),
        activeTimerRemainingSeconds: const Value(null),
        activeTimerPaused: const Value(false),
        activeTimerExerciseId: const Value(null),
        updatedAtMs: Value(now),
      ),
    );

    final records = await _prRepository.evaluateAndPersistForWorkout(row.id);
    await _logEvent(row.id, 'completed', {
      'durationSeconds': durationSeconds,
      'newPrCount': records.length,
      if (automatically) 'automatically': true,
    }, now);

    final detail = await getWorkoutDetail(row.id);
    await SyncOutboxWriter(_db).enqueueUpsert(
      entityType: 'workout',
      entityId: row.id,
      payload: SyncOutboxWriter.serializeWorkoutDetail(detail),
      recordUpdatedAtMs: detail.workout.updatedAtMs,
    );
    return _buildWorkoutSummary(detail: detail, records: records, effectiveDuration: durationSeconds);
  }

  @override
  Future<WorkoutSummaryResult> getWorkoutSummary(String workoutId) async {
    final detail = await getWorkoutDetail(workoutId);
    final effectiveDuration = detail.workout.durationSeconds > 0
        ? detail.workout.durationSeconds
        : detail.workout.computeElapsedSeconds(
            detail.workout.endedAtMs ??
                DateTime.now().toUtc().millisecondsSinceEpoch,
          );
    return _buildWorkoutSummary(
      detail: detail,
      records: detail.personalRecords,
      effectiveDuration: effectiveDuration,
    );
  }

  Future<WorkoutSummaryResult> _buildWorkoutSummary({
    required WorkoutDetailEntity detail,
    required List<PersonalRecordEntity> records,
    required int effectiveDuration,
  }) async {
    final workoutId = detail.workout.id;
    final refStartedMs = detail.workout.startedAtMs;
    final priorWorkouts =
        await (_db.select(_db.workouts)
              ..where(
                (t) =>
                    t.status.equals(WorkoutStatus.completed.dbValue) &
                    t.id.isNotIn([workoutId]) &
                    t.startedAtMs.isSmallerOrEqualValue(refStartedMs),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.startedAtMs)]))
            .get();

    final priorIds = priorWorkouts.map((w) => w.id).toList();
    final priorVolByWorkoutId = await _computeExternalVolumesForWorkouts(
      priorWorkouts,
    );

    final totalSessions = priorIds.length + 1;
    final prevVol = priorIds.isNotEmpty
        ? (priorVolByWorkoutId[priorIds.first] ?? 0)
        : null;
    final bestPriorVol = priorIds.isEmpty
        ? null
        : priorIds
              .map((id) => priorVolByWorkoutId[id] ?? 0)
              .reduce((a, b) => a > b ? a : b);

    // Compare against last completed session of the same routine strictly before this session.
    RoutineSessionComparison? routineComparison;
    final prevRoutineExVol = <String, int>{};
    final prevRoutineExBestWeight = <String, int>{};
    final routineId = detail.workout.routineId;
    if (routineId != null) {
      final prevSameRoutineRows =
          await (_db.select(_db.workouts)
                ..where(
                  (t) =>
                      t.status.equals(WorkoutStatus.completed.dbValue) &
                      t.id.isNotIn([workoutId]) &
                      t.routineId.equals(routineId) &
                      t.startedAtMs.isSmallerOrEqualValue(refStartedMs),
                )
                ..orderBy([(t) => OrderingTerm.desc(t.startedAtMs)])
                ..limit(1))
              .get();
      if (prevSameRoutineRows.isNotEmpty) {
        final prevRoutineWorkout = await getWorkoutDetail(
          prevSameRoutineRows.first.id,
        );
        final prevCalcSummary = prevRoutineWorkout.calculateSummary(
          excludeWarmupsFromWorking: true,
        );
        var prevRoutineSets = 0;
        var prevRoutineReps = 0;
        for (final ex in prevRoutineWorkout.exercises) {
        final exSummary = prevCalcSummary.exerciseSummaries[ex.id];
        final compSets = ex.sets.where((s) => s.isCompleted).toList();
        prevRoutineSets += compSets.length;
        prevRoutineReps += exSummary?.totalReps ?? 0;
        final exVol = exSummary?.combinedDisplayVolumeGramReps ?? 0;
          final profile = ex.calculationProfile;
          final pairMult =
              (ex.loadInputMode == LoadInputMode.perHand &&
                      profile.supportsPerHandPairInput &&
                      !profile.isUnilateral)
                  ? 2
                  : 1;
          var exBestW = 0;
          for (final s in compSets) {
            final effW = (s.weightGrams ?? 0) * pairMult;
            if (effW > exBestW) {
              exBestW = effW;
            }
          }
          prevRoutineExVol[ex.exerciseId] =
              (prevRoutineExVol[ex.exerciseId] ?? 0) + exVol;
          if (exBestW > (prevRoutineExBestWeight[ex.exerciseId] ?? 0)) {
            prevRoutineExBestWeight[ex.exerciseId] = exBestW;
          }
        }
        routineComparison = RoutineSessionComparison(
          previousWorkoutId: prevRoutineWorkout.workout.id,
          previousWorkoutName: prevRoutineWorkout.workout.name,
          previousStartedAtMs: prevRoutineWorkout.workout.startedAtMs,
          previousDurationSeconds: prevRoutineWorkout.workout.durationSeconds,
          previousCompletedSets: prevRoutineSets,
          previousTotalReps: prevRoutineReps,
          previousTotalVolumeGramReps: prevRoutineWorkout.totalVolumeGramReps,
        );
      }
    }

    final exerciseIds = detail.exercises
        .map((e) => e.exerciseId)
        .toSet()
        .toList();
    final primarySlugByEx = <String, String>{};
    final primaryNameByEx = <String, String>{};
    final secondarySlugsByEx = <String, List<String>>{};
    if (exerciseIds.isNotEmpty) {
      final placeholders = List.filled(exerciseIds.length, '?').join(', ');
      final mgRows = await _db.customSelect('''
        SELECT em.exercise_id, em.role, mg.slug, mg.name
        FROM exercise_muscles em
        INNER JOIN muscle_groups mg ON mg.id = em.muscle_group_id
        WHERE em.exercise_id IN ($placeholders);
        ''', variables: exerciseIds.map(Variable.withString).toList()).get();
      for (final r in mgRows) {
        final exId = r.read<String>('exercise_id');
        final role = r.read<String>('role');
        final slug = r.read<String>('slug');
        final name = r.read<String>('name');
        if (role == 'primary') {
          primarySlugByEx[exId] = slug;
          primaryNameByEx[exId] = name;
        } else if (role == 'secondary') {
          secondarySlugsByEx.putIfAbsent(exId, () => []).add(slug);
        }
      }
    }

    final calcSummary = detail.calculateSummary(excludeWarmupsFromWorking: true);
    var totalReps = 0;
    final summaryExercises = <ExerciseSummaryLine>[];
    for (final ex in detail.exercises) {
      final exCalc = calcSummary.exerciseSummaries[ex.id];
      final compSets = ex.sets.where((s) => s.isCompleted).toList();
      var exReps = 0;
      var exVol = 0;
      int? bestWeight;
      int? bestSetReps;
      var bestScore = -1;
      for (final s in compSets) {
        exReps += s.reps ?? 0;
        totalReps += s.reps ?? 0;
        if (ex.exerciseType == ExerciseType.weightedReps) {
          final score = s.weightGrams ?? 0;
          if (score > bestScore ||
              (score == bestScore && (s.reps ?? 0) > (bestSetReps ?? 0))) {
            bestScore = score;
            bestWeight = s.weightGrams;
            bestSetReps = s.reps;
          }
        } else if ((s.reps ?? 0) > (bestSetReps ?? -1)) {
          bestSetReps = s.reps;
          if ((s.weightGrams ?? 0) > (bestWeight ?? 0)) {
            bestWeight = s.weightGrams;
          }
        }
      }
      exVol = exCalc?.combinedDisplayVolumeGramReps ?? 0;
      final primSlug =
          primarySlugByEx[ex.exerciseId] ?? ex.primaryMuscleSlug ?? '';
      final primName = primaryNameByEx[ex.exerciseId] ?? '';
      final secSlugs = secondarySlugsByEx[ex.exerciseId] ?? const <String>[];
      summaryExercises.add(
        ExerciseSummaryLine(
          exerciseId: ex.exerciseId,
          exerciseName: ex.exerciseName,
          exerciseType: ex.exerciseType,
          completedSets: compSets.length,
          totalReps: exReps,
          totalVolumeGramReps: exVol,
          primaryMuscleSlug: primSlug,
          primaryMuscleName: primName,
          secondaryMuscleSlugs: List.unmodifiable(secSlugs),
          equipment: ex.equipment,
          bestWeightGrams: bestWeight,
          bestSetReps: bestSetReps,
          previousVolumeGramReps: prevRoutineExVol[ex.exerciseId],
          previousBestWeightGrams: prevRoutineExBestWeight[ex.exerciseId],
          resistanceMode:
              exCalc?.profile.resistanceMode ??
              ResistanceCalculationMode.externalWeight,
          externalWorkingVolumeGramReps: exCalc?.externalVolumeGramReps ?? 0,
          estimatedEffectiveVolumeGramReps:
              exCalc?.estimatedEffectiveVolumeGramReps ?? 0,
          bodyweightVolumeGramReps: exCalc?.bodyweightVolumeGramReps ?? 0,
          isometricDurationSeconds: exCalc?.isometricDurationSeconds ?? 0,
          totalDurationSeconds: exCalc?.totalDurationSeconds ?? 0,
          bestDurationSeconds: (exCalc?.bestDurationSeconds ?? 0) > 0
              ? exCalc!.bestDurationSeconds
              : null,
          workingSets: exCalc?.workingSetCount ?? 0,
          peakEffectiveLoadGrams: exCalc?.peakEstimatedEffectiveLoadGrams,
          isUnilateral: exCalc?.profile.isUnilateral ?? false,
          hasUnresolvedBodyweight: exCalc?.hasUnresolvedBodyweight ?? false,
          requiresConfiguration: exCalc?.requiresConfiguration ?? false,
        ),
      );
    }

    // Read together with everything that was done before, because how hard a set was depends on
    // what someone could lift at that time.
    final own = exerciseIds.isEmpty
        ? null
        : (await AnalyticsService(_db).loadTrainingSessions(exerciseIds: exerciseIds.toSet()))
              .where((s) => s.id == workoutId)
              .firstOrNull;

    return WorkoutSummaryResult(
      workout: detail.workout,
      completedSetCount: detail.completedSetCount,
      totalVolumeGramReps: detail.totalVolumeGramReps,
      durationSeconds: effectiveDuration,
      newRecords: records,
      sourceRoutineId: detail.workout.routineId,
      totalSessionsCompleted: totalSessions,
      previousSessionVolumeGramReps: prevVol,
      bestPriorVolumeGramReps: bestPriorVol,
      totalReps: totalReps,
      exerciseCount: detail.exercises.length,
      exercises: summaryExercises,
      previousSameRoutine: routineComparison,
      anatomyProfile: own == null ? WorkoutAnatomyProfile.empty : muscleActivation([own]),
      externalWorkingVolumeGramReps: calcSummary.externalVolumeGramReps,
      estimatedEffectiveVolumeGramReps:
          calcSummary.estimatedEffectiveVolumeGramReps,
      bodyweightVolumeGramReps: calcSummary.bodyweightVolumeGramReps,
      isometricDurationSeconds: calcSummary.isometricDurationSeconds,
      isometricSetCount: calcSummary.isometricSetCount,
      totalDurationVolumeSeconds: calcSummary.totalDurationVolumeSeconds,
      durationExerciseSetCount: calcSummary.durationExerciseSetCount,
      hasUnresolvedBodyweight: calcSummary.hasUnresolvedBodyweight,
      exercisesWithConfigurationHints:
          calcSummary.exercisesWithConfigurationHints,
      muscleStimulation: calcSummary.muscleStimulation,
    );
  }

  @override
  Future<void> discardWorkout(String workoutId) async {
    await _db.transaction(() async {
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      await (_db.update(
        _db.workouts,
      )..where((t) => t.id.equals(workoutId))).write(
        WorkoutsCompanion(
          status: Value(WorkoutStatus.discarded.dbValue),
          endedAtMs: Value(now),
          activeTimerStartedAtMs: const Value(null),
          activeTimerTargetAtMs: const Value(null),
          activeTimerDurationSeconds: const Value(null),
          activeTimerRemainingSeconds: const Value(null),
          activeTimerPaused: const Value(false),
          activeTimerExerciseId: const Value(null),
          updatedAtMs: Value(now),
        ),
      );
      await _logEvent(workoutId, 'discarded', const {}, now);
    });
  }

  @override
  Future<void> updateRoutineFromWorkout({
    required String routineId,
    required String workoutId,
  }) async {
    final detail = await getWorkoutDetail(workoutId);
    final routine = await (_db.select(
      _db.routines,
    )..where((t) => t.id.equals(routineId))).getSingleOrNull();
    if (routine == null) {
      throw NotFoundFailure('Routine not found: $routineId');
    }

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final supersetMap = <String, String>{};

    await _db.transaction(() async {
      // Rep ranges, weight steps and rests of single sets are only in the routine.
      final oldExercises = await (_db.select(
        _db.routineExercises,
      )..where((t) => t.routineId.equals(routineId))..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();
      final oldSets = await (_db.select(
        _db.routineSets,
      )..where((t) => t.routineExerciseId.isIn([for (final e in oldExercises) e.id]))..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();

      await (_db.delete(
        _db.routineExercises,
      )..where((t) => t.routineId.equals(routineId))).go();

      for (var i = 0; i < detail.exercises.length; i++) {
        final ex = detail.exercises[i];
        final reId = _uuid.v4();
        final oldIndex = oldExercises.indexWhere((e) => e.exerciseId == ex.exerciseId);
        final old = oldIndex < 0 ? null : oldExercises.removeAt(oldIndex);
        final oldOfType = <String, List<RoutineSet>>{};
        for (final set in oldSets) {
          if (set.routineExerciseId == old?.id) oldOfType.putIfAbsent(set.setType, () => []).add(set);
        }
        final supersetId = ex.supersetGroupId == null
            ? null
            : supersetMap.putIfAbsent(ex.supersetGroupId!, _uuid.v4);

        await _db
            .into(_db.routineExercises)
            .insert(
              RoutineExercisesCompanion.insert(
                id: reId,
                routineId: routineId,
                exerciseId: ex.exerciseId,
                sortOrder: i,
                supersetGroupId: Value(supersetId),
                supersetOrder: Value(ex.supersetOrder),
                restSeconds: Value(ex.restSeconds),
                notes: Value(ex.notes),
                targetIncrementGrams: Value(old?.targetIncrementGrams),
              ),
            );

        for (var j = 0; j < ex.sets.length; j++) {
          final s = ex.sets[j];
          final ofType = oldOfType[s.setType.dbValue];
          // A set more than before is like the last one.
          final before = ofType == null ? null : (ofType.length > 1 ? ofType.removeAt(0) : ofType.first);
          final reps = s.reps;
          final isInRange =
              reps != null &&
              before?.minReps != null &&
              before?.maxReps != null &&
              reps >= before!.minReps! &&
              reps <= before.maxReps!;
          await _db
              .into(_db.routineSets)
              .insert(
                RoutineSetsCompanion.insert(
                  id: _uuid.v4(),
                  routineExerciseId: reId,
                  sortOrder: j,
                  setType: Value(s.setType.dbValue),
                  targetWeightGrams: Value(s.weightGrams),
                  targetReps: Value(s.reps),
                  minReps: Value(isInRange ? before.minReps : null),
                  maxReps: Value(isInRange ? before.maxReps : null),
                  restSeconds: Value(before?.restSeconds),
                  targetDurationSeconds: Value(s.durationSeconds),
                  targetDistanceMm: Value(s.distanceMm),
                ),
              );
        }
      }

      await (_db.update(_db.routines)..where((t) => t.id.equals(routineId)))
          .write(RoutinesCompanion(updatedAtMs: Value(now)));
    });
  }

  @override
  Future<RoutineEntity> createRoutineFromWorkout({
    required String workoutId,
    String? name,
    String? folderId,
    String notes = '',
  }) async {
    final detail = await getWorkoutDetail(workoutId);
    final rawName =
        (name != null && name.trim().isNotEmpty) ? name.trim() : detail.workout.name.trim();
    final routineName = rawName.isEmpty ? 'Saved Routine' : rawName;
    final cleanNotes =
        notes.trim().isNotEmpty ? notes.trim() : detail.workout.notes.trim();

    final existing = await _db.select(_db.routines).get();
    final nextOrder = existing.isEmpty
        ? 0
        : existing.map((r) => r.sortOrder).reduce((a, b) => a > b ? a : b) + 1;

    final routineId = _uuid.v4();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final supersetMap = <String, String>{};
    var totalSetsCount = 0;

    await _db.transaction(() async {
      await _db.into(_db.routines).insert(
        RoutinesCompanion.insert(
          id: routineId,
          folderId: Value(folderId),
          name: routineName,
          notes: Value(cleanNotes),
          sortOrder: nextOrder,
          createdAtMs: now,
          updatedAtMs: now,
        ),
      );

      for (var i = 0; i < detail.exercises.length; i++) {
        final ex = detail.exercises[i];
        final reId = _uuid.v4();
        final supersetId = ex.supersetGroupId == null
            ? null
            : supersetMap.putIfAbsent(ex.supersetGroupId!, _uuid.v4);

        await _db.into(_db.routineExercises).insert(
          RoutineExercisesCompanion.insert(
            id: reId,
            routineId: routineId,
            exerciseId: ex.exerciseId,
            sortOrder: i,
            supersetGroupId: Value(supersetId),
            supersetOrder: Value(ex.supersetOrder),
            restSeconds: Value(ex.restSeconds),
            notes: Value(ex.notes),
          ),
        );

        if (ex.sets.isNotEmpty) {
          for (var j = 0; j < ex.sets.length; j++) {
            final s = ex.sets[j];
            totalSetsCount++;
            await _db.into(_db.routineSets).insert(
              RoutineSetsCompanion.insert(
                id: _uuid.v4(),
                routineExerciseId: reId,
                sortOrder: j,
                setType: Value(s.setType.dbValue),
                targetWeightGrams: Value(s.weightGrams),
                targetReps: Value(s.reps),
                targetDurationSeconds: Value(s.durationSeconds),
                targetDistanceMm: Value(s.distanceMm),
              ),
            );
          }
        } else {
          final defaults = TrainingCalculators.buildDefaultSetSpecs(
            ex.exerciseType,
          );
          for (var j = 0; j < defaults.length; j++) {
            final spec = defaults[j];
            totalSetsCount++;
            await _db.into(_db.routineSets).insert(
              RoutineSetsCompanion.insert(
                id: _uuid.v4(),
                routineExerciseId: reId,
                sortOrder: j,
                targetReps: Value(spec.reps),
                targetDurationSeconds: Value(spec.durationSeconds),
              ),
            );
          }
        }
      }
    });

    return RoutineEntity(
      id: routineId,
      folderId: folderId,
      name: routineName,
      notes: cleanNotes,
      sortOrder: nextOrder,
      createdAtMs: now,
      updatedAtMs: now,
      exerciseCount: detail.exercises.length,
      setCount: totalSetsCount,
    );
  }

  @override
  Stream<List<WorkoutEntity>> watchCompletedWorkouts(
    WorkoutHistoryFilter filter,
  ) {
    final conditions = <String>["w.status = 'completed'"];
    final vars = <Variable>[];

    if (filter.query.trim().isNotEmpty) {
      conditions.add('LOWER(w.name) LIKE ?');
      vars.add(Variable.withString('%${filter.query.trim().toLowerCase()}%'));
    }
    if (filter.routineId != null) {
      conditions.add('w.routine_id = ?');
      vars.add(Variable.withString(filter.routineId!));
    }
    if (filter.startDateMs != null) {
      conditions.add('w.started_at_ms >= ?');
      vars.add(Variable.withInt(filter.startDateMs!));
    }
    if (filter.endDateMs != null) {
      conditions.add('w.started_at_ms <= ?');
      vars.add(Variable.withInt(filter.endDateMs!));
    }
    if (filter.exerciseId != null) {
      conditions.add(
        'EXISTS (SELECT 1 FROM workout_exercises we WHERE we.workout_id = w.id AND we.exercise_id = ?)',
      );
      vars.add(Variable.withString(filter.exerciseId!));
    }
    if (filter.muscleGroupId != null) {
      conditions.add(
        'EXISTS (SELECT 1 FROM workout_exercises we WHERE we.workout_id = w.id AND we.primary_muscle_id_snapshot = ?)',
      );
      vars.add(Variable.withString(filter.muscleGroupId!));
    }

    final sql =
        '''
      SELECT w.*
      FROM workouts w
      WHERE ${conditions.join(' AND ')}
      ORDER BY w.started_at_ms DESC;
    ''';

    return _db
        .customSelect(
          sql,
          variables: vars,
          readsFrom: {_db.workouts, _db.workoutExercises},
        )
        .watch()
        // The live workout writes to these tables all the time. Without this, each
        // ticked set makes the history load all sets of all workouts again.
        .distinct(_sameRows)
        .map((rows) => rows.map(_mapWorkoutSqlRow).toList());
  }

  static bool _sameRows(List<QueryRow> a, List<QueryRow> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!mapEquals(a[i].data, b[i].data)) return false;
    }
    return true;
  }

  @override
  Future<WorkoutDetailEntity> getWorkoutDetail(String workoutId) async {
    final row = await (_db.select(
      _db.workouts,
    )..where((t) => t.id.equals(workoutId))).getSingleOrNull();
    if (row == null) {
      throw NotFoundFailure('Workout not found: $workoutId');
    }

    final settingsRow =
        await (_db.select(_db.userSettings)
              ..where((t) => t.id.equals(AppDatabase.defaultSettingsId)))
            .getSingleOrNull();
    final prevMode = PreviousValueMode.fromDb(
      settingsRow?.previousValueMode ?? PreviousValueMode.allRoutines.dbValue,
    );

    final weRows =
        await (_db.select(_db.workoutExercises)
              ..where((t) => t.workoutId.equals(workoutId))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

    final muscleSlugs = <String, String>{};
    final mgRows = await _db.select(_db.muscleGroups).get();
    for (final mg in mgRows) {
      muscleSlugs[mg.id] = mg.slug;
    }

    final exIdsForDetail = weRows.map((e) => e.exerciseId).toSet().toList();
    final secIdsByEx = <String, List<String>>{};
    final stabIdsByEx = <String, List<String>>{};
    if (exIdsForDetail.isNotEmpty) {
      final exMetaRows = await (_db.select(_db.exercises)
            ..where((t) => t.id.isIn(exIdsForDetail)))
          .get();
      for (final emRow in exMetaRows) {
        if (emRow.stabilizerMuscleIdsJson.isNotEmpty) {
          try {
            final parsed = jsonDecode(emRow.stabilizerMuscleIdsJson);
            if (parsed is List) {
              stabIdsByEx[emRow.id] = parsed.whereType<String>().toList();
            }
          } catch (_) {}
        }
      }
      final linkRows = await (_db.select(_db.exerciseMuscles)
            ..where((t) => t.exerciseId.isIn(exIdsForDetail)))
          .get();
      for (final lr in linkRows) {
        if (lr.role == 'secondary') {
          secIdsByEx.putIfAbsent(lr.exerciseId, () => []).add(lr.muscleGroupId);
        } else if (lr.role == 'stabilizer') {
          final list = stabIdsByEx.putIfAbsent(lr.exerciseId, () => []);
          if (!list.contains(lr.muscleGroupId)) list.add(lr.muscleGroupId);
        }
      }
    }

    final weIds = weRows.map((e) => e.id).toList();
    final setRows = weIds.isEmpty
        ? <WorkoutSet>[]
        : await (_db.select(_db.workoutSets)
                ..where((t) => t.workoutExerciseId.isIn(weIds))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();

    final setsByWe = <String, List<WorkoutSet>>{};
    for (final s in setRows) {
      setsByWe.putIfAbsent(s.workoutExerciseId, () => []).add(s);
    }

    final bodyweights = _BodyweightResolver(_db);
    final isActive = row.status == WorkoutStatus.inProgress.dbValue;
    final previousByExercise = <String, _PreviousExerciseSnapshot>{};
    if (isActive && exIdsForDetail.isNotEmpty) {
      final sameRoutineId = prevMode == PreviousValueMode.currentRoutine
          ? row.routineId
          : null;
      previousByExercise.addAll(
        await _fetchPreviousSnapshots(
          exerciseIds: exIdsForDetail,
          beforeTimestampMs: row.startedAtMs,
          currentWorkoutId: row.id,
          bodyweights: bodyweights,
          routineId: sameRoutineId,
        ),
      );
      final missing = [
        for (final id in exIdsForDetail)
          if (!previousByExercise.containsKey(id)) id,
      ];
      if (sameRoutineId != null && missing.isNotEmpty) {
        previousByExercise.addAll(
          await _fetchPreviousSnapshots(
            exerciseIds: missing,
            beforeTimestampMs: row.startedAtMs,
            currentWorkoutId: row.id,
            bodyweights: bodyweights,
          ),
        );
      }
    }
    final exercises = <WorkoutExerciseEntity>[];

    for (final we in weRows) {
      final rawSets = setsByWe[we.id] ?? const [];
      final prevSnap =
          previousByExercise[we.exerciseId] ??
          const _PreviousExerciseSnapshot();

      // Warm-ups are compared with warm-ups and working sets with working sets,
      // so adding or skipping a warm-up does not shift the whole column.
      var warmupIndex = 0;
      var workingIndex = 0;
      final mappedSets = rawSets.map((s) {
        final PreviousSetData? prev;
        if (s.setType == SetType.warmup.dbValue) {
          prev = prevSnap.warmupSets.elementAtOrNull(warmupIndex++);
        } else {
          prev =
              prevSnap.workingSets.elementAtOrNull(workingIndex++) ??
              prevSnap.workingSets.lastOrNull;
        }
        return s.toEntity(previous: prev);
      }).toList();

      exercises.add(
        WorkoutExerciseEntity(
          id: we.id,
          workoutId: we.workoutId,
          exerciseId: we.exerciseId,
          exerciseName: we.exerciseNameSnapshot,
          exerciseType: ExerciseType.fromDb(we.exerciseTypeSnapshot),
          equipment: EquipmentType.fromDb(we.equipmentSnapshot),
          primaryMuscleId: we.primaryMuscleIdSnapshot,
          primaryMuscleSlug: muscleSlugs[we.primaryMuscleIdSnapshot],
          sortOrder: we.sortOrder,
          supersetGroupId: we.supersetGroupId,
          supersetOrder: we.supersetOrder,
          restSeconds: we.restSeconds,
          notes: we.notes,
          sets: mappedSets,
          previousCompletedSetCount: prevSnap.completedSetCount,
          previousSessionVolumeGramReps: prevSnap.totalVolumeGramReps,
          previousBestWeightGrams: prevSnap.bestWeightGrams,
          resistanceModeSnapshot: ResistanceCalculationMode.fromDbOrNull(
            we.resistanceModeSnapshot,
          ),
          bodyweightFactorBpsSnapshot: we.bodyweightFactorBpsSnapshot,
          resistanceRatioBpsSnapshot: we.resistanceRatioBpsSnapshot,
          machineBaseWeightGramsSnapshot: we.machineBaseWeightGramsSnapshot,
          isUnilateralSnapshot: we.isUnilateralSnapshot,
          loadInputMode: LoadInputMode.fromDb(we.loadInputMode),
          secondaryMuscleIds: secIdsByEx[we.exerciseId] ?? const [],
          stabilizerMuscleIds: stabIdsByEx[we.exerciseId] ?? const [],
        ),
      );
    }

    final prRows = await (_db.select(
      _db.personalRecords,
    )..where((t) => t.workoutId.equals(workoutId))).get();
    final nameByExercise = {
      for (final we in weRows) we.exerciseId: we.exerciseNameSnapshot,
    };
    final prs = prRows
        .map(
          (p) => PersonalRecordEntity(
            id: p.id,
            exerciseId: p.exerciseId,
            workoutId: p.workoutId,
            workoutSetId: p.workoutSetId,
            recordType: PersonalRecordType.fromDb(p.recordType),
            valuePrimary: p.valuePrimary,
            valueSecondary: p.valueSecondary,
            achievedAtMs: p.achievedAtMs,
            createdAtMs: p.createdAtMs,
            exerciseName: nameByExercise[p.exerciseId],
          ),
        )
        .toList();

    final tagRows = await (_db.select(
      _db.workoutTagLinks,
    )..where((t) => t.workoutId.equals(workoutId))).get();

    final phaseRows = await (_db.select(_db.workoutPhaseActivities)
          ..where((t) => t.workoutId.equals(workoutId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder), (t) => OrderingTerm.asc(t.id)]))
        .get();

    final mappedWorkout = _mapWorkoutRow(row);
    final resolvedBw = await bodyweights.resolve(
      snapshotGrams: mappedWorkout.bodyweightGramsSnapshot,
      startedAtMs: mappedWorkout.startedAtMs,
    );

    return WorkoutDetailEntity(
      workout: resolvedBw == mappedWorkout.bodyweightGramsSnapshot
          ? mappedWorkout
          : mappedWorkout.copyWith(bodyweightGramsSnapshot: () => resolvedBw),
      exercises: exercises,
      personalRecords: prs,
      tagIds: tagRows.map((t) => t.tagId).toList(),
      phaseActivities: [
        for (final a in phaseRows)
          WorkoutPhaseActivityEntity(
            id: a.id,
            workoutId: a.workoutId,
            phase: WorkoutPhase.fromDb(a.phase),
            name: a.name,
            durationSeconds: a.durationSeconds,
            distanceMeters: a.distanceMm == null ? null : (a.distanceMm! / 1000).round(),
            notes: a.notes,
            sortOrder: a.sortOrder,
          ),
      ],
    );
  }

  /// Fetches per-set previous completed performance (`weightGrams`, `reps`, `durationSeconds`)
  /// from the user's most recent completed workout so weighted lifts auto-fill previous loads and
  /// bodyweight/timed exercises retain their last completed reps/duration automatically.
  Future<Map<int, ({int? weightGrams, int? reps, int? durationSeconds})>>
  _fetchPreviousPerformanceForExercise({
    required String exerciseId,
    required String equipment,
    required int beforeTimestampMs,
    String? currentWorkoutId,
  }) async {
    Future<List<QueryRow>> queryMatch({required bool strictEquipment}) {
      final excludeWorkout =
          currentWorkoutId != null && currentWorkoutId.isNotEmpty
              ? 'AND w.id != ?'
              : '';
      final eqClause = strictEquipment ? 'AND we.equipment_snapshot = ?' : '';
      final vars = <Variable>[
        Variable.withString(exerciseId),
        if (currentWorkoutId != null && currentWorkoutId.isNotEmpty)
          Variable.withString(currentWorkoutId),
        Variable.withInt(beforeTimestampMs),
        if (strictEquipment) Variable.withString(equipment),
      ];
      return _db.customSelect('''
        SELECT we.id AS we_id
        FROM workout_exercises we
        INNER JOIN workouts w ON w.id = we.workout_id
        WHERE we.exercise_id = ?
          $excludeWorkout
          AND w.status = 'completed'
          AND w.started_at_ms <= ?
          $eqClause
          AND EXISTS (
            SELECT 1 FROM workout_sets ws
            WHERE ws.workout_exercise_id = we.id
              AND ws.is_completed = 1
              AND ws.set_type != 'warmup'
          )
        ORDER BY w.started_at_ms DESC, w.updated_at_ms DESC
        LIMIT 1;
        ''', variables: vars).get();
    }

    var matchRows = await queryMatch(strictEquipment: true);
    if (matchRows.isEmpty) {
      matchRows = await queryMatch(strictEquipment: false);
    }
    if (matchRows.isEmpty) return const {};

    final weId = matchRows.first.read<String>('we_id');
    final sets =
        await (_db.select(_db.workoutSets)
              ..where(
                (t) =>
                    t.workoutExerciseId.equals(weId) &
                    t.isCompleted.equals(true) &
                    t.setType.equals(SetType.warmup.dbValue).not(),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

    final result = <int, ({int? weightGrams, int? reps, int? durationSeconds})>{};
    for (var i = 0; i < sets.length; i++) {
      final wg = sets[i].weightGrams;
      final rp = sets[i].reps;
      final dur = sets[i].durationSeconds;
      result[i] = (
        weightGrams: wg != null && wg > 0 ? wg : null,
        reps: rp != null && rp > 0 ? rp : null,
        durationSeconds: dur != null && dur > 0 ? dur : null,
      );
    }
    return result;
  }

  /// For each exercise, its most recent completed session with at least one
  /// ticked set. Exercises without one are absent. The number of queries does not
  /// depend on the number of exercises: this runs on every edit of a live workout.
  Future<Map<String, _PreviousExerciseSnapshot>> _fetchPreviousSnapshots({
    required List<String> exerciseIds,
    required int beforeTimestampMs,
    required String currentWorkoutId,
    required _BodyweightResolver bodyweights,
    String? routineId,
  }) async {
    final placeholders = List.filled(exerciseIds.length, '?').join(', ');
    final routineClause = routineId != null ? 'AND w.routine_id = ?' : '';
    final rows = await _db.customSelect('''
      SELECT * FROM (
        SELECT
          we.*,
          w.started_at_ms,
          w.bodyweight_grams_snapshot,
          ROW_NUMBER() OVER (
            PARTITION BY we.exercise_id
            ORDER BY w.started_at_ms DESC, we.sort_order ASC
          ) AS recency
        FROM workout_exercises we
        INNER JOIN workouts w ON w.id = we.workout_id
        WHERE we.exercise_id IN ($placeholders)
          AND w.id != ?
          AND w.status = 'completed'
          AND w.started_at_ms <= ?
          $routineClause
          AND EXISTS (
            SELECT 1 FROM workout_sets ws
            WHERE ws.workout_exercise_id = we.id AND ws.is_completed = 1
          )
      )
      WHERE recency = 1;
      ''', variables: [
      for (final id in exerciseIds) Variable.withString(id),
      Variable.withString(currentWorkoutId),
      Variable.withInt(beforeTimestampMs),
      if (routineId != null) Variable.withString(routineId),
    ]).get();
    if (rows.isEmpty) return const {};

    final setsByWe = <String, List<WorkoutSetEntity>>{};
    final setRows =
        await (_db.select(_db.workoutSets)
              ..where(
                (t) =>
                    t.workoutExerciseId.isIn([
                      for (final r in rows) r.read<String>('id'),
                    ]) &
                    t.isCompleted.equals(true),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();
    for (final s in setRows) {
      setsByWe.putIfAbsent(s.workoutExerciseId, () => []).add(s.toEntity());
    }

    final result = <String, _PreviousExerciseSnapshot>{};
    for (final row in rows) {
      final factorBps = row.readNullable<int>('bodyweight_factor_bps_snapshot');
      final ratioBps = row.readNullable<int>('resistance_ratio_bps_snapshot');
      final unilateral = row.readNullable<int>('is_unilateral_snapshot');
      final profile = ExerciseCalculationEngine.resolveProfile(
        exerciseId: row.read<String>('exercise_id'),
        exerciseName: row.read<String>('exercise_name_snapshot'),
        equipment: EquipmentType.fromDb(row.read<String>('equipment_snapshot')),
        exerciseType: ExerciseType.fromDb(
          row.read<String>('exercise_type_snapshot'),
        ),
        primaryMuscleId: row.read<String>('primary_muscle_id_snapshot'),
        resistanceModeOverride: ResistanceCalculationMode.fromDbOrNull(
          row.readNullable<String>('resistance_mode_snapshot'),
        ),
        bodyweightFactorOverride: factorBps == null ? null : factorBps / 10000.0,
        resistanceRatioOverride: ratioBps == null ? null : ratioBps / 10000.0,
        machineBaseWeightGramsOverride: row.readNullable<int>(
          'machine_base_weight_grams_snapshot',
        ),
        isUnilateralOverride: unilateral == null ? null : unilateral == 1,
      );
      final loadMode = LoadInputMode.fromDb(row.read<String>('load_input_mode'));
      final pairMult = (loadMode == LoadInputMode.perHand &&
              profile.supportsPerHandPairInput &&
              !profile.isUnilateral)
          ? 2
          : 1;
      final sets = setsByWe[row.read<String>('id')] ?? const [];
      final calc = ExerciseCalculationEngine.calculateWorkoutExercise(
        profile: profile,
        sets: sets,
        bodyweightGrams: await bodyweights.resolve(
          snapshotGrams: row.readNullable<int>('bodyweight_grams_snapshot'),
          startedAtMs: row.read<int>('started_at_ms'),
        ),
        loadInputMode: loadMode,
        excludeWarmupsFromWorking: false,
      );

      PreviousSetData data(WorkoutSetEntity s) => PreviousSetData(
        weightGrams: s.weightGrams,
        reps: s.reps,
        durationSeconds: s.durationSeconds,
        distanceMm: s.distanceMm,
      );
      var bestWeight = 0;
      for (final s in sets) {
        final effective = (s.weightGrams ?? 0) * pairMult;
        if (effective > bestWeight) bestWeight = effective;
      }
      result[row.read<String>('exercise_id')] = _PreviousExerciseSnapshot(
        warmupSets: [
          for (final s in sets)
            if (s.setType == SetType.warmup) data(s),
        ],
        workingSets: [
          for (final s in sets)
            if (s.setType != SetType.warmup) data(s),
        ],
        completedSetCount: sets.length,
        totalVolumeGramReps: calc.combinedDisplayVolumeGramReps,
        bestWeightGrams: bestWeight,
      );
    }
    return result;
  }

  @override
  Future<void> saveEditedCompletedWorkout(WorkoutDetailEntity detail) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
      final resolvedBw = await _db.resolveEffectiveWorkoutBodyweight(
        snapshotGrams: detail.workout.bodyweightGramsSnapshot,
        startedAtMs: detail.workout.startedAtMs,
      );
      await (_db.update(
        _db.workouts,
      )..where((t) => t.id.equals(detail.workout.id))).write(
        WorkoutsCompanion(
          name: Value(
            detail.workout.name.trim().isEmpty
                ? 'Workout'
                : detail.workout.name.trim(),
          ),
          notes: Value(detail.workout.notes),
          startedAtMs: Value(detail.workout.startedAtMs),
          durationSeconds: Value(
            detail.workout.durationSeconds.clamp(1, 864000),
          ),
          bodyweightGramsSnapshot: Value(resolvedBw),
          updatedAtMs: Value(now),
        ),
      );

      await (_db.delete(_db.workoutPhaseActivities)..where((t) => t.workoutId.equals(detail.workout.id))).go();
      for (final phase in WorkoutPhase.values) {
        for (final (i, a) in detail.phase(phase).indexed) {
          await _writePhaseActivity(a.copyWith(workoutId: detail.workout.id), sortOrder: i, now: now);
        }
      }
      await _writePhaseMinutes(detail.workout.id);

      // For sets ticked while editing.
      final completedAt =
          detail.workout.endedAtMs ??
          detail.workout.startedAtMs + detail.workout.durationSeconds * 1000;
      final deletedSetRecords = <({String setId, String workoutExerciseId})>[];
      for (final ex in detail.exercises) {
        await (_db.update(
          _db.workoutExercises,
        )..where((t) => t.id.equals(ex.id))).write(
          WorkoutExercisesCompanion(
            notes: Value(ex.notes),
            restSeconds: Value(ex.restSeconds),
            loadInputMode: Value(ex.loadInputMode.dbValue),
          ),
        );

        final existingSets = await (_db.select(_db.workoutSets)
              ..where((t) => t.workoutExerciseId.equals(ex.id)))
            .get();
        final incomingIds = ex.sets
            .map((s) => s.id)
            .where((id) => id.isNotEmpty)
            .toSet();
        for (final prev in existingSets) {
          if (!incomingIds.contains(prev.id)) {
            deletedSetRecords.add((setId: prev.id, workoutExerciseId: ex.id));
          }
        }

        await (_db.delete(
          _db.workoutSets,
        )..where((t) => t.workoutExerciseId.equals(ex.id))).go();

        for (var j = 0; j < ex.sets.length; j++) {
          final s = ex.sets[j];
          _assertValidSetInputs(s);
          await _db
              .into(_db.workoutSets)
              .insert(
                WorkoutSetsCompanion.insert(
                  id: s.id.isEmpty ? _uuid.v4() : s.id,
                  workoutExerciseId: ex.id,
                  sortOrder: j,
                  setType: Value(s.setType.dbValue),
                  weightGrams: Value(s.weightGrams),
                  reps: Value(s.reps),
                  durationSeconds: Value(s.durationSeconds),
                  distanceMm: Value(s.distanceMm),
                  isCompleted: Value(s.isCompleted),
                  completedAtMs: Value(
                    s.isCompleted ? (s.completedAtMs ?? completedAt) : null,
                  ),
                  notes: Value(s.notes),
                  assistanceGrams: Value(s.assistanceGrams),
                  manualEffectiveLoadGrams: Value(s.manualEffectiveLoadGrams),
                  rpeTenths: Value(s.rpeTenths),
                ),
              );
        }
      }

      await _logEvent(detail.workout.id, 'edited', const {}, now);
      await _prRepository.recalculateAllRecords();
      for (final deleted in deletedSetRecords) {
        await SyncOutboxWriter(_db).enqueueDelete(
          entityType: 'workout_set',
          entityId: deleted.setId,
          payload: {
            'id': deleted.setId,
            'workoutId': detail.workout.id,
            'workoutExerciseId': deleted.workoutExerciseId,
          },
          recordUpdatedAtMs: now,
        );
      }
    });
    final updated = await getWorkoutDetail(detail.workout.id);
    await SyncOutboxWriter(_db).enqueueUpsert(
      entityType: 'workout',
      entityId: detail.workout.id,
      payload: SyncOutboxWriter.serializeWorkoutDetail(updated),
      recordUpdatedAtMs: updated.workout.updatedAtMs,
    );
  }

  @override
  Future<void> deleteCompletedWorkout(String workoutId) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.workouts,
      )..where((t) => t.id.equals(workoutId))).go();
      await _prRepository.recalculateAllRecords();
      await SyncOutboxWriter(_db).enqueueDelete(
        entityType: 'workout',
        entityId: workoutId,
      );
    });
  }

  @override
  Future<WorkoutEntity> duplicateCompletedWorkout(String workoutId) async {
    final source = await getWorkoutDetail(workoutId);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final newId = _uuid.v4();
    final newName = '${source.workout.name} (Copy)';
    final supersetMap = <String, String>{};

    await _db.transaction(() async {
      await _db
          .into(_db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              id: newId,
              routineId: Value(source.workout.routineId),
              name: newName,
              startedAtMs: now,
              endedAtMs: Value(now + source.workout.durationSeconds * 1000),
              durationSeconds: Value(source.workout.durationSeconds),
              status: Value(WorkoutStatus.completed.dbValue),
              notes: Value(source.workout.notes),
              bodyweightGramsSnapshot: Value(
                source.workout.bodyweightGramsSnapshot,
              ),
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );

      for (var i = 0; i < source.exercises.length; i++) {
        final ex = source.exercises[i];
        final weId = _uuid.v4();
        final supersetId = ex.supersetGroupId == null
            ? null
            : supersetMap.putIfAbsent(ex.supersetGroupId!, _uuid.v4);

        await _db
            .into(_db.workoutExercises)
            .insert(
              WorkoutExercisesCompanion.insert(
                id: weId,
                workoutId: newId,
                exerciseId: ex.exerciseId,
                exerciseNameSnapshot: ex.exerciseName,
                exerciseTypeSnapshot: ex.exerciseType.dbValue,
                equipmentSnapshot: ex.equipment.dbValue,
                primaryMuscleIdSnapshot: ex.primaryMuscleId,
                sortOrder: i,
                supersetGroupId: Value(supersetId),
                supersetOrder: Value(ex.supersetOrder),
                restSeconds: Value(ex.restSeconds),
                notes: Value(ex.notes),
                resistanceModeSnapshot: Value(ex.resistanceModeSnapshot?.dbValue),
                bodyweightFactorBpsSnapshot: Value(ex.bodyweightFactorBpsSnapshot),
                resistanceRatioBpsSnapshot: Value(ex.resistanceRatioBpsSnapshot),
                machineBaseWeightGramsSnapshot: Value(
                  ex.machineBaseWeightGramsSnapshot,
                ),
                isUnilateralSnapshot: Value(ex.isUnilateralSnapshot),
                loadInputMode: Value(ex.loadInputMode.dbValue),
              ),
            );

        for (var j = 0; j < ex.sets.length; j++) {
          final s = ex.sets[j];
          await _db
              .into(_db.workoutSets)
              .insert(
                WorkoutSetsCompanion.insert(
                  id: _uuid.v4(),
                  workoutExerciseId: weId,
                  sortOrder: j,
                  setType: Value(s.setType.dbValue),
                  weightGrams: Value(s.weightGrams),
                  reps: Value(s.reps),
                  durationSeconds: Value(s.durationSeconds),
                  distanceMm: Value(s.distanceMm),
                  isCompleted: Value(s.isCompleted),
                  completedAtMs: Value(s.isCompleted ? now : null),
                  notes: Value(s.notes),
                  assistanceGrams: Value(s.assistanceGrams),
                  manualEffectiveLoadGrams: Value(s.manualEffectiveLoadGrams),
                  rpeTenths: Value(s.rpeTenths),
                ),
              );
        }
      }

      await _copyPhases(source, newId, now);

      // Re-evaluates without duplicating existing equal PRs.
      await _prRepository.evaluateAndPersistForWorkout(newId);
    });

    final created = await (_db.select(
      _db.workouts,
    )..where((t) => t.id.equals(newId))).getSingle();
    final createdDetail = await getWorkoutDetail(newId);
    await SyncOutboxWriter(_db).enqueueUpsert(
      entityType: 'workout',
      entityId: newId,
      payload: SyncOutboxWriter.serializeWorkoutDetail(createdDetail),
      recordUpdatedAtMs: created.updatedAtMs,
    );
    return _mapWorkoutRow(created);
  }

  @override
  Future<int> recalculateHistoricalWorkouts() async {
    final backfilled = await _db.backfillHistoricalCalculationData();
    await _prRepository.recalculateAllRecords();
    return backfilled;
  }

  @override
  Future<Map<String, WorkoutHistoryMetrics>> getCompletedWorkoutHistoryMetrics(
    List<String> workoutIds,
  ) async {
    if (workoutIds.isEmpty) return const {};
    final workoutRows = await (_db.select(_db.workouts)
          ..where((t) => t.id.isIn(workoutIds)))
        .get();
    return _computeMetricsForWorkouts(workoutRows);
  }

  Future<Map<String, int>> _computeExternalVolumesForWorkouts(
    List<Workout> workouts,
  ) async {
    final metrics = await _computeMetricsForWorkouts(workouts);
    return {
      for (final e in metrics.entries) e.key: e.value.totalVolumeGramReps,
    };
  }

  Future<Map<String, WorkoutHistoryMetrics>> _computeMetricsForWorkouts(
    List<Workout> workouts,
  ) async {
    if (workouts.isEmpty) return const {};
    final ids = workouts.map((w) => w.id).toList();
    final weRows = await (_db.select(_db.workoutExercises)
          ..where((t) => t.workoutId.isIn(ids))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
    final weByWorkout = <String, List<WorkoutExercise>>{};
    for (final we in weRows) {
      weByWorkout.putIfAbsent(we.workoutId, () => []).add(we);
    }
    final weIds = weRows.map((e) => e.id).toList();
    final setRows = weIds.isEmpty
        ? const <WorkoutSet>[]
        : await (_db.select(_db.workoutSets)
                ..where((t) => t.workoutExerciseId.isIn(weIds))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();
    final setsByWe = <String, List<WorkoutSet>>{};
    for (final s in setRows) {
      setsByWe.putIfAbsent(s.workoutExerciseId, () => []).add(s);
    }

    final exRows = await _db.select(_db.exercises).get();
    final exById = {for (final e in exRows) e.id: e};
    final bwCtx = await _db.loadBodyweightFallbackContext();

    final result = <String, WorkoutHistoryMetrics>{};
    for (final w in workouts) {
      final effectiveBw = AppDatabase.resolveBodyweightForTimestamp(
        snapshotGrams: w.bodyweightGramsSnapshot,
        startedAtMs: w.startedAtMs,
        measurementsAsc: bwCtx.measurementsAsc,
        profileBwGrams: bwCtx.profileBwGrams,
      );
      var vol = 0;
      var completedSets = 0;
      var totalReps = 0;
      var durationExSec = 0;
      var unresolvedBw = false;
      for (final we in weByWorkout[w.id] ?? const <WorkoutExercise>[]) {
        final meta = exById[we.exerciseId];
        final profile = we.calculationProfile(meta);
        final setEntities = [for (final s in setsByWe[we.id] ?? const <WorkoutSet>[]) s.toEntity()];
        final summary = ExerciseCalculationEngine.calculateWorkoutExercise(
          profile: profile,
          sets: setEntities,
          bodyweightGrams: effectiveBw,
          loadInputMode: LoadInputMode.fromDb(we.loadInputMode),
          excludeWarmupsFromWorking: false,
        );
        vol += summary.combinedDisplayVolumeGramReps;
        completedSets += summary.completedSetCount;
        totalReps += summary.totalReps;
        if (profile.isDurationBased) {
          durationExSec += summary.totalDurationSeconds;
        }
        if (summary.hasUnresolvedBodyweight) {
          unresolvedBw = true;
        }
      }
      result[w.id] = WorkoutHistoryMetrics(
        completedSetCount: completedSets,
        totalReps: totalReps,
        totalVolumeGramReps: vol,
        durationExerciseSeconds: durationExSec,
        hasUnresolvedBodyweight: unresolvedBw,
      );
    }
    return result;
  }

  Future<void> _logEvent(
    String workoutId,
    String eventType,
    Map<String, Object?> payload,
    int occurredAtMs,
  ) async {
    await _db
        .into(_db.workoutEvents)
        .insert(
          WorkoutEventsCompanion.insert(
            id: _uuid.v4(),
            workoutId: workoutId,
            eventType: eventType,
            payloadJson: Value(jsonEncode(payload)),
            occurredAtMs: occurredAtMs,
          ),
        );
  }

  WorkoutEntity _mapWorkoutRow(Workout row) {
    return WorkoutEntity(
      id: row.id,
      routineId: row.routineId,
      name: row.name,
      startedAtMs: row.startedAtMs,
      endedAtMs: row.endedAtMs,
      pausedAtMs: row.pausedAtMs,
      accumulatedPausedMs: row.accumulatedPausedMs,
      durationSeconds: row.durationSeconds,
      warmupMinutes: row.warmupMinutes,
      cooldownMinutes: row.cooldownMinutes,
      status: WorkoutStatus.fromDb(row.status),
      notes: row.notes,
      activeTimerStartedAtMs: row.activeTimerStartedAtMs,
      activeTimerTargetAtMs: row.activeTimerTargetAtMs,
      activeTimerDurationSeconds: row.activeTimerDurationSeconds,
      activeTimerRemainingSeconds: row.activeTimerRemainingSeconds,
      activeTimerPaused: row.activeTimerPaused,
      activeTimerExerciseId: row.activeTimerExerciseId,
      bodyweightGramsSnapshot: row.bodyweightGramsSnapshot,
      lastEntryAtMs: row.lastEntryAtMs,
      createdAtMs: row.createdAtMs,
      updatedAtMs: row.updatedAtMs,
    );
  }

  WorkoutEntity _mapWorkoutSqlRow(QueryRow r) {
    return WorkoutEntity(
      id: r.read<String>('id'),
      routineId: r.readNullable<String>('routine_id'),
      name: r.read<String>('name'),
      startedAtMs: r.read<int>('started_at_ms'),
      endedAtMs: r.readNullable<int>('ended_at_ms'),
      pausedAtMs: r.readNullable<int>('paused_at_ms'),
      accumulatedPausedMs: r.read<int>('accumulated_paused_ms'),
      durationSeconds: r.read<int>('duration_seconds'),
      warmupMinutes: r.data.containsKey('warmup_minutes')
          ? (r.readNullable<int>('warmup_minutes') ?? 0)
          : 0,
      cooldownMinutes: r.data.containsKey('cooldown_minutes')
          ? (r.readNullable<int>('cooldown_minutes') ?? 0)
          : 0,
      status: WorkoutStatus.fromDb(r.read<String>('status')),
      notes: r.read<String>('notes'),
      activeTimerStartedAtMs: r.readNullable<int>('active_timer_started_at_ms'),
      activeTimerTargetAtMs: r.readNullable<int>('active_timer_target_at_ms'),
      activeTimerDurationSeconds: r.readNullable<int>(
        'active_timer_duration_seconds',
      ),
      activeTimerRemainingSeconds: r.readNullable<int>(
        'active_timer_remaining_seconds',
      ),
      activeTimerPaused: r.read<int>('active_timer_paused') == 1,
      activeTimerExerciseId: r.readNullable<String>('active_timer_exercise_id'),
      bodyweightGramsSnapshot: r.readNullable<int>('bodyweight_grams_snapshot'),
      createdAtMs: r.read<int>('created_at_ms'),
      updatedAtMs: r.read<int>('updated_at_ms'),
    );
  }
}

class _PreviousExerciseSnapshot {
  const _PreviousExerciseSnapshot({
    this.warmupSets = const [],
    this.workingSets = const [],
    this.completedSetCount = 0,
    this.totalVolumeGramReps = 0,
    this.bestWeightGrams = 0,
  });

  final List<PreviousSetData> warmupSets;
  final List<PreviousSetData> workingSets;
  final int completedSetCount;
  final int totalVolumeGramReps;
  final int bestWeightGrams;
}

/// Resolves bodyweights for several workouts, reading the fallback data
/// (measurements and profile) at most once, and only if a snapshot is missing.
class _BodyweightResolver {
  _BodyweightResolver(this._db);

  final AppDatabase _db;
  ({List<BodyMeasurement> measurementsAsc, int? profileBwGrams})? _fallback;

  Future<int?> resolve({
    required int? snapshotGrams,
    required int startedAtMs,
  }) async {
    if (snapshotGrams != null && snapshotGrams > 0) return snapshotGrams;
    final fallback = _fallback ??= await _db.loadBodyweightFallbackContext();
    return AppDatabase.resolveBodyweightForTimestamp(
      snapshotGrams: snapshotGrams,
      startedAtMs: startedAtMs,
      measurementsAsc: fallback.measurementsAsc,
      profileBwGrams: fallback.profileBwGrams,
    );
  }
}
