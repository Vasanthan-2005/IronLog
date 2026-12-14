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
    final settingsRow =
        await (_db.select(_db.userSettings)
              ..where((t) => t.id.equals(AppDatabase.defaultSettingsId)))
            .getSingleOrNull();
    final includeWarmups = settingsRow?.includeWarmupsInPr ?? false;

    final workoutRow = await (_db.select(
      _db.workouts,
    )..where((t) => t.id.equals(workoutId))).getSingleOrNull();
    if (workoutRow == null ||
        workoutRow.status != WorkoutStatus.completed.dbValue) {
      return const [];
    }

    final effectiveWorkoutBw = await _db.resolveEffectiveWorkoutBodyweight(
      snapshotGrams: workoutRow.bodyweightGramsSnapshot,
      startedAtMs: workoutRow.startedAtMs,
    );

    final weRows = await (_db.select(
      _db.workoutExercises,
    )..where((t) => t.workoutId.equals(workoutId))).get();

    final createdRecords = <PersonalRecordEntity>[];
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    for (final we in weRows) {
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
      final sets =
          await (_db.select(_db.workoutSets)
                ..where(
                  (t) =>
                      t.workoutExerciseId.equals(we.id) &
                      t.isCompleted.equals(true),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();

      final eligible = includeWarmups
          ? sets
          : sets.where((s) => s.setType != SetType.warmup.dbValue).toList();
      if (eligible.isEmpty) continue;

      final existingRecords = await _db
          .customSelect(
            '''
        SELECT record_type, MAX(value_primary) AS best_val
        FROM personal_records
        WHERE exercise_id = ? AND workout_id != ?
        GROUP BY record_type;
        ''',
            variables: [
              Variable.withString(we.exerciseId),
              Variable.withString(workoutId),
            ],
          )
          .get();

      final priorBest = <PersonalRecordType, int>{};
      for (final row in existingRecords) {
        priorBest[PersonalRecordType.fromDb(row.read<String>('record_type'))] =
            row.read<int>('best_val');
      }

      // Remove any existing PRs tied to this workout before inserting fresh ones (idempotent).
      await (_db.delete(_db.personalRecords)..where(
            (t) =>
                t.workoutId.equals(workoutId) &
                t.exerciseId.equals(we.exerciseId),
          ))
          .go();

      Future<void> tryRecord({
        required PersonalRecordType type,
        required int value,
        int? secondary,
        String? setId,
      }) async {
        if (value <= 0) return;
        final prev = priorBest[type] ?? 0;
        if (value > prev) {
          priorBest[type] = value;
          final id = _uuid.v4();
          await _db
              .into(_db.personalRecords)
              .insert(
                PersonalRecordsCompanion.insert(
                  id: id,
                  exerciseId: we.exerciseId,
                  workoutId: workoutId,
                  workoutSetId: Value(setId),
                  recordType: type.dbValue,
                  valuePrimary: value,
                  valueSecondary: Value(secondary),
                  achievedAtMs: workoutRow.startedAtMs,
                  createdAtMs: now,
                ),
              );
          createdRecords.add(
            PersonalRecordEntity(
              id: id,
              exerciseId: we.exerciseId,
              workoutId: workoutId,
              workoutSetId: setId,
              recordType: type,
              valuePrimary: value,
              valueSecondary: secondary,
              achievedAtMs: workoutRow.startedAtMs,
              createdAtMs: now,
              exerciseName: we.exerciseNameSnapshot,
            ),
          );
        }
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

      for (final s in eligible) {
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
              bodyweightGrams: effectiveWorkoutBw,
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

      if (heaviestSet != null) {
        await tryRecord(
          type: PersonalRecordType.heaviestWeight,
          value: heaviestSetLoad,
          secondary: heaviestSet.reps,
          setId: heaviestSet.id,
        );
      }
      if (best1RmSet != null && best1RmVal > 0) {
        await tryRecord(
          type: PersonalRecordType.estimated1Rm,
          value: best1RmVal,
          secondary: best1RmLoad,
          setId: best1RmSet.id,
        );
      }
      if (bestRepsSet != null) {
        await tryRecord(
          type: PersonalRecordType.bestReps,
          value: bestRepsSet.reps ?? 0,
          secondary: bestRepsSet.weightGrams,
          setId: bestRepsSet.id,
        );
      }
      if (bestSetVolSet != null && bestSetVol > 0) {
        await tryRecord(
          type: PersonalRecordType.bestSetVolume,
          value: bestSetVol,
          secondary: bestSetVolLoad,
          setId: bestSetVolSet.id,
        );
      }
      if (workoutVolume > 0) {
        await tryRecord(
          type: PersonalRecordType.bestWorkoutVolume,
          value: workoutVolume,
        );
      }
      if (longestDurSet != null) {
        await tryRecord(
          type: PersonalRecordType.longestDuration,
          value: longestDurSet.durationSeconds ?? 0,
          setId: longestDurSet.id,
        );
      }
      if (greatestDistSet != null) {
        await tryRecord(
          type: PersonalRecordType.greatestDistance,
          value: greatestDistSet.distanceMm ?? 0,
          setId: greatestDistSet.id,
        );
      }
    }

    return createdRecords;
  }

  @override
  Future<void> recalculateAllRecords() async {
    await _db.transaction(() async {
      await _db.delete(_db.personalRecords).go();
      final completedWorkouts =
          await (_db.select(_db.workouts)
                ..where((t) => t.status.equals(WorkoutStatus.completed.dbValue))
                ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]))
              .get();

      for (final w in completedWorkouts) {
        await evaluateAndPersistForWorkout(w.id);
      }
    });
  }
}
