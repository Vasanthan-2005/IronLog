import 'package:drift/drift.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';
import 'package:uuid/uuid.dart';

class PersonalRecordRepositoryImpl implements PersonalRecordRepository {
  PersonalRecordRepositoryImpl(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  @override
  Stream<List<PersonalRecordEntity>> watchRecentRecords({int limit = 20}) {
    return _db
        .customSelect(
          '''
      SELECT pr.*, e.name AS exercise_name
      FROM personal_records pr
      INNER JOIN exercises e ON e.id = pr.exercise_id
      ORDER BY pr.achieved_at_ms DESC, pr.created_at_ms DESC
      LIMIT ?;
      ''',
          variables: [Variable.withInt(limit)],
          readsFrom: {_db.personalRecords, _db.exercises},
        )
        .watch()
        .map((rows) {
          return rows.map((r) {
            return PersonalRecordEntity(
              id: r.read<String>('id'),
              exerciseId: r.read<String>('exercise_id'),
              workoutId: r.read<String>('workout_id'),
              workoutSetId: r.readNullable<String>('workout_set_id'),
              recordType: PersonalRecordType.fromDb(
                r.read<String>('record_type'),
              ),
              valuePrimary: r.read<int>('value_primary'),
              valueSecondary: r.readNullable<int>('value_secondary'),
              achievedAtMs: r.read<int>('achieved_at_ms'),
              createdAtMs: r.read<int>('created_at_ms'),
              exerciseName: r.read<String>('exercise_name'),
            );
          }).toList();
        });
  }

  @override
  Future<List<PersonalRecordEntity>> getRecordsForExercise(
    String exerciseId,
  ) async {
    final rows =
        await (_db.select(_db.personalRecords)
              ..where((t) => t.exerciseId.equals(exerciseId))
              ..orderBy([(t) => OrderingTerm.desc(t.achievedAtMs)]))
            .get();
    return rows
        .map(
          (r) => PersonalRecordEntity(
            id: r.id,
            exerciseId: r.exerciseId,
            workoutId: r.workoutId,
            workoutSetId: r.workoutSetId,
            recordType: PersonalRecordType.fromDb(r.recordType),
            valuePrimary: r.valuePrimary,
            valueSecondary: r.valueSecondary,
            achievedAtMs: r.achievedAtMs,
            createdAtMs: r.createdAtMs,
          ),
        )
        .toList();
  }

  @override
  Future<List<PersonalRecordEntity>> evaluateAndPersistForWorkout(
    String workoutId,
  ) async {
    final workoutRow = await (_db.select(
      _db.workouts,
    )..where((t) => t.id.equals(workoutId))).getSingleOrNull();
    if (workoutRow == null ||
        workoutRow.status != WorkoutStatus.completed.dbValue) {
      return const [];
    }

    final includeWarmups = await _includeWarmups();
    final bodyweight = await _db.resolveEffectiveWorkoutBodyweight(
      snapshotGrams: workoutRow.bodyweightGramsSnapshot,
      startedAtMs: workoutRow.startedAtMs,
    );
    final weRows =
        await (_db.select(_db.workoutExercises)
              ..where((t) => t.workoutId.equals(workoutId))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();
    if (weRows.isEmpty) return const [];
    final setRows =
        await (_db.select(_db.workoutSets)
              ..where(
                (t) =>
                    t.workoutExerciseId.isIn([for (final we in weRows) we.id]) &
                    t.isCompleted.equals(true),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

    // Only exercises with an eligible set are re-evaluated.
    final eligible = _eligibleSets(setRows, includeWarmups);
    final exerciseIds = {
      for (final we in weRows)
        if (eligible.containsKey(we.id)) we.exerciseId,
    }.toList();
    if (exerciseIds.isEmpty) return const [];

    final placeholders = List.filled(exerciseIds.length, '?').join(', ');
    final existing = await _db.customSelect('''
      SELECT exercise_id, record_type, MAX(value_primary) AS best_val
      FROM personal_records
      WHERE exercise_id IN ($placeholders) AND workout_id != ?
      GROUP BY exercise_id, record_type;
      ''', variables: [
      for (final id in exerciseIds) Variable.withString(id),
      Variable.withString(workoutId),
    ]).get();
    final best = <(String, PersonalRecordType), int>{
      for (final row in existing)
        (
          row.read<String>('exercise_id'),
          PersonalRecordType.fromDb(row.read<String>('record_type')),
        ): row.read<int>('best_val'),
    };

    final created = _evaluateWorkout(
      workout: workoutRow,
      workoutExercises: weRows,
      eligibleSets: eligible,
      bodyweightGrams: bodyweight,
      includeWarmups: includeWarmups,
      best: best,
      createdAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    await _db.transaction(() async {
      // Records of an earlier evaluation of this workout are replaced.
      await (_db.delete(_db.personalRecords)..where(
            (t) =>
                t.workoutId.equals(workoutId) & t.exerciseId.isIn(exerciseIds),
          ))
          .go();
      await _insertRecords(created);
    });
    return created;
  }

  @override
  Future<void> recalculateAllRecords() async {
    await _db.transaction(() async {
      await _db.delete(_db.personalRecords).go();
      final completed =
          await (_db.select(_db.workouts)
                ..where((t) => t.status.equals(WorkoutStatus.completed.dbValue))
                ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]))
              .get();
      if (completed.isEmpty) return;

      // Everything is read once: this runs after every edit or deletion, so one
      // query per workout and exercise would make both slower with each session.
      final includeWarmups = await _includeWarmups();
      final weRows =
          await (_db.select(_db.workoutExercises).join([
                  innerJoin(
                    _db.workouts,
                    _db.workouts.id.equalsExp(_db.workoutExercises.workoutId),
                    useColumns: false,
                  ),
                ])
                ..where(
                  _db.workouts.status.equals(WorkoutStatus.completed.dbValue),
                )
                ..orderBy([OrderingTerm.asc(_db.workoutExercises.sortOrder)]))
              .map((r) => r.readTable(_db.workoutExercises))
              .get();
      final setRows =
          await (_db.select(_db.workoutSets).join([
                  innerJoin(
                    _db.workoutExercises,
                    _db.workoutExercises.id.equalsExp(
                      _db.workoutSets.workoutExerciseId,
                    ),
                    useColumns: false,
                  ),
                  innerJoin(
                    _db.workouts,
                    _db.workouts.id.equalsExp(_db.workoutExercises.workoutId),
                    useColumns: false,
                  ),
                ])
                ..where(
                  _db.workouts.status.equals(WorkoutStatus.completed.dbValue) &
                      _db.workoutSets.isCompleted.equals(true),
                )
                ..orderBy([OrderingTerm.asc(_db.workoutSets.sortOrder)]))
              .map((r) => r.readTable(_db.workoutSets))
              .get();
      final eligible = _eligibleSets(setRows, includeWarmups);
      final weByWorkout = <String, List<WorkoutExercise>>{};
      for (final we in weRows) {
        weByWorkout.putIfAbsent(we.workoutId, () => []).add(we);
      }
      final bodyweights = await _db.loadBodyweightFallbackContext();
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;

      final best = <(String, PersonalRecordType), int>{};
      final created = <PersonalRecordEntity>[];
      for (final w in completed) {
        created.addAll(
          _evaluateWorkout(
            workout: w,
            workoutExercises: weByWorkout[w.id] ?? const [],
            eligibleSets: eligible,
            bodyweightGrams: AppDatabase.resolveBodyweightForTimestamp(
              snapshotGrams: w.bodyweightGramsSnapshot,
              startedAtMs: w.startedAtMs,
              measurementsAsc: bodyweights.measurementsAsc,
              profileBwGrams: bodyweights.profileBwGrams,
            ),
            includeWarmups: includeWarmups,
            best: best,
            createdAtMs: now,
          ),
        );
      }
      await _insertRecords(created);
    });
  }

  Future<bool> _includeWarmups() async {
    final settingsRow =
        await (_db.select(_db.userSettings)
              ..where((t) => t.id.equals(AppDatabase.defaultSettingsId)))
            .getSingleOrNull();
    return settingsRow?.includeWarmupsInPr ?? false;
  }

  /// Sets that may set a record, by workout exercise.
  Map<String, List<WorkoutSet>> _eligibleSets(
    List<WorkoutSet> completedSets,
    bool includeWarmups,
  ) {
    final result = <String, List<WorkoutSet>>{};
    for (final s in completedSets) {
      if (!includeWarmups && s.setType == SetType.warmup.dbValue) continue;
      result.putIfAbsent(s.workoutExerciseId, () => []).add(s);
    }
    return result;
  }

  Future<void> _insertRecords(List<PersonalRecordEntity> created) async {
    if (created.isEmpty) return;
    await _db.batch((b) {
      b.insertAll(_db.personalRecords, [
        for (final r in created)
          PersonalRecordsCompanion.insert(
            id: r.id,
            exerciseId: r.exerciseId,
            workoutId: r.workoutId,
            workoutSetId: Value(r.workoutSetId),
            recordType: r.recordType.dbValue,
            valuePrimary: r.valuePrimary,
            valueSecondary: Value(r.valueSecondary),
            achievedAtMs: r.achievedAtMs,
            createdAtMs: r.createdAtMs,
          ),
      ]);
    });
  }

  /// The records one workout sets over [best], which it raises accordingly.
  ///
  /// An exercise that appears twice in the workout is judged as a whole.
  List<PersonalRecordEntity> _evaluateWorkout({
    required Workout workout,
    required List<WorkoutExercise> workoutExercises,
    required Map<String, List<WorkoutSet>> eligibleSets,
    required int? bodyweightGrams,
    required bool includeWarmups,
    required Map<(String, PersonalRecordType), int> best,
    required int createdAtMs,
  }) {
    final byExercise = <String, List<WorkoutExercise>>{};
    for (final we in workoutExercises) {
      if (!eligibleSets.containsKey(we.id)) continue;
      byExercise.putIfAbsent(we.exerciseId, () => []).add(we);
    }

    final created = <PersonalRecordEntity>[];
    for (final MapEntry(key: exerciseId, value: entries) in byExercise.entries) {
      void tryRecord({
        required PersonalRecordType type,
        required int value,
        int? secondary,
        String? setId,
      }) {
        if (value <= 0 || value <= (best[(exerciseId, type)] ?? 0)) return;
        best[(exerciseId, type)] = value;
        created.add(
          PersonalRecordEntity(
            id: _uuid.v4(),
            exerciseId: exerciseId,
            workoutId: workout.id,
            workoutSetId: setId,
            recordType: type,
            valuePrimary: value,
            valueSecondary: secondary,
            achievedAtMs: workout.startedAtMs,
            createdAtMs: createdAtMs,
            exerciseName: entries.first.exerciseNameSnapshot,
          ),
        );
      }

      var workoutVolume = 0;
      WorkoutSet? heaviestSet;
      var heaviestSetLoad = 0;
      WorkoutSet? best1RmSet;
      var best1RmVal = 0;
      var best1RmLoad = 0;
      WorkoutSet? bestRepsSet;
      WorkoutSet? bestSetVolSet;
      var bestSetVol = 0;
      var bestSetVolLoad = 0;
      WorkoutSet? longestDurSet;
      WorkoutSet? greatestDistSet;

      for (final we in entries) {
        final sets = eligibleSets[we.id]!;
        final exType = ExerciseType.fromDb(we.exerciseTypeSnapshot);
        final resolvedProfile = ExerciseCalculationEngine.resolveProfile(
          exerciseId: we.exerciseId,
          exerciseName: we.exerciseNameSnapshot,
          equipment: EquipmentType.fromDb(we.equipmentSnapshot),
          exerciseType: exType,
          primaryMuscleId: we.primaryMuscleIdSnapshot,
          resistanceModeOverride: ResistanceCalculationMode.fromDbOrNull(
            we.resistanceModeSnapshot,
          ),
          bodyweightFactorOverride: we.bodyweightFactorBpsSnapshot != null
              ? we.bodyweightFactorBpsSnapshot! / 10000.0
              : null,
          resistanceRatioOverride: we.resistanceRatioBpsSnapshot != null
              ? we.resistanceRatioBpsSnapshot! / 10000.0
              : null,
          machineBaseWeightGramsOverride: we.machineBaseWeightGramsSnapshot,
          isUnilateralOverride: we.isUnilateralSnapshot,
        );
        final exMode = resolvedProfile.resistanceMode;
        final loadMode = LoadInputMode.fromDb(we.loadInputMode);
        final pairMult =
            (loadMode == LoadInputMode.perHand &&
                    resolvedProfile.supportsPerHandPairInput &&
                    !resolvedProfile.isUnilateral)
                ? 2
                : 1;

        for (final s in sets) {
          final rawW = (s.weightGrams ?? 0) < 0 ? 0 : (s.weightGrams ?? 0);
          final w = rawW * pairMult;
          final r = (s.reps ?? 0) < 0 ? 0 : (s.reps ?? 0);
          final d = (s.durationSeconds ?? 0) < 0 ? 0 : (s.durationSeconds ?? 0);
          final dist = (s.distanceMm ?? 0) < 0 ? 0 : (s.distanceMm ?? 0);

          if (resolvedProfile.isDurationBased) {
            // Duration-based exercises ONLY track longest single-set duration PR — never kg tonnage.
            if (d > 0 &&
                (longestDurSet == null ||
                    d > (longestDurSet.durationSeconds ?? 0))) {
              longestDurSet = s;
            }
            continue;
          }

          final isWeightedOrLoadedBw =
              exType == ExerciseType.weightedReps ||
              (exMode == ResistanceCalculationMode.bodyweightPlusExternal &&
                  w > 0) ||
              (exMode == ResistanceCalculationMode.bodyweightPercent && w > 0);

          if (isWeightedOrLoadedBw &&
              exMode != ResistanceCalculationMode.cardioOrDistance &&
              w > 0) {
            if (heaviestSet == null || w > heaviestSetLoad) {
              heaviestSet = s;
              heaviestSetLoad = w;
            }
            final est = UnitConverter.calculateEstimated1RmGrams(
              exerciseType: ExerciseType.weightedReps,
              weightGrams: w,
              reps: r,
            );
            if (est != null && est > best1RmVal) {
              best1RmVal = est;
              best1RmSet = s;
              best1RmLoad = w;
            }
          }

          // Compute set volume consistently for BOTH weighted exercises and bodyweight exercises.
          if (exMode != ResistanceCalculationMode.cardioOrDistance && r > 0) {
            var setVol = 0;
            var setVolLoad = 0;
            if (resolvedProfile.dependsOnBodyweight) {
              final calc = ExerciseCalculationEngine.calculateSet(
                profile: resolvedProfile,
                bodyweightGrams: bodyweightGrams,
                loadInputMode: loadMode,
                set: WorkoutSetEntity(
                  id: s.id,
                  workoutExerciseId: s.workoutExerciseId,
                  sortOrder: s.sortOrder,
                  setType: SetType.fromDb(s.setType),
                  weightGrams: s.weightGrams,
                  reps: s.reps,
                  durationSeconds: s.durationSeconds,
                  distanceMm: s.distanceMm,
                  isCompleted: s.isCompleted,
                  completedAtMs: s.completedAtMs,
                  notes: s.notes,
                  assistanceGrams: s.assistanceGrams,
                  manualEffectiveLoadGrams: s.manualEffectiveLoadGrams,
                ),
                excludeWarmupsFromWorking: !includeWarmups,
              );
              setVol = calc.estimatedEffectiveVolumeGramReps > calc.externalVolumeGramReps
                  ? calc.estimatedEffectiveVolumeGramReps
                  : calc.externalVolumeGramReps;
              setVolLoad =
                  calc.estimatedEffectiveLoadGrams ?? calc.externalLoadGrams;
            } else if (exType == ExerciseType.weightedReps && w > 0) {
              setVol = UnitConverter.calculateSetVolumeGramReps(
                exerciseType: ExerciseType.weightedReps,
                weightGrams: w,
                reps: r,
              );
              setVolLoad = w;
            }

            if (setVol > 0) {
              workoutVolume += setVol;
              if (setVol > bestSetVol) {
                bestSetVol = setVol;
                bestSetVolSet = s;
                bestSetVolLoad = setVolLoad;
              }
            }
          }

          if (exType.tracksReps && r > 0) {
            if (bestRepsSet == null || r > (bestRepsSet.reps ?? 0)) {
              bestRepsSet = s;
            }
          }
          if (exType.tracksDuration && d > 0) {
            if (longestDurSet == null ||
                d > (longestDurSet.durationSeconds ?? 0)) {
              longestDurSet = s;
            }
          }
          if (exType.tracksDistance && dist > 0) {
            if (greatestDistSet == null ||
                dist > (greatestDistSet.distanceMm ?? 0)) {
              greatestDistSet = s;
            }
          }
        }
      }

      if (heaviestSet != null) {
        tryRecord(
          type: PersonalRecordType.heaviestWeight,
          value: heaviestSetLoad,
          secondary: heaviestSet.reps,
          setId: heaviestSet.id,
        );
      }
      if (best1RmSet != null && best1RmVal > 0) {
        tryRecord(
          type: PersonalRecordType.estimated1Rm,
          value: best1RmVal,
          secondary: best1RmLoad,
          setId: best1RmSet.id,
        );
      }
      if (bestRepsSet != null) {
        tryRecord(
          type: PersonalRecordType.bestReps,
          value: bestRepsSet.reps ?? 0,
          secondary: bestRepsSet.weightGrams,
          setId: bestRepsSet.id,
        );
      }
      if (bestSetVolSet != null && bestSetVol > 0) {
        tryRecord(
          type: PersonalRecordType.bestSetVolume,
          value: bestSetVol,
          secondary: bestSetVolLoad,
          setId: bestSetVolSet.id,
        );
      }
      if (workoutVolume > 0) {
        tryRecord(
          type: PersonalRecordType.bestWorkoutVolume,
          value: workoutVolume,
        );
      }
      if (longestDurSet != null) {
        tryRecord(
          type: PersonalRecordType.longestDuration,
          value: longestDurSet.durationSeconds ?? 0,
          setId: longestDurSet.id,
        );
      }
      if (greatestDistSet != null) {
        tryRecord(
          type: PersonalRecordType.greatestDistance,
          value: greatestDistSet.distanceMm ?? 0,
          setId: greatestDistSet.id,
        );
      }
    }

    return created;
  }
}
