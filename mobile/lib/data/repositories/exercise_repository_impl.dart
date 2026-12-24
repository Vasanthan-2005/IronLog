import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/services/cloud_record_sync.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';
import 'package:uuid/uuid.dart';

List<String> _decodeStringListJson(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.whereType<String>().toList();
    }
  } catch (_) {}
  return const [];
}

class ExerciseRepositoryImpl implements ExerciseRepository {
  ExerciseRepositoryImpl(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  @override
  Stream<List<MuscleGroupEntity>> watchMuscleGroups() {
    return (_db.select(
      _db.muscleGroups,
    )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).watch().map(
      (rows) => rows
          .map(
            (r) => MuscleGroupEntity(
              id: r.id,
              slug: r.slug,
              name: r.name,
              bodyRegion: r.bodyRegion,
              sortOrder: r.sortOrder,
            ),
          )
          .toList(),
    );
  }

  @override
  Stream<List<ExerciseEntity>> watchExercises(ExerciseFilter filter) {
    final query = _db.select(_db.exercises).join([
      innerJoin(
        _db.muscleGroups,
        _db.muscleGroups.id.equalsExp(_db.exercises.primaryMuscleId),
      ),
      leftOuterJoin(
        _db.exerciseMedia,
        _db.exerciseMedia.exerciseId.equalsExp(_db.exercises.id) &
            _db.exerciseMedia.sortOrder.equals(0),
      ),
    ]);

    if (!filter.includeArchived) {
      query.where(_db.exercises.archivedAtMs.isNull());
    }
    if (filter.muscleGroupId != null) {
      query.where(_db.exercises.primaryMuscleId.equals(filter.muscleGroupId!));
    }
    if (filter.equipment != null) {
      query.where(_db.exercises.equipment.equals(filter.equipment!.dbValue));
    }
    if (filter.exerciseType != null) {
      query.where(
        _db.exercises.exerciseType.equals(filter.exerciseType!.dbValue),
      );
    }
    if (filter.favoritesOnly) {
      query.where(_db.exercises.isFavorite.equals(true));
    }
    if (filter.customOnly) {
      query.where(_db.exercises.isCustom.equals(true));
    }
    if (!filter.includeArchived) {
      query.where(_db.exercises.id.isNotIn(ExerciseSeedCatalog.retiredExerciseIds));
    }
    // Every word has to match somewhere, in any order: "press machine" finds
    // "Machine Shoulder Press", "raises" finds "Lateral Raise".
    for (var word in filter.query.toLowerCase().split(RegExp('[^a-z0-9]+')).where((w) => w.isNotEmpty)) {
      if (word.length > 3 && word.endsWith('s') && !word.endsWith('ss')) word = word.substring(0, word.length - 1);
      query.where(
        _db.exercises.name.lower().contains(word) |
            _db.exercises.description.lower().contains(word) |
            _db.exercises.equipment.contains(word) |
            _db.muscleGroups.name.lower().contains(word),
      );
    }

    query.orderBy([OrderingTerm.asc(_db.exercises.name)]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final ex = row.readTable(_db.exercises);
        final mg = row.readTable(_db.muscleGroups);
        final media = row.readTableOrNull(_db.exerciseMedia);
        return ExerciseEntity(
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
          mediaAssetPath: media?.assetPath,
          resistanceMode: ResistanceCalculationMode.fromDbOrNull(
            ex.resistanceMode,
          ),
          bodyweightFactorBps: ex.bodyweightFactorBps,
          resistanceRatioBps: ex.resistanceRatioBps,
          machineBaseWeightGrams: ex.machineBaseWeightGrams,
          isUnilateral: ex.isUnilateral,
          supportsPerHandPair: ex.supportsPerHandPair,
          stabilizerMuscleIds: _decodeStringListJson(ex.stabilizerMuscleIdsJson),
        );
      }).toList();
    });
  }

  @override
  Future<List<ExerciseEntity>> getRecentExercises({int limit = 10}) async {
    final rows = await _db
        .customSelect(
          '''
      SELECT e.*, mg.name AS mg_name, mg.slug AS mg_slug, MAX(w.started_at_ms) AS last_used
      FROM workout_exercises we
      INNER JOIN workouts w ON w.id = we.workout_id
      INNER JOIN exercises e ON e.id = we.exercise_id
      INNER JOIN muscle_groups mg ON mg.id = e.primary_muscle_id
      WHERE w.status = 'completed' AND e.archived_at_ms IS NULL
      GROUP BY e.id
      ORDER BY last_used DESC
      LIMIT ?;
      ''',
          variables: [Variable.withInt(limit)],
        )
        .get();

    return rows.map((r) {
      return ExerciseEntity(
        id: r.read<String>('id'),
        name: r.read<String>('name'),
        description: r.read<String>('description'),
        equipment: EquipmentType.fromDb(r.read<String>('equipment')),
        primaryMuscleId: r.read<String>('primary_muscle_id'),
        exerciseType: ExerciseType.fromDb(r.read<String>('exercise_type')),
        instructions: r.read<String>('instructions'),
        defaultIncrementGrams: r.read<int>('default_increment_grams'),
        isCustom: r.read<int>('is_custom') == 1,
        isFavorite: r.read<int>('is_favorite') == 1,
        createdAtMs: r.read<int>('created_at_ms'),
        updatedAtMs: r.read<int>('updated_at_ms'),
        archivedAtMs: r.readNullable<int>('archived_at_ms'),
        primaryMuscleName: r.read<String>('mg_name'),
        primaryMuscleSlug: r.read<String>('mg_slug'),
        resistanceMode: ResistanceCalculationMode.fromDbOrNull(
          r.readNullable<String>('resistance_mode'),
        ),
        bodyweightFactorBps: r.readNullable<int>('bodyweight_factor_bps'),
        resistanceRatioBps: r.readNullable<int>('resistance_ratio_bps'),
        machineBaseWeightGrams: r.readNullable<int>(
          'machine_base_weight_grams',
        ),
        isUnilateral: r.readNullable<int>('is_unilateral') == null
            ? null
            : r.read<int>('is_unilateral') == 1,
        supportsPerHandPair:
            r.readNullable<int>('supports_per_hand_pair') == null
            ? null
            : r.read<int>('supports_per_hand_pair') == 1,
        stabilizerMuscleIds: _decodeStringListJson(
          r.readNullable<String>('stabilizer_muscle_ids_json'),
        ),
      );
    }).toList();
  }

  @override
  Future<ExerciseDetailEntity> getExerciseDetail(String exerciseId) async {
    final exRow = await (_db.select(
      _db.exercises,
    )..where((t) => t.id.equals(exerciseId))).getSingleOrNull();
    if (exRow == null) {
      throw NotFoundFailure('Exercise not found: $exerciseId');
    }

    final primaryMg = await (_db.select(
      _db.muscleGroups,
    )..where((t) => t.id.equals(exRow.primaryMuscleId))).getSingle();

    final secondaryJoin =
        await (_db.select(_db.exerciseMuscles).join([
              innerJoin(
                _db.muscleGroups,
                _db.muscleGroups.id.equalsExp(
                  _db.exerciseMuscles.muscleGroupId,
                ),
              ),
            ])..where(
              _db.exerciseMuscles.exerciseId.equals(exerciseId) &
                  _db.exerciseMuscles.role.equals('secondary'),
            ))
            .get();

    final secondaryMuscles = secondaryJoin.map((row) {
      final mg = row.readTable(_db.muscleGroups);
      return MuscleGroupEntity(
        id: mg.id,
        slug: mg.slug,
        name: mg.name,
        bodyRegion: mg.bodyRegion,
        sortOrder: mg.sortOrder,
      );
    }).toList();

    final notesRows =
        await (_db.select(_db.exerciseNotes)
              ..where((t) => t.exerciseId.equals(exerciseId))
              ..orderBy([
                (t) => OrderingTerm.desc(t.isPinned),
                (t) => OrderingTerm.desc(t.updatedAtMs),
              ]))
            .get();

    final notes = notesRows
        .map(
          (n) => ExerciseNoteEntity(
            id: n.id,
            exerciseId: n.exerciseId,
            note: n.note,
            isPinned: n.isPinned,
            createdAtMs: n.createdAtMs,
            updatedAtMs: n.updatedAtMs,
          ),
        )
        .toList();

    final mediaRow =
        await (_db.select(_db.exerciseMedia)
              ..where((t) => t.exerciseId.equals(exerciseId))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])
              ..limit(1))
            .getSingleOrNull();

    final exerciseType = ExerciseType.fromDb(exRow.exerciseType);
    final equipmentType = EquipmentType.fromDb(exRow.equipment);

    final historyRows = await _db
        .customSelect(
          '''
      SELECT
        w.id AS workout_id,
        w.name AS workout_name,
        w.started_at_ms,
        w.bodyweight_grams_snapshot,
        we.id AS we_id,
        we.resistance_mode_snapshot,
        we.bodyweight_factor_bps_snapshot,
        we.resistance_ratio_bps_snapshot,
        we.machine_base_weight_grams_snapshot,
        we.is_unilateral_snapshot,
        we.load_input_mode,
        ws.id AS set_id,
        ws.sort_order,
        ws.set_type,
        ws.weight_grams,
        ws.reps,
        ws.duration_seconds,
        ws.distance_mm,
        ws.assistance_grams,
        ws.manual_effective_load_grams
      FROM workout_exercises we
      INNER JOIN workouts w ON w.id = we.workout_id
      INNER JOIN workout_sets ws ON ws.workout_exercise_id = we.id
      WHERE we.exercise_id = ? AND w.status = 'completed' AND ws.is_completed = 1
      ORDER BY w.started_at_ms DESC, we.sort_order ASC, ws.sort_order ASC;
      ''',
          variables: [Variable.withString(exerciseId)],
        )
        .get();

    final bwCtx = await _db.loadBodyweightFallbackContext();
    final grouped = <String, _MutableHistoryBucket>{};
    var totalVolume = 0;
    var extWorkingVolume = 0;
    var estEffectiveVolume = 0;
    var bodyweightVolume = 0;
    var totalIsoDuration = 0;
    var totalDurationSec = 0;
    var totalReps = 0;
    int? heaviestWeight;
    int? best1Rm;
    int? bestSetWeight;
    int? bestSetReps;
    int bestSetVolume = 0;
    int? bestDuration;
    int? bestDistance;

    final stabIds = _decodeStringListJson(exRow.stabilizerMuscleIdsJson);
    final secIds = secondaryMuscles.map((m) => m.id).toList();

    for (final row in historyRows) {
      final workoutId = row.read<String>('workout_id');
      final workoutName = row.read<String>('workout_name');
      final startedAt = row.read<int>('started_at_ms');
      final bwSnapshot = row.readNullable<int>('bodyweight_grams_snapshot');
      final effectiveBw = AppDatabase.resolveBodyweightForTimestamp(
        snapshotGrams: bwSnapshot,
        startedAtMs: startedAt,
        measurementsAsc: bwCtx.measurementsAsc,
        profileBwGrams: bwCtx.profileBwGrams,
      );
      final weId = row.read<String>('we_id');
      final setId = row.read<String>('set_id');
      final resModeSnap = row.readNullable<String>('resistance_mode_snapshot');
      final bwBpsSnap = row.readNullable<int>('bodyweight_factor_bps_snapshot');
      final ratioBpsSnap = row.readNullable<int>('resistance_ratio_bps_snapshot');
      final baseGramsSnap =
          row.readNullable<int>('machine_base_weight_grams_snapshot');
      final uniSnapInt = row.readNullable<int>('is_unilateral_snapshot');
      final loadMode = LoadInputMode.fromDb(
        row.readNullable<String>('load_input_mode') ?? 'combined_total',
      );

      final profile = ExerciseCalculationEngine.resolveProfile(
        exerciseId: exRow.id,
        exerciseName: exRow.name,
        equipment: equipmentType,
        exerciseType: exerciseType,
        primaryMuscleId: exRow.primaryMuscleId,
        secondaryMuscleIds: secIds,
        stabilizerMuscleIds: stabIds,
        resistanceModeOverride:
            ResistanceCalculationMode.fromDbOrNull(resModeSnap) ??
            ResistanceCalculationMode.fromDbOrNull(exRow.resistanceMode),
        bodyweightFactorOverride: bwBpsSnap != null
            ? bwBpsSnap / 10000.0
            : (exRow.bodyweightFactorBps != null
                  ? exRow.bodyweightFactorBps! / 10000.0
                  : null),
        resistanceRatioOverride: ratioBpsSnap != null
            ? ratioBpsSnap / 10000.0
            : (exRow.resistanceRatioBps != null
                  ? exRow.resistanceRatioBps! / 10000.0
                  : null),
        machineBaseWeightGramsOverride:
            baseGramsSnap ?? exRow.machineBaseWeightGrams,
        isUnilateralOverride: uniSnapInt == null
            ? exRow.isUnilateral
            : uniSnapInt == 1,
        supportsPerHandPairInputOverride: exRow.supportsPerHandPair,
      );

      final pairMult =
          (loadMode == LoadInputMode.perHand &&
                  profile.supportsPerHandPairInput &&
                  !profile.isUnilateral)
              ? 2
              : 1;

      final sortOrder = row.read<int>('sort_order');
      final setType = SetType.fromDb(row.read<String>('set_type'));
      final weight = row.readNullable<int>('weight_grams');
      final reps = row.readNullable<int>('reps');
      final dur = row.readNullable<int>('duration_seconds');
      final dist = row.readNullable<int>('distance_mm');
      final assist = row.readNullable<int>('assistance_grams');
      final manualEff = row.readNullable<int>('manual_effective_load_grams');

      final calc = ExerciseCalculationEngine.calculateSet(
        profile: profile,
        bodyweightGrams: effectiveBw,
        loadInputMode: loadMode,
        set: WorkoutSetEntity(
          id: setId,
          workoutExerciseId: weId,
          sortOrder: sortOrder,
          setType: setType,
          weightGrams: weight,
          reps: reps,
          durationSeconds: dur,
          distanceMm: dist,
          isCompleted: true,
          assistanceGrams: assist,
          manualEffectiveLoadGrams: manualEff,
        ),
        excludeWarmupsFromWorking: true,
      );

      final isWeightedVolType =
          exerciseType == ExerciseType.weightedReps ||
          profile.resistanceMode ==
              ResistanceCalculationMode.bodyweightPlusExternal;
      final rawExtSetVol = calc.externalLoadGrams * calc.reps;
      final rawEffSetVol =
          (calc.estimatedEffectiveLoadGrams ?? calc.externalLoadGrams) *
          calc.reps;
      final legacySetVol = profile.isDurationBased
          ? 0
          : (profile.dependsOnBodyweight
                ? (rawEffSetVol > rawExtSetVol ? rawEffSetVol : rawExtSetVol)
                : (isWeightedVolType ? rawExtSetVol : 0));
      totalVolume += legacySetVol;
      extWorkingVolume += calc.externalVolumeGramReps;
      estEffectiveVolume += calc.estimatedEffectiveVolumeGramReps;
      bodyweightVolume += calc.bodyweightVolumeGramReps;
      totalIsoDuration += calc.isometricDurationSeconds;
      final setCompletedDur =
          (profile.isDurationBased || exerciseType == ExerciseType.duration)
              ? (dur ?? 0)
              : calc.isometricDurationSeconds;
      totalDurationSec += setCompletedDur;
      totalReps += reps ?? 0;

      final effWeight = weight == null ? null : weight * pairMult;
      if (setType != SetType.warmup) {
        if (!profile.isDurationBased &&
            effWeight != null &&
            effWeight > 0 &&
            (heaviestWeight == null || effWeight > heaviestWeight)) {
          heaviestWeight = effWeight;
        }
        final est = !profile.isDurationBased
            ? UnitConverter.calculateEstimated1RmGrams(
                exerciseType: exerciseType,
                weightGrams: effWeight,
                reps: reps,
              )
            : null;
        if (est != null && (best1Rm == null || est > best1Rm)) {
          best1Rm = est;
        }
        if (legacySetVol > bestSetVolume) {
          bestSetVolume = legacySetVol;
          bestSetWeight = effWeight;
          bestSetReps = reps;
        } else if (bestSetWeight == null &&
            effWeight != null &&
            reps != null &&
            !profile.isDurationBased) {
          bestSetWeight = effWeight;
          bestSetReps = reps;
        } else if (profile.exerciseType.tracksReps &&
            (effWeight == null || effWeight == 0) &&
            (reps ?? 0) > (bestSetReps ?? 0)) {
          bestSetReps = reps;
        }
        if (dur != null &&
            dur > 0 &&
            (bestDuration == null || dur > bestDuration)) {
          bestDuration = dur;
        }
        if (dist != null &&
            dist > 0 &&
            (bestDistance == null || dist > bestDistance)) {
          bestDistance = dist;
        }
      }

      final bucket = grouped.putIfAbsent(
        workoutId,
        () => _MutableHistoryBucket(
          workoutId: workoutId,
          workoutName: workoutName,
          performedAtMs: startedAt,
        ),
      );
      bucket.totalVolume += legacySetVol;
      bucket.extWorkingVolume += calc.externalVolumeGramReps;
      bucket.estEffVolume += calc.estimatedEffectiveVolumeGramReps;
      bucket.bwVolume += calc.bodyweightVolumeGramReps;
      bucket.isoDuration += calc.isometricDurationSeconds;
      bucket.totalDuration += setCompletedDur;
      bucket.totalReps += reps ?? 0;
      if (dur != null &&
          dur > 0 &&
          (bucket.bestDuration == null || dur > bucket.bestDuration!)) {
        bucket.bestDuration = dur;
      }
      bucket.sets.add(
        ExerciseHistorySetItem(
          setOrder: sortOrder,
          setType: setType,
          weightGrams: effWeight,
          reps: reps,
          durationSeconds: dur,
          distanceMm: dist,
        ),
      );
    }

    final history = grouped.values
        .map(
          (b) => ExerciseHistoryEntry(
            workoutId: b.workoutId,
            workoutName: b.workoutName,
            performedAtMs: b.performedAtMs,
            totalVolumeGramReps: b.totalVolume,
            externalWorkingVolumeGramReps: b.extWorkingVolume,
            estimatedEffectiveVolumeGramReps: b.estEffVolume,
            bodyweightVolumeGramReps: b.bwVolume,
            isometricDurationSeconds: b.isoDuration,
            totalDurationSeconds: b.totalDuration,
            bestDurationSeconds: b.bestDuration,
            totalReps: b.totalReps,
            sets: b.sets,
          ),
        )
        .toList();

    return ExerciseDetailEntity(
      exercise: ExerciseEntity(
        id: exRow.id,
        name: exRow.name,
        description: exRow.description,
        equipment: equipmentType,
        primaryMuscleId: exRow.primaryMuscleId,
        exerciseType: exerciseType,
        instructions: exRow.instructions,
        defaultIncrementGrams: exRow.defaultIncrementGrams,
        isCustom: exRow.isCustom,
        isFavorite: exRow.isFavorite,
        createdAtMs: exRow.createdAtMs,
        updatedAtMs: exRow.updatedAtMs,
        archivedAtMs: exRow.archivedAtMs,
        primaryMuscleName: primaryMg.name,
        primaryMuscleSlug: primaryMg.slug,
        secondaryMuscleIds: secIds,
        mediaAssetPath: mediaRow?.assetPath,
        resistanceMode: ResistanceCalculationMode.fromDbOrNull(
          exRow.resistanceMode,
        ),
        bodyweightFactorBps: exRow.bodyweightFactorBps,
        resistanceRatioBps: exRow.resistanceRatioBps,
        machineBaseWeightGrams: exRow.machineBaseWeightGrams,
        isUnilateral: exRow.isUnilateral,
        supportsPerHandPair: exRow.supportsPerHandPair,
        stabilizerMuscleIds: stabIds,
      ),
      secondaryMuscles: secondaryMuscles,
      notes: notes,
      mediaAssetPath: mediaRow?.assetPath,
      totalWorkouts: history.length,
      totalVolumeGramReps: totalVolume,
      externalWorkingVolumeGramReps: extWorkingVolume,
      estimatedEffectiveVolumeGramReps: estEffectiveVolume,
      bodyweightVolumeGramReps: bodyweightVolume,
      isometricDurationSeconds: totalIsoDuration,
      totalDurationSeconds: totalDurationSec,
      totalReps: totalReps,
      heaviestWeightGrams: heaviestWeight,
      bestEstimated1RmGrams: best1Rm,
      bestSetWeightGrams: bestSetWeight,
      bestSetReps: bestSetReps,
      bestDurationSeconds: bestDuration,
      bestDistanceMm: bestDistance,
      history: history,
    );
  }

  @override
  Future<ExerciseEntity> createCustomExercise({
    required String name,
    required String description,
    required EquipmentType equipment,
    required String primaryMuscleId,
    required List<String> secondaryMuscleIds,
    required ExerciseType exerciseType,
    required String instructions,
    int defaultIncrementGrams = 2500,
    String? initialNote,
    String? imagePath,
    ResistanceCalculationMode? resistanceMode,
    int? bodyweightFactorBps,
    int? resistanceRatioBps,
    int? machineBaseWeightGrams,
    bool? isUnilateral,
    bool? supportsPerHandPair,
    List<String> stabilizerMuscleIds = const [],
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('Exercise name cannot be empty.');
    }
    if (defaultIncrementGrams <= 0) {
      throw const ValidationFailure('Progression increment must be positive.');
    }
    final mg = await (_db.select(
      _db.muscleGroups,
    )..where((t) => t.id.equals(primaryMuscleId))).getSingleOrNull();
    if (mg == null) {
      throw const ValidationFailure('Invalid primary muscle group.');
    }

    await _ensureNameIsFree(trimmed);

    final id = _uuid.v4();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final cleanImg = imagePath?.trim();
    final hasImg = cleanImg != null && cleanImg.isNotEmpty;
    final storedAsset = hasImg
        ? cleanImg
        : ExerciseAnimationRegistry.rigUriForExercise(id);

    await _db.transaction(() async {
      await _db
          .into(_db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: id,
              name: trimmed,
              description: Value(description.trim()),
              equipment: equipment.dbValue,
              primaryMuscleId: primaryMuscleId,
              exerciseType: exerciseType.dbValue,
              instructions: Value(instructions.trim()),
              defaultIncrementGrams: Value(defaultIncrementGrams),
              isCustom: const Value(true),
              isFavorite: const Value(false),
              createdAtMs: now,
              updatedAtMs: now,
              resistanceMode: Value(resistanceMode?.dbValue),
              bodyweightFactorBps: Value(bodyweightFactorBps),
              resistanceRatioBps: Value(resistanceRatioBps),
              machineBaseWeightGrams: Value(machineBaseWeightGrams),
              isUnilateral: Value(isUnilateral),
              supportsPerHandPair: Value(supportsPerHandPair),
              stabilizerMuscleIdsJson: Value(
                jsonEncode(
                  stabilizerMuscleIds
                      .where(
                        (s) =>
                            s != primaryMuscleId &&
                            !secondaryMuscleIds.contains(s),
                      )
                      .toSet()
                      .toList(),
                ),
              ),
            ),
          );

      await _db
          .into(_db.exerciseMuscles)
          .insert(
            ExerciseMusclesCompanion.insert(
              exerciseId: id,
              muscleGroupId: primaryMuscleId,
              role: const Value('primary'),
            ),
          );

      for (final sec in secondaryMuscleIds.toSet()) {
        if (sec != primaryMuscleId) {
          await _db
              .into(_db.exerciseMuscles)
              .insert(
                ExerciseMusclesCompanion.insert(
                  exerciseId: id,
                  muscleGroupId: sec,
                  role: const Value('secondary'),
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }
      }

      await _db
          .into(_db.exerciseMedia)
          .insert(
            ExerciseMediaCompanion.insert(
              id: 'media-$id',
              exerciseId: id,
              mediaType: hasImg ? 'custom_image' : 'anatomical_rig',
              assetPath: storedAsset,
              caption: Value('$trimmed visual demonstration'),
              sortOrder: const Value(0),
            ),
          );

      if (initialNote != null && initialNote.trim().isNotEmpty) {
        await _db
            .into(_db.exerciseNotes)
            .insert(
              ExerciseNotesCompanion.insert(
                id: _uuid.v4(),
                exerciseId: id,
                note: initialNote.trim(),
                isPinned: const Value(true),
                createdAtMs: now,
                updatedAtMs: now,
              ),
            );
      }
    });

    final created = ExerciseEntity(
      id: id,
      name: trimmed,
      description: description.trim(),
      equipment: equipment,
      primaryMuscleId: primaryMuscleId,
      exerciseType: exerciseType,
      instructions: instructions.trim(),
      defaultIncrementGrams: defaultIncrementGrams,
      isCustom: true,
      isFavorite: false,
      createdAtMs: now,
      updatedAtMs: now,
      primaryMuscleName: mg.name,
      primaryMuscleSlug: mg.slug,
      secondaryMuscleIds: secondaryMuscleIds
          .where((s) => s != primaryMuscleId)
          .toList(),
      mediaAssetPath: storedAsset,
      resistanceMode: resistanceMode,
      bodyweightFactorBps: bodyweightFactorBps,
      resistanceRatioBps: resistanceRatioBps,
      machineBaseWeightGrams: machineBaseWeightGrams,
      isUnilateral: isUnilateral,
      supportsPerHandPair: supportsPerHandPair,
      stabilizerMuscleIds: stabilizerMuscleIds,
    );
    await _queueForCloud();
    return created;
  }

  Future<void> _ensureNameIsFree(String name) async {
    // Sync can bring the same name from two devices, so there may be several.
    final taken =
        await (_db.select(_db.exercises)
              ..where(
                (t) =>
                    t.name.lower().equals(name.toLowerCase()) &
                    t.archivedAtMs.isNull(),
              )
              ..limit(1))
            .get();
    if (taken.isNotEmpty) {
      throw ValidationFailure('An exercise named "$name" already exists.');
    }
  }

  @override
  Future<ExerciseEntity> updateCustomExercise({
    required String exerciseId,
    required String name,
    required String description,
    required EquipmentType equipment,
    required String primaryMuscleId,
    required List<String> secondaryMuscleIds,
    required ExerciseType exerciseType,
    required String instructions,
    int defaultIncrementGrams = 2500,
    String? imagePath,
    bool clearImage = false,
    ResistanceCalculationMode? resistanceMode,
    int? bodyweightFactorBps,
    int? resistanceRatioBps,
    int? machineBaseWeightGrams,
    bool? isUnilateral,
    bool? supportsPerHandPair,
    List<String> stabilizerMuscleIds = const [],
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('Exercise name cannot be empty.');
    }
    final existing = await (_db.select(
      _db.exercises,
    )..where((t) => t.id.equals(exerciseId))).getSingleOrNull();
    if (existing == null) {
      throw NotFoundFailure('Exercise not found: $exerciseId');
    }
    if (!existing.isCustom) {
      throw const ValidationFailure(
        'Built-in catalog exercises cannot be overwritten; create a custom exercise instead.',
      );
    }
    if (trimmed.toLowerCase() != existing.name.toLowerCase()) {
      await _ensureNameIsFree(trimmed);
    }

    final mg = await (_db.select(
      _db.muscleGroups,
    )..where((t) => t.id.equals(primaryMuscleId))).getSingleOrNull();
    if (mg == null) {
      throw const ValidationFailure('Invalid primary muscle group.');
    }

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
      await (_db.update(
        _db.exercises,
      )..where((t) => t.id.equals(exerciseId))).write(
        ExercisesCompanion(
          name: Value(trimmed),
          description: Value(description.trim()),
          equipment: Value(equipment.dbValue),
          primaryMuscleId: Value(primaryMuscleId),
          exerciseType: Value(exerciseType.dbValue),
          instructions: Value(instructions.trim()),
          defaultIncrementGrams: Value(defaultIncrementGrams),
          resistanceMode: Value(resistanceMode?.dbValue),
          bodyweightFactorBps: Value(bodyweightFactorBps),
          resistanceRatioBps: Value(resistanceRatioBps),
          machineBaseWeightGrams: Value(machineBaseWeightGrams),
          isUnilateral: Value(isUnilateral),
          supportsPerHandPair: Value(supportsPerHandPair),
          stabilizerMuscleIdsJson: Value(
            jsonEncode(
              stabilizerMuscleIds
                  .where(
                    (s) =>
                        s != primaryMuscleId && !secondaryMuscleIds.contains(s),
                  )
                  .toSet()
                  .toList(),
            ),
          ),
          updatedAtMs: Value(now),
        ),
      );

      await (_db.delete(
        _db.exerciseMuscles,
      )..where((t) => t.exerciseId.equals(exerciseId))).go();

      await _db
          .into(_db.exerciseMuscles)
          .insert(
            ExerciseMusclesCompanion.insert(
              exerciseId: exerciseId,
              muscleGroupId: primaryMuscleId,
              role: const Value('primary'),
            ),
          );
      for (final sec in secondaryMuscleIds.toSet()) {
        if (sec != primaryMuscleId) {
          await _db
              .into(_db.exerciseMuscles)
              .insert(
                ExerciseMusclesCompanion.insert(
                  exerciseId: exerciseId,
                  muscleGroupId: sec,
                  role: const Value('secondary'),
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }
      }

      if (clearImage) {
        await _db
            .into(_db.exerciseMedia)
            .insertOnConflictUpdate(
              ExerciseMediaCompanion.insert(
                id: 'media-$exerciseId',
                exerciseId: exerciseId,
                mediaType: 'anatomical_rig',
                assetPath: ExerciseAnimationRegistry.rigUriForExercise(
                  exerciseId,
                ),
                caption: Value('$trimmed form guide'),
                sortOrder: const Value(0),
              ),
            );
      } else if (imagePath != null && imagePath.trim().isNotEmpty) {
        await _db
            .into(_db.exerciseMedia)
            .insertOnConflictUpdate(
              ExerciseMediaCompanion.insert(
                id: 'media-$exerciseId',
                exerciseId: exerciseId,
                mediaType: 'custom_image',
                assetPath: imagePath.trim(),
                caption: Value('$trimmed visual demonstration'),
                sortOrder: const Value(0),
              ),
            );
      }
    });

    final mediaRow =
        await (_db.select(_db.exerciseMedia)
              ..where((t) => t.exerciseId.equals(exerciseId))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])
              ..limit(1))
            .getSingleOrNull();

    final updated = ExerciseEntity(
      id: exerciseId,
      name: trimmed,
      description: description.trim(),
      equipment: equipment,
      primaryMuscleId: primaryMuscleId,
      exerciseType: exerciseType,
      instructions: instructions.trim(),
      defaultIncrementGrams: defaultIncrementGrams,
      isCustom: true,
      isFavorite: existing.isFavorite,
      createdAtMs: existing.createdAtMs,
      updatedAtMs: now,
      archivedAtMs: existing.archivedAtMs,
      primaryMuscleName: mg.name,
      primaryMuscleSlug: mg.slug,
      secondaryMuscleIds: secondaryMuscleIds
          .where((s) => s != primaryMuscleId)
          .toList(),
      mediaAssetPath: mediaRow?.assetPath,
      resistanceMode: resistanceMode,
      bodyweightFactorBps: bodyweightFactorBps,
      resistanceRatioBps: resistanceRatioBps,
      machineBaseWeightGrams: machineBaseWeightGrams,
      isUnilateral: isUnilateral,
      supportsPerHandPair: supportsPerHandPair,
      stabilizerMuscleIds: stabilizerMuscleIds,
    );
    await _queueForCloud();
    return updated;
  }

  @override
  Future<void> updateExerciseCalculationConfig({
    required String exerciseId,
    ResistanceCalculationMode? resistanceMode,
    int? bodyweightFactorBps,
    int? resistanceRatioBps,
    int? machineBaseWeightGrams,
    bool? isUnilateral,
    bool? supportsPerHandPair,
  }) async {
    final existing = await (_db.select(
      _db.exercises,
    )..where((t) => t.id.equals(exerciseId))).getSingleOrNull();
    if (existing == null) {
      throw NotFoundFailure('Exercise not found: $exerciseId');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(
      _db.exercises,
    )..where((t) => t.id.equals(exerciseId))).write(
      ExercisesCompanion(
        resistanceMode: resistanceMode != null
            ? Value(resistanceMode.dbValue)
            : const Value.absent(),
        bodyweightFactorBps: Value(bodyweightFactorBps),
        resistanceRatioBps: Value(resistanceRatioBps),
        machineBaseWeightGrams: Value(machineBaseWeightGrams),
        isUnilateral: isUnilateral != null
            ? Value(isUnilateral)
            : const Value.absent(),
        supportsPerHandPair: supportsPerHandPair != null
            ? Value(supportsPerHandPair)
            : const Value.absent(),
        updatedAtMs: Value(now),
      ),
    );
  }

  /// The full record is read from the tables, so nothing about it can be left out.
  Future<void> _queueForCloud() async {
    final session = await (_db.select(_db.authSessions)
          ..where((t) => t.id.equals(AppDatabase.currentSessionId)))
        .getSingleOrNull();
    final owner = session?.userId ?? await _db.getLastActiveUserId();
    if (owner != null && owner.isNotEmpty) await CloudRecordSync(_db).queueChanges(owner);
  }

  @override
  Future<void> toggleFavorite(String exerciseId) async {
    final row = await (_db.select(
      _db.exercises,
    )..where((t) => t.id.equals(exerciseId))).getSingleOrNull();
    if (row == null) return;
    await (_db.update(
      _db.exercises,
    )..where((t) => t.id.equals(exerciseId))).write(
      ExercisesCompanion(
        isFavorite: Value(!row.isFavorite),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<void> archiveExercise(String exerciseId) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(
      _db.exercises,
    )..where((t) => t.id.equals(exerciseId))).write(
      ExercisesCompanion(archivedAtMs: Value(now), updatedAtMs: Value(now)),
    );
  }

  @override
  Future<void> unarchiveExercise(String exerciseId) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(
      _db.exercises,
    )..where((t) => t.id.equals(exerciseId))).write(
      ExercisesCompanion(
        archivedAtMs: const Value(null),
        updatedAtMs: Value(now),
      ),
    );
  }

  @override
  Future<void> addExerciseNote({
    required String exerciseId,
    required String note,
    bool isPinned = false,
  }) async {
    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('Note cannot be empty.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.exerciseNotes)
        .insert(
          ExerciseNotesCompanion.insert(
            id: _uuid.v4(),
            exerciseId: exerciseId,
            note: trimmed,
            isPinned: Value(isPinned),
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
  }

  @override
  Future<void> togglePinExerciseNote(String noteId) async {
    final row = await (_db.select(
      _db.exerciseNotes,
    )..where((t) => t.id.equals(noteId))).getSingleOrNull();
    if (row == null) return;
    await (_db.update(
      _db.exerciseNotes,
    )..where((t) => t.id.equals(noteId))).write(
      ExerciseNotesCompanion(
        isPinned: Value(!row.isPinned),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<void> deleteExerciseNote(String noteId) async {
    await (_db.delete(
      _db.exerciseNotes,
    )..where((t) => t.id.equals(noteId))).go();
  }
}

class _MutableHistoryBucket {
  _MutableHistoryBucket({
    required this.workoutId,
    required this.workoutName,
    required this.performedAtMs,
  });

  final String workoutId;
  final String workoutName;
  final int performedAtMs;
  int totalVolume = 0;
  int extWorkingVolume = 0;
  int estEffVolume = 0;
  int bwVolume = 0;
  int isoDuration = 0;
  int totalDuration = 0;
  int? bestDuration;
  int totalReps = 0;
  final List<ExerciseHistorySetItem> sets = [];
}
