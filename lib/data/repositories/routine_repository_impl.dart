import 'package:drift/drift.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:uuid/uuid.dart';

class RoutineRepositoryImpl implements RoutineRepository {
  RoutineRepositoryImpl(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  @override
  Stream<List<RoutineFolderEntity>> watchFolders() {
    return (_db.select(
      _db.routineFolders,
    )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).watch().map(
      (rows) => rows
          .map(
            (r) => RoutineFolderEntity(
              id: r.id,
              name: r.name,
              sortOrder: r.sortOrder,
              createdAtMs: r.createdAtMs,
              updatedAtMs: r.updatedAtMs,
            ),
          )
          .toList(),
    );
  }

  @override
  Stream<List<RoutineEntity>> watchRoutines({bool includeArchived = false}) {
    final sql =
        '''
      SELECT
        r.*,
        (SELECT COUNT(*) FROM routine_exercises re WHERE re.routine_id = r.id) AS ex_count,
        (SELECT COUNT(*) FROM routine_sets rs INNER JOIN routine_exercises re ON re.id = rs.routine_exercise_id WHERE re.routine_id = r.id) AS set_count
      FROM routines r
      ${includeArchived ? '' : 'WHERE r.is_archived = 0'}
      ORDER BY r.sort_order ASC, r.created_at_ms ASC;
    ''';

    return _db
        .customSelect(
          sql,
          readsFrom: {_db.routines, _db.routineExercises, _db.routineSets},
        )
        .watch()
        .map((rows) {
          return rows.map((r) {
            return RoutineEntity(
              id: r.read<String>('id'),
              folderId: r.readNullable<String>('folder_id'),
              name: r.read<String>('name'),
              notes: r.read<String>('notes'),
              sortOrder: r.read<int>('sort_order'),
              isArchived: r.read<int>('is_archived') == 1,
              createdAtMs: r.read<int>('created_at_ms'),
              updatedAtMs: r.read<int>('updated_at_ms'),
              exerciseCount: r.read<int>('ex_count'),
              setCount: r.read<int>('set_count'),
            );
          }).toList();
        });
  }

  @override
  Stream<RoutineDetailEntity?> watchRoutineDetail(String routineId) {
    return _db
        .customSelect(
          'SELECT id FROM routines WHERE id = ?;',
          variables: [Variable.withString(routineId)],
          readsFrom: {
            _db.routines,
            _db.routineExercises,
            _db.routineSets,
            _db.exercises,
          },
        )
        .watch()
        .asyncMap((rows) async {
          if (rows.isEmpty) return null;
          return getRoutineDetail(routineId);
        });
  }

  @override
  Future<RoutineDetailEntity> getRoutineDetail(String routineId) async {
    final rRow = await (_db.select(
      _db.routines,
    )..where((t) => t.id.equals(routineId))).getSingleOrNull();
    if (rRow == null) {
      throw NotFoundFailure('Routine not found: $routineId');
    }

    final reJoin =
        await (_db.select(_db.routineExercises).join([
                innerJoin(
                  _db.exercises,
                  _db.exercises.id.equalsExp(_db.routineExercises.exerciseId),
                ),
                innerJoin(
                  _db.muscleGroups,
                  _db.muscleGroups.id.equalsExp(_db.exercises.primaryMuscleId),
                ),
              ])
              ..where(_db.routineExercises.routineId.equals(routineId))
              ..orderBy([OrderingTerm.asc(_db.routineExercises.sortOrder)]))
            .get();

    final exerciseIds = reJoin
        .map((row) => row.readTable(_db.routineExercises).id)
        .toList();
    final setRows = exerciseIds.isEmpty
        ? <RoutineSet>[]
        : await (_db.select(_db.routineSets)
                ..where((t) => t.routineExerciseId.isIn(exerciseIds))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();

    final setsByExercise = <String, List<RoutineSetEntity>>{};
    for (final s in setRows) {
      setsByExercise
          .putIfAbsent(s.routineExerciseId, () => [])
          .add(
            RoutineSetEntity(
              id: s.id,
              routineExerciseId: s.routineExerciseId,
              sortOrder: s.sortOrder,
              setType: SetType.fromDb(s.setType),
              targetWeightGrams: s.targetWeightGrams,
              targetReps: s.targetReps,
              minReps: s.minReps,
              maxReps: s.maxReps,
              targetDurationSeconds: s.targetDurationSeconds,
              targetDistanceMm: s.targetDistanceMm,
              restSeconds: s.restSeconds,
            ),
          );
    }

    var totalSets = 0;
    final exercises = reJoin.map((row) {
      final re = row.readTable(_db.routineExercises);
      final ex = row.readTable(_db.exercises);
      final mg = row.readTable(_db.muscleGroups);
      final sets = setsByExercise[re.id] ?? const [];
      totalSets += sets.length;

      return RoutineExerciseEntity(
        id: re.id,
        routineId: re.routineId,
        exerciseId: re.exerciseId,
        sortOrder: re.sortOrder,
        supersetGroupId: re.supersetGroupId,
        supersetOrder: re.supersetOrder,
        restSeconds: re.restSeconds,
        notes: re.notes,
        targetIncrementGrams: re.targetIncrementGrams,
        sets: sets,
        exercise: ExerciseEntity(
          id: ex.id,
          name: ex.name,
          description: ex.description,
          equipment: EquipmentType.fromDb(ex.equipment),
          primaryMuscleId: ex.primaryMuscleId,
          exerciseType: ExerciseType.fromDb(ex.exerciseType),
          instructions: ex.instructions,
          defaultIncrementGrams: ex.defaultIncrementGrams,
          isCustom: ex.isCustom,
          isFavorite: ex.isFavorite,
          createdAtMs: ex.createdAtMs,
          updatedAtMs: ex.updatedAtMs,
          archivedAtMs: ex.archivedAtMs,
          primaryMuscleName: mg.name,
          primaryMuscleSlug: mg.slug,
        ),
      );
    }).toList();

    return RoutineDetailEntity(
      routine: RoutineEntity(
        id: rRow.id,
        folderId: rRow.folderId,
        name: rRow.name,
        notes: rRow.notes,
        sortOrder: rRow.sortOrder,
        isArchived: rRow.isArchived,
        createdAtMs: rRow.createdAtMs,
        updatedAtMs: rRow.updatedAtMs,
        exerciseCount: exercises.length,
        setCount: totalSets,
      ),
      exercises: exercises,
    );
  }

  @override
  Future<RoutineFolderEntity> createFolder(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('Folder name cannot be empty.');
    }
    final existing = await _db.select(_db.routineFolders).get();
    final nextOrder = existing.isEmpty
        ? 0
        : existing.map((f) => f.sortOrder).reduce((a, b) => a > b ? a : b) + 1;

    final id = _uuid.v4();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.routineFolders)
        .insert(
          RoutineFoldersCompanion.insert(
            id: id,
            name: trimmed,
            sortOrder: nextOrder,
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
    return RoutineFolderEntity(
      id: id,
      name: trimmed,
      sortOrder: nextOrder,
      createdAtMs: now,
      updatedAtMs: now,
    );
  }

  @override
  Future<void> renameFolder(String folderId, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('Folder name cannot be empty.');
    }
    await (_db.update(
      _db.routineFolders,
    )..where((t) => t.id.equals(folderId))).write(
      RoutineFoldersCompanion(
        name: Value(trimmed),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<void> deleteFolder(String folderId) async {
    await (_db.delete(
      _db.routineFolders,
    )..where((t) => t.id.equals(folderId))).go();
  }

  @override
  Future<void> reorderFolders(List<String> orderedFolderIds) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
      for (var i = 0; i < orderedFolderIds.length; i++) {
        await (_db.update(
          _db.routineFolders,
        )..where((t) => t.id.equals(orderedFolderIds[i]))).write(
          RoutineFoldersCompanion(sortOrder: Value(i), updatedAtMs: Value(now)),
        );
      }
    });
  }

  @override
  Future<RoutineEntity> createRoutine({
    required String name,
    String? folderId,
    String notes = '',
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('Routine name cannot be empty.');
    }
    final existing = await _db.select(_db.routines).get();
    final nextOrder = existing.isEmpty
        ? 0
        : existing.map((r) => r.sortOrder).reduce((a, b) => a > b ? a : b) + 1;

    final id = _uuid.v4();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.routines)
        .insert(
          RoutinesCompanion.insert(
            id: id,
            folderId: Value(folderId),
            name: trimmed,
            notes: Value(notes.trim()),
            sortOrder: nextOrder,
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
    return RoutineEntity(
      id: id,
      folderId: folderId,
      name: trimmed,
      notes: notes.trim(),
      sortOrder: nextOrder,
      createdAtMs: now,
      updatedAtMs: now,
    );
  }

  @override
  Future<void> renameRoutine(String routineId, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('Routine name cannot be empty.');
    }
    await (_db.update(
      _db.routines,
    )..where((t) => t.id.equals(routineId))).write(
      RoutinesCompanion(
        name: Value(trimmed),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<void> updateRoutineNotes(String routineId, String notes) async {
    await (_db.update(
      _db.routines,
    )..where((t) => t.id.equals(routineId))).write(
      RoutinesCompanion(
        notes: Value(notes.trim()),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<void> moveRoutineToFolder(String routineId, String? folderId) async {
    await (_db.update(
      _db.routines,
    )..where((t) => t.id.equals(routineId))).write(
      RoutinesCompanion(
        folderId: Value(folderId),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<void> reorderRoutines(List<String> orderedRoutineIds) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
      for (var i = 0; i < orderedRoutineIds.length; i++) {
        await (_db.update(
          _db.routines,
        )..where((t) => t.id.equals(orderedRoutineIds[i]))).write(
          RoutinesCompanion(sortOrder: Value(i), updatedAtMs: Value(now)),
        );
      }
    });
  }

  @override
  Future<RoutineEntity> duplicateRoutine(String routineId) async {
    final detail = await getRoutineDetail(routineId);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final newRoutineId = _uuid.v4();
    final existing = await _db.select(_db.routines).get();
    final nextOrder = existing.isEmpty
        ? 0
        : existing.map((r) => r.sortOrder).reduce((a, b) => a > b ? a : b) + 1;

    final newName = '${detail.routine.name} (Copy)';
    final supersetMap = <String, String>{};

    await _db.transaction(() async {
      await _db
          .into(_db.routines)
          .insert(
            RoutinesCompanion.insert(
              id: newRoutineId,
              folderId: Value(detail.routine.folderId),
              name: newName,
              notes: Value(detail.routine.notes),
              sortOrder: nextOrder,
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );

      for (var i = 0; i < detail.exercises.length; i++) {
        final ex = detail.exercises[i];
        final newExId = _uuid.v4();
        final newSupersetId = ex.supersetGroupId == null
            ? null
            : supersetMap.putIfAbsent(ex.supersetGroupId!, _uuid.v4);

        await _db
            .into(_db.routineExercises)
            .insert(
              RoutineExercisesCompanion.insert(
                id: newExId,
                routineId: newRoutineId,
                exerciseId: ex.exerciseId,
                sortOrder: i,
                supersetGroupId: Value(newSupersetId),
                supersetOrder: Value(ex.supersetOrder),
                restSeconds: Value(ex.restSeconds),
                notes: Value(ex.notes),
                targetIncrementGrams: Value(ex.targetIncrementGrams),
              ),
            );

        for (var j = 0; j < ex.sets.length; j++) {
          final s = ex.sets[j];
          await _db
              .into(_db.routineSets)
              .insert(
                RoutineSetsCompanion.insert(
                  id: _uuid.v4(),
                  routineExerciseId: newExId,
                  sortOrder: j,
                  setType: Value(s.setType.dbValue),
                  targetWeightGrams: Value(s.targetWeightGrams),
                  targetReps: Value(s.targetReps),
                  minReps: Value(s.minReps),
                  maxReps: Value(s.maxReps),
                  targetDurationSeconds: Value(s.targetDurationSeconds),
                  targetDistanceMm: Value(s.targetDistanceMm),
                  restSeconds: Value(s.restSeconds),
                ),
              );
        }
      }
    });

    return RoutineEntity(
      id: newRoutineId,
      folderId: detail.routine.folderId,
      name: newName,
      notes: detail.routine.notes,
      sortOrder: nextOrder,
      createdAtMs: now,
      updatedAtMs: now,
      exerciseCount: detail.exercises.length,
      setCount: detail.routine.setCount,
    );
  }

  @override
  Future<void> archiveRoutine(String routineId) async {
    await (_db.update(
      _db.routines,
    )..where((t) => t.id.equals(routineId))).write(
      RoutinesCompanion(
        isArchived: const Value(true),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<void> deleteRoutine(String routineId) async {
    await (_db.delete(_db.routines)..where((t) => t.id.equals(routineId))).go();
  }

  @override
  Future<void> saveRoutineStructure({
    required String routineId,
    required String name,
    required String notes,
    required List<RoutineExerciseEntity> exercises,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('Routine name cannot be empty.');
    }

    // Validate superset group invariant: a superset must have 2+ exercises.
    final groupCounts = <String, int>{};
    for (final ex in exercises) {
      if (ex.supersetGroupId != null) {
        groupCounts[ex.supersetGroupId!] =
            (groupCounts[ex.supersetGroupId!] ?? 0) + 1;
      }
    }

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
      await (_db.update(
        _db.routines,
      )..where((t) => t.id.equals(routineId))).write(
        RoutinesCompanion(
          name: Value(trimmed),
          notes: Value(notes.trim()),
          updatedAtMs: Value(now),
        ),
      );

      await (_db.delete(
        _db.routineExercises,
      )..where((t) => t.routineId.equals(routineId))).go();

      final groupOrd = <String, int>{};
      for (var i = 0; i < exercises.length; i++) {
        final ex = exercises[i];
        final validSupersetId =
            ex.supersetGroupId != null &&
                (groupCounts[ex.supersetGroupId!] ?? 0) >= 2
            ? ex.supersetGroupId
            : null;
        final supOrder = validSupersetId == null
            ? null
            : (groupOrd[validSupersetId] = (groupOrd[validSupersetId] ?? 0));
        if (validSupersetId != null) {
          groupOrd[validSupersetId] = supOrder! + 1;
        }

        final reId = ex.id.isEmpty ? _uuid.v4() : ex.id;
        await _db
            .into(_db.routineExercises)
            .insert(
              RoutineExercisesCompanion.insert(
                id: reId,
                routineId: routineId,
                exerciseId: ex.exerciseId,
                sortOrder: i,
                supersetGroupId: Value(validSupersetId),
                supersetOrder: Value(supOrder),
                restSeconds: Value(ex.restSeconds.clamp(0, 600)),
                notes: Value(ex.notes.trim()),
                targetIncrementGrams: Value(ex.targetIncrementGrams),
              ),
            );

        for (var j = 0; j < ex.sets.length; j++) {
          final s = ex.sets[j];
          await _db
              .into(_db.routineSets)
              .insert(
                RoutineSetsCompanion.insert(
                  id: s.id.isEmpty ? _uuid.v4() : s.id,
                  routineExerciseId: reId,
                  sortOrder: j,
                  setType: Value(s.setType.dbValue),
                  targetWeightGrams: Value(s.targetWeightGrams),
                  targetReps: Value(s.targetReps),
                  minReps: Value(s.minReps),
                  maxReps: Value(s.maxReps),
                  targetDurationSeconds: Value(s.targetDurationSeconds),
                  targetDistanceMm: Value(s.targetDistanceMm),
                  restSeconds: Value(s.restSeconds),
                ),
              );
        }
      }
    });
  }

  @override
  Future<RoutineFolderEntity> createSplitProgram({
    required String folderName,
    required List<SplitDayTemplate> days,
  }) async {
    final trimmedFolder = folderName.trim();
    if (trimmedFolder.isEmpty) {
      throw const ValidationFailure('Program folder name cannot be empty.');
    }
    if (days.isEmpty) {
      throw const ValidationFailure('At least one routine day is required.');
    }

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final folderId = _uuid.v4();

    final existingFolders = await _db.select(_db.routineFolders).get();
    final nextFolderSort = existingFolders.isEmpty
        ? 0
        : existingFolders
                  .map((f) => f.sortOrder)
                  .reduce((a, b) => a > b ? a : b) +
              1;

    final existingRoutines = await _db.select(_db.routines).get();
    var nextRoutineSort = existingRoutines.isEmpty
        ? 0
        : existingRoutines
                  .map((r) => r.sortOrder)
                  .reduce((a, b) => a > b ? a : b) +
              1;

    await _db.transaction(() async {
      await _db
          .into(_db.routineFolders)
          .insert(
            RoutineFoldersCompanion.insert(
              id: folderId,
              name: trimmedFolder,
              sortOrder: nextFolderSort,
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );

      for (final day in days) {
        final routineId = _uuid.v4();
        await _db
            .into(_db.routines)
            .insert(
              RoutinesCompanion.insert(
                id: routineId,
                folderId: Value(folderId),
                name: day.dayName,
                notes: Value(day.notes),
                sortOrder: nextRoutineSort++,
                createdAtMs: now,
                updatedAtMs: now,
              ),
            );

        for (var exIdx = 0; exIdx < day.exercises.length; exIdx++) {
          final ex = day.exercises[exIdx];
          final reId = _uuid.v4();
          await _db
              .into(_db.routineExercises)
              .insert(
                RoutineExercisesCompanion.insert(
                  id: reId,
                  routineId: routineId,
                  exerciseId: ex.exerciseId,
                  sortOrder: exIdx,
                  restSeconds: Value(ex.restSeconds),
                ),
              );

          for (var sIdx = 0; sIdx < ex.sets.length; sIdx++) {
            final s = ex.sets[sIdx];
            await _db
                .into(_db.routineSets)
                .insert(
                  RoutineSetsCompanion.insert(
                    id: _uuid.v4(),
                    routineExerciseId: reId,
                    sortOrder: sIdx,
                    setType: Value(SetType.normal.dbValue),
                    targetReps: Value(s.reps ?? s.minReps),
                    minReps: Value(s.minReps),
                    maxReps: Value(s.maxReps),
                    targetDurationSeconds: Value(s.durationSeconds),
                  ),
                );
          }
        }
      }
    });

    return RoutineFolderEntity(
      id: folderId,
      name: trimmedFolder,
      sortOrder: nextFolderSort,
      createdAtMs: now,
      updatedAtMs: now,
    );
  }
}
