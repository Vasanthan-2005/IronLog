import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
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

  Future<void> _ensureNoActiveWorkout() async {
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

  @override
  Future<WorkoutDetailEntity> startEmptyWorkout({
    String name = 'Workout',
  }) async {
    await _ensureNoActiveWorkout();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final id = _uuid.v4();
    final title = name.trim().isEmpty ? 'Workout' : name.trim();

    await _db.transaction(() async {
      await _db
          .into(_db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              id: id,
              name: title,
              startedAtMs: now,
              status: Value(WorkoutStatus.inProgress.dbValue),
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
    await _ensureNoActiveWorkout();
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

    await _db.transaction(() async {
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
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );

      for (var i = 0; i < reJoin.length; i++) {
        final re = reJoin[i].readTable(_db.routineExercises);
        final ex = reJoin[i].readTable(_db.exercises);
        final weId = _uuid.v4();
        final supersetId = re.supersetGroupId == null
            ? null
            : supersetMap.putIfAbsent(re.supersetGroupId!, _uuid.v4);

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
                restSeconds: Value(
                  re.restSeconds > 0 ? re.restSeconds : defaultRest,
                ),
                notes: Value(re.notes),
              ),
            );

        final rSets =
            await (_db.select(_db.routineSets)
                  ..where((t) => t.routineExerciseId.equals(re.id))
                  ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
                .get();

        if (rSets.isEmpty) {
          await _db
              .into(_db.workoutSets)
              .insert(
                WorkoutSetsCompanion.insert(
                  id: _uuid.v4(),
                  workoutExerciseId: weId,
                  sortOrder: 0,
                  setType: Value(SetType.normal.dbValue),
                ),
              );
        } else {
          for (var j = 0; j < rSets.length; j++) {
            final rs = rSets[j];
            await _db
                .into(_db.workoutSets)
                .insert(
                  WorkoutSetsCompanion.insert(
                    id: _uuid.v4(),
                    workoutExerciseId: weId,
                    sortOrder: j,
                    setType: Value(rs.setType),
                    weightGrams: Value(rs.targetWeightGrams),
                    reps: Value(rs.targetReps ?? rs.minReps),
                    durationSeconds: Value(rs.targetDurationSeconds),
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
    await _ensureNoActiveWorkout();
    final source = await getWorkoutDetail(workoutId);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final newId = _uuid.v4();
    final supersetMap = <String, String>{};

    await _db.transaction(() async {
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
                ),
              );
        }
      }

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
      final delta = (now - row.pausedAtMs!).clamp(0, 86400000);
      await (_db.update(
        _db.workouts,
      )..where((t) => t.id.equals(workoutId))).write(
        WorkoutsCompanion(
          pausedAtMs: const Value(null),
          accumulatedPausedMs: Value(row.accumulatedPausedMs + delta),
          updatedAtMs: Value(now),
        ),
      );
    }
  }

  @override
  Future<void> setRestTimer({
    required String workoutId,
    required int? startedAtMs,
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
        activeTimerDurationSeconds: Value(durationSeconds),
        activeTimerRemainingSeconds: Value(remainingSeconds),
        activeTimerPaused: Value(isPaused),
        activeTimerExerciseId: Value(exerciseId),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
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

    final settingsRow =
        await (_db.select(_db.userSettings)
              ..where((t) => t.id.equals(AppDatabase.defaultSettingsId)))
            .getSingleOrNull();
    final defaultRest = settingsRow?.defaultRestSeconds ?? 90;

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
    final setId = _uuid.v4();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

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
              restSeconds: Value(defaultRest),
            ),
          );
      await _db
          .into(_db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              id: setId,
              workoutExerciseId: weId,
              sortOrder: 0,
              setType: Value(SetType.normal.dbValue),
            ),
          );
      await (_db.update(_db.workouts)..where((t) => t.id.equals(workoutId)))
          .write(WorkoutsCompanion(updatedAtMs: Value(now)));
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

    await (_db.update(
      _db.workoutExercises,
    )..where((t) => t.id.equals(workoutExerciseId))).write(
      WorkoutExercisesCompanion(
        exerciseId: Value(ex.id),
        exerciseNameSnapshot: Value(ex.name),
        exerciseTypeSnapshot: Value(ex.exerciseType),
        equipmentSnapshot: Value(ex.equipment),
        primaryMuscleIdSnapshot: Value(ex.primaryMuscleId),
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

      // Dissolve superset if fewer than 2 exercises remain in group.
      if (row.supersetGroupId != null) {
        final peers =
            await (_db.select(_db.workoutExercises)..where(
                  (t) =>
                      t.workoutId.equals(row.workoutId) &
                      t.supersetGroupId.equals(row.supersetGroupId!),
                ))
                .get();
        if (peers.length < 2) {
          await (_db.update(_db.workoutExercises)..where(
                (t) =>
                    t.workoutId.equals(row.workoutId) &
                    t.supersetGroupId.equals(row.supersetGroupId!),
              ))
              .write(
                const WorkoutExercisesCompanion(
                  supersetGroupId: Value(null),
                  supersetOrder: Value(null),
                ),
              );
        }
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
      if (supersetGroupId == null || workoutExerciseIds.length < 2) {
        for (final id in workoutExerciseIds) {
          await (_db.update(
            _db.workoutExercises,
          )..where((t) => t.id.equals(id))).write(
            const WorkoutExercisesCompanion(
              supersetGroupId: Value(null),
              supersetOrder: Value(null),
            ),
          );
        }
        return;
      }

      for (var i = 0; i < workoutExerciseIds.length; i++) {
        await (_db.update(
          _db.workoutExercises,
        )..where((t) => t.id.equals(workoutExerciseIds[i]))).write(
          WorkoutExercisesCompanion(
            supersetGroupId: Value(supersetGroupId),
            supersetOrder: Value(i),
          ),
        );
      }
    });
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
    final newId = _uuid.v4();

    await _db
        .into(_db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            id: newId,
            workoutExerciseId: workoutExerciseId,
            sortOrder: nextSort,
            setType: Value(SetType.normal.dbValue),
            weightGrams: Value(last?.weightGrams),
            reps: Value(last?.reps),
            durationSeconds: Value(last?.durationSeconds),
            distanceMm: Value(last?.distanceMm),
          ),
        );

    return WorkoutSetEntity(
      id: newId,
      workoutExerciseId: workoutExerciseId,
      sortOrder: nextSort,
      setType: SetType.normal,
      weightGrams: last?.weightGrams,
      reps: last?.reps,
      durationSeconds: last?.durationSeconds,
      distanceMm: last?.distanceMm,
    );
  }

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

    await _db
        .into(_db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            id: newId,
            workoutExerciseId: src.workoutExerciseId,
            sortOrder: nextSort,
            setType: Value(src.setType),
            weightGrams: Value(src.weightGrams),
            reps: Value(src.reps),
            durationSeconds: Value(src.durationSeconds),
            distanceMm: Value(src.distanceMm),
            rpeTenths: Value(src.rpeTenths),
            isCompleted: const Value(false),
            notes: Value(src.notes),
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
      rpeTenths: src.rpeTenths,
      isCompleted: false,
      notes: src.notes,
    );
  }

  @override
  Future<void> deleteSet(String workoutSetId) async {
    final src = await (_db.select(
      _db.workoutSets,
    )..where((t) => t.id.equals(workoutSetId))).getSingleOrNull();
    if (src == null) return;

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
    });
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

  @override
  Future<void> updateSet(WorkoutSetEntity set) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final completedAt = set.isCompleted ? (set.completedAtMs ?? now) : null;
    await (_db.update(
      _db.workoutSets,
    )..where((t) => t.id.equals(set.id))).write(
      WorkoutSetsCompanion(
        sortOrder: Value(set.sortOrder),
        setType: Value(set.setType.dbValue),
        weightGrams: Value(set.weightGrams),
        reps: Value(set.reps),
        durationSeconds: Value(set.durationSeconds),
        distanceMm: Value(set.distanceMm),
        rpeTenths: Value(set.rpeTenths),
        isCompleted: Value(set.isCompleted),
        completedAtMs: Value(completedAt),
        notes: Value(set.notes),
      ),
    );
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

      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      var effectiveDuration = row.durationSeconds;
      if (effectiveDuration <= 0) {
        final effectiveEnd = row.pausedAtMs ?? now;
        final elapsedMs =
            effectiveEnd - row.startedAtMs - row.accumulatedPausedMs;
        effectiveDuration = elapsedMs <= 0 ? 1 : (elapsedMs ~/ 1000);
      }

      await (_db.update(
        _db.workouts,
      )..where((t) => t.id.equals(workoutId))).write(
        WorkoutsCompanion(
          status: Value(WorkoutStatus.completed.dbValue),
          endedAtMs: Value(now),
          pausedAtMs: const Value(null),
          durationSeconds: Value(effectiveDuration),
          activeTimerStartedAtMs: const Value(null),
          activeTimerDurationSeconds: const Value(null),
          activeTimerRemainingSeconds: const Value(null),
          activeTimerPaused: const Value(false),
          activeTimerExerciseId: const Value(null),
          updatedAtMs: Value(now),
        ),
      );

      final records = await _prRepository.evaluateAndPersistForWorkout(
        workoutId,
      );
      await _logEvent(workoutId, 'completed', {
        'durationSeconds': effectiveDuration,
        'newPrCount': records.length,
      }, now);

      final detail = await getWorkoutDetail(workoutId);
      final priorRows = await _db
          .customSelect(
            '''
        SELECT
          w.id,
          COALESCE(SUM(CASE WHEN we.exercise_type_snapshot = 'weighted_reps' AND ws.is_completed = 1
            THEN COALESCE(ws.weight_grams, 0) * COALESCE(ws.reps, 0) ELSE 0 END), 0) AS vol
        FROM workouts w
        LEFT JOIN workout_exercises we ON we.workout_id = w.id
        LEFT JOIN workout_sets ws ON ws.workout_exercise_id = we.id AND ws.is_completed = 1
        WHERE w.status = 'completed' AND w.id != ?
        GROUP BY w.id
        ORDER BY w.started_at_ms DESC;
        ''',
            variables: [Variable.withString(workoutId)],
          )
          .get();

      final totalSessions = priorRows.length + 1;
      final prevVol = priorRows.isNotEmpty
          ? priorRows.first.read<int>('vol')
          : null;
      final bestPriorVol = priorRows.isEmpty
          ? null
          : priorRows
                .map((r) => r.read<int>('vol'))
                .reduce((a, b) => a > b ? a : b);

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
      );
    });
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
      await (_db.delete(
        _db.routineExercises,
      )..where((t) => t.routineId.equals(routineId))).go();

      for (var i = 0; i < detail.exercises.length; i++) {
        final ex = detail.exercises[i];
        final reId = _uuid.v4();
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
              ),
            );

        for (var j = 0; j < ex.sets.length; j++) {
          final s = ex.sets[j];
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
        .map((rows) => rows.map(_mapWorkoutSqlRow).toList());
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

    final isActive = row.status == WorkoutStatus.inProgress.dbValue;
    final exercises = <WorkoutExerciseEntity>[];

    for (final we in weRows) {
      final rawSets = setsByWe[we.id] ?? const [];
      _PreviousExerciseSnapshot prevSnap = const _PreviousExerciseSnapshot();
      if (isActive) {
        prevSnap = await _fetchPreviousSetsForExercise(
          exerciseId: we.exerciseId,
          beforeTimestampMs: row.startedAtMs,
          currentWorkoutId: row.id,
          routineId: prevMode == PreviousValueMode.currentRoutine
              ? row.routineId
              : null,
        );
      }

      final previousMap = prevSnap.setsMap;
      final mappedSets = rawSets.map((s) {
        final prev =
            previousMap[s.sortOrder] ??
            (previousMap.isNotEmpty
                ? previousMap[previousMap.keys.reduce((a, b) => a > b ? a : b)]
                : null);
        return WorkoutSetEntity(
          id: s.id,
          workoutExerciseId: s.workoutExerciseId,
          sortOrder: s.sortOrder,
          setType: SetType.fromDb(s.setType),
          weightGrams: s.weightGrams,
          reps: s.reps,
          durationSeconds: s.durationSeconds,
          distanceMm: s.distanceMm,
          rpeTenths: s.rpeTenths,
          isCompleted: s.isCompleted,
          completedAtMs: s.completedAtMs,
          notes: s.notes,
          previous: prev,
        );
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
        ),
      );
    }

    final prRows = await (_db.select(
      _db.personalRecords,
    )..where((t) => t.workoutId.equals(workoutId))).get();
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
          ),
        )
        .toList();

    final tagRows = await (_db.select(
      _db.workoutTagLinks,
    )..where((t) => t.workoutId.equals(workoutId))).get();

    return WorkoutDetailEntity(
      workout: _mapWorkoutRow(row),
      exercises: exercises,
      personalRecords: prs,
      tagIds: tagRows.map((t) => t.tagId).toList(),
    );
  }

  Future<_PreviousExerciseSnapshot> _fetchPreviousSetsForExercise({
    required String exerciseId,
    required int beforeTimestampMs,
    required String currentWorkoutId,
    String? routineId,
  }) async {
    final routineClause = routineId != null ? 'AND w.routine_id = ?' : '';
    final vars = <Variable>[
      Variable.withString(exerciseId),
      Variable.withString(currentWorkoutId),
      Variable.withInt(beforeTimestampMs),
      if (routineId != null) Variable.withString(routineId),
    ];

    final prevWorkoutRows = await _db.customSelect('''
      SELECT we.id AS we_id
      FROM workout_exercises we
      INNER JOIN workouts w ON w.id = we.workout_id
      WHERE we.exercise_id = ?
        AND w.id != ?
        AND w.status = 'completed'
        AND w.started_at_ms <= ?
        $routineClause
      ORDER BY w.started_at_ms DESC
      LIMIT 1;
      ''', variables: vars).get();

    if (prevWorkoutRows.isEmpty) return const _PreviousExerciseSnapshot();
    final prevWeId = prevWorkoutRows.first.read<String>('we_id');

    final prevSets =
        await (_db.select(_db.workoutSets)
              ..where(
                (t) =>
                    t.workoutExerciseId.equals(prevWeId) &
                    t.isCompleted.equals(true),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

    final result = <int, PreviousSetData>{};
    var totalVol = 0;
    var bestWeight = 0;
    for (var i = 0; i < prevSets.length; i++) {
      final s = prevSets[i];
      if ((s.weightGrams ?? 0) > bestWeight) {
        bestWeight = s.weightGrams!;
      }
      totalVol += (s.weightGrams ?? 0) * (s.reps ?? 0);
      result[i] = PreviousSetData(
        weightGrams: s.weightGrams,
        reps: s.reps,
        durationSeconds: s.durationSeconds,
        distanceMm: s.distanceMm,
        rpeTenths: s.rpeTenths,
      );
    }
    return _PreviousExerciseSnapshot(
      setsMap: result,
      completedSetCount: prevSets.length,
      totalVolumeGramReps: totalVol,
      bestWeightGrams: bestWeight,
    );
  }

  @override
  Future<void> saveEditedCompletedWorkout(WorkoutDetailEntity detail) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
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
          updatedAtMs: Value(now),
        ),
      );

      for (final ex in detail.exercises) {
        await (_db.update(
          _db.workoutExercises,
        )..where((t) => t.id.equals(ex.id))).write(
          WorkoutExercisesCompanion(
            notes: Value(ex.notes),
            restSeconds: Value(ex.restSeconds),
          ),
        );

        await (_db.delete(
          _db.workoutSets,
        )..where((t) => t.workoutExerciseId.equals(ex.id))).go();

        for (var j = 0; j < ex.sets.length; j++) {
          final s = ex.sets[j];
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
                  rpeTenths: Value(s.rpeTenths),
                  isCompleted: Value(s.isCompleted),
                  completedAtMs: Value(s.completedAtMs),
                  notes: Value(s.notes),
                ),
              );
        }
      }

      await _logEvent(detail.workout.id, 'edited', const {}, now);
      await _prRepository.recalculateAllRecords();
    });
  }

  @override
  Future<void> deleteCompletedWorkout(String workoutId) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.workouts,
      )..where((t) => t.id.equals(workoutId))).go();
      await _prRepository.recalculateAllRecords();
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
                  rpeTenths: Value(s.rpeTenths),
                  isCompleted: Value(s.isCompleted),
                  completedAtMs: Value(s.isCompleted ? now : null),
                  notes: Value(s.notes),
                ),
              );
        }
      }

      // Re-evaluates without duplicating existing equal PRs.
      await _prRepository.evaluateAndPersistForWorkout(newId);
    });

    final created = await (_db.select(
      _db.workouts,
    )..where((t) => t.id.equals(newId))).getSingle();
    return _mapWorkoutRow(created);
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
      status: WorkoutStatus.fromDb(row.status),
      notes: row.notes,
      activeTimerStartedAtMs: row.activeTimerStartedAtMs,
      activeTimerDurationSeconds: row.activeTimerDurationSeconds,
      activeTimerRemainingSeconds: row.activeTimerRemainingSeconds,
      activeTimerPaused: row.activeTimerPaused,
      activeTimerExerciseId: row.activeTimerExerciseId,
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
      status: WorkoutStatus.fromDb(r.read<String>('status')),
      notes: r.read<String>('notes'),
      activeTimerStartedAtMs: r.readNullable<int>('active_timer_started_at_ms'),
      activeTimerDurationSeconds: r.readNullable<int>(
        'active_timer_duration_seconds',
      ),
      activeTimerRemainingSeconds: r.readNullable<int>(
        'active_timer_remaining_seconds',
      ),
      activeTimerPaused: r.read<int>('active_timer_paused') == 1,
      activeTimerExerciseId: r.readNullable<String>('active_timer_exercise_id'),
      createdAtMs: r.read<int>('created_at_ms'),
      updatedAtMs: r.read<int>('updated_at_ms'),
    );
  }
}

class _PreviousExerciseSnapshot {
  const _PreviousExerciseSnapshot({
    this.setsMap = const {},
    this.completedSetCount = 0,
    this.totalVolumeGramReps = 0,
    this.bestWeightGrams = 0,
  });

  final Map<int, PreviousSetData> setsMap;
  final int completedSetCount;
  final int totalVolumeGramReps;
  final int bestWeightGrams;
}
