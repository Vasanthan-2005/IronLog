import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/widgets/anatomical_3d_viewer.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

/// Repository-level analytics, volume attribution & progression aggregation engine
/// powered directly by [ExerciseCalculationEngine].
class AnalyticsService {
  AnalyticsService(this._db);

  final AppDatabase _db;

  /// Emits a new value when something changes that statistics are made of: finished workouts,
  /// records, the exercises or the body weight. The sets of a workout under way do not count, so
  /// logging a set never starts a calculation over the whole history.
  Stream<int> watchTrainingRevision() => _db
      .customSelect(
        '''
      SELECT
        (SELECT COUNT(*) || ':' || COALESCE(MAX(updated_at_ms), 0) || ':' ||
                COALESCE(SUM(started_at_ms / 1000 + duration_seconds), 0) || ':' ||
                COALESCE(SUM(updated_at_ms / 1000), 0)
           FROM workouts WHERE status = 'completed') AS workouts,
        (SELECT COUNT(*) || ':' || COALESCE(MAX(created_at_ms), 0) || ':' ||
                COALESCE(SUM(value_primary), 0) FROM personal_records) AS records,
        (SELECT COUNT(*) || ':' || COALESCE(MAX(updated_at_ms), 0) FROM exercises) AS exercises,
        (SELECT COUNT(*) || ':' || COALESCE(SUM(body_weight_grams), 0) || ':' ||
                COALESCE(SUM(measured_at_ms / 1000), 0) FROM body_measurements) AS measurements,
        (SELECT COALESCE(MAX(current_weight_grams), 0) FROM user_profiles) AS body_weight;
      ''',
        readsFrom: {
          _db.workouts,
          _db.personalRecords,
          _db.exercises,
          _db.bodyMeasurements,
          _db.userProfiles,
        },
      )
      .watchSingle()
      .map((row) => Object.hashAll(row.data.values))
      .distinct();

  /// Every finished workout with what the statistics add up, the oldest first. Volumes and sets
  /// come from the same calculation as in the history and on the exercise pages.
  Future<List<TrainingSession>> loadTrainingSessions() async {
    final completed = _db.workouts.status.equals(WorkoutStatus.completed.dbValue);
    final references = await _loadReferences();
    final workoutRows =
        await (_db.select(_db.workouts)
              ..where((t) => t.status.equals(WorkoutStatus.completed.dbValue))
              ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]))
            .get();
    if (workoutRows.isEmpty) return const [];

    final exercisesByWorkout = <String, List<WorkoutExercise>>{};
    final exerciseRows =
        await (_db.select(_db.workoutExercises).join([
                innerJoin(
                  _db.workouts,
                  _db.workouts.id.equalsExp(_db.workoutExercises.workoutId),
                  useColumns: false,
                ),
              ])
              ..where(completed)
              ..orderBy([OrderingTerm.asc(_db.workoutExercises.sortOrder)]))
            .get();
    for (final row in exerciseRows) {
      final we = row.readTable(_db.workoutExercises);
      exercisesByWorkout.putIfAbsent(we.workoutId, () => []).add(we);
    }

    final setsByExercise = <String, List<WorkoutSet>>{};
    final setRows =
        await (_db.select(_db.workoutSets).join([
                innerJoin(
                  _db.workoutExercises,
                  _db.workoutExercises.id.equalsExp(_db.workoutSets.workoutExerciseId),
                  useColumns: false,
                ),
                innerJoin(
                  _db.workouts,
                  _db.workouts.id.equalsExp(_db.workoutExercises.workoutId),
                  useColumns: false,
                ),
              ])
              ..where(completed & _db.workoutSets.isCompleted.equals(true))
              ..orderBy([OrderingTerm.asc(_db.workoutSets.sortOrder)]))
            .get();
    for (final row in setRows) {
      final set = row.readTable(_db.workoutSets);
      setsByExercise.putIfAbsent(set.workoutExerciseId, () => []).add(set);
    }

    final bodyWeight = await _db.loadBodyweightFallbackContext();
    return [
      for (final w in workoutRows)
        TrainingSession(
          id: w.id,
          name: w.name,
          startedAt: DateTime.fromMillisecondsSinceEpoch(w.startedAtMs),
          durationSeconds: w.durationSeconds,
          exercises: [
            for (final we in exercisesByWorkout[w.id] ?? const <WorkoutExercise>[])
              if (setsByExercise[we.id] case final sets?)
                _sessionExercise(
                  we,
                  sets,
                  references.profileOf(we),
                  AppDatabase.resolveBodyweightForTimestamp(
                    snapshotGrams: w.bodyweightGramsSnapshot,
                    startedAtMs: w.startedAtMs,
                    measurementsAsc: bodyWeight.measurementsAsc,
                    profileBwGrams: bodyWeight.profileBwGrams,
                  ),
                ),
          ],
        ),
    ];
  }

  SessionExercise _sessionExercise(
    WorkoutExercise we,
    List<WorkoutSet> sets,
    ExerciseCalculationProfile profile,
    int? bodyweightGrams,
  ) {
    final summary = ExerciseCalculationEngine.calculateWorkoutExercise(
      profile: profile,
      sets: sets.map(_setEntity).toList(),
      bodyweightGrams: bodyweightGrams,
      loadInputMode: LoadInputMode.fromDb(we.loadInputMode),
      excludeWarmupsFromWorking: true,
    );
    return SessionExercise(
      exerciseId: we.exerciseId,
      name: we.exerciseNameSnapshot,
      equipment: EquipmentType.fromDb(we.equipmentSnapshot),
      primaryMuscleId: profile.primaryMuscleId,
      completedSets: summary.completedSetCount,
      workingSets: summary.workingSetCount,
      reps: summary.totalReps,
      volumeGramReps: summary.combinedDisplayVolumeGramReps,
      setsByMuscle: summary.workingSetCount <= 0
          ? const {}
          : {
              for (final c in profile.contributions)
                if (c.setCredit > 0) c.muscleId: summary.totalWorkingSetCredit * c.setCredit,
            },
    );
  }

  static WorkoutSetEntity _setEntity(WorkoutSet s) => WorkoutSetEntity(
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
  );

  /// Every personal record that was ever set, the latest first.
  Future<List<RecentPersonalRecord>> loadPersonalRecords() async {
    final rows = await _db.customSelect('''
      SELECT
        pr.id,
        pr.exercise_id,
        COALESCE(e.name, pr.exercise_id) AS exercise_name,
        pr.record_type,
        pr.value_primary,
        pr.value_secondary,
        pr.achieved_at_ms
      FROM personal_records pr
      LEFT JOIN exercises e ON e.id = pr.exercise_id
      ORDER BY pr.achieved_at_ms DESC, pr.created_at_ms DESC;
      ''').get();
    return rows.map(_recordOf).toList();
  }

  static RecentPersonalRecord _recordOf(QueryRow r) => RecentPersonalRecord(
    id: r.read<String>('id'),
    exerciseId: r.read<String>('exercise_id'),
    exerciseName: r.read<String>('exercise_name'),
    recordType: PersonalRecordType.fromDb(r.read<String>('record_type')),
    valuePrimary: r.read<int>('value_primary'),
    valueSecondary: r.readNullable<int>('value_secondary'),
    achievedAtMs: r.read<int>('achieved_at_ms'),
  );

  Future<_References> _loadReferences() async => _References(
    muscleGroups: await _db.select(_db.muscleGroups).get(),
    exercises: await _db.select(_db.exercises).get(),
    links: await _db.select(_db.exerciseMuscles).get(),
  );

  Future<TrainingDashboardStats> getDashboardStatsFiltered(
    AnalyticsFilter filter, {
    int weekStartDay = 7,
    int weekOffset = 0,
    DateTime? nowOverride,
  }) {
    return getDashboardStats(
      range: filter.range,
      todayOnly: filter.todayOnly,
      customStartMs: filter.customStartMs,
      customEndMs: filter.customEndMs,
      weekStartDay: weekStartDay,
      weekOffset: weekOffset,
      nowOverride: nowOverride,
      exerciseId: filter.exerciseId,
      muscleGroupId: filter.muscleGroupId,
      equipment: filter.equipment,
    );
  }

  Future<TrainingDashboardStats> getDashboardStats({
    required TimeFilterRange range,
    bool todayOnly = false,
    int? customStartMs,
    int? customEndMs,
    int weekStartDay = 7,
    int weekOffset = 0,
    DateTime? nowOverride,
    String? exerciseId,
    String? muscleGroupId,
    EquipmentType? equipment,
  }) async {
    final now = nowOverride ?? DateTime.now();
    final nowMs = now.toUtc().millisecondsSinceEpoch;
    final shiftedWeekStart = addPeriods(TrainingPeriod.week, _startOfWeek(now, weekStartDay), weekOffset);
    final weekStartMs = shiftedWeekStart.millisecondsSinceEpoch;
    final weekEndMs = addPeriods(TrainingPeriod.week, shiftedWeekStart, 1).millisecondsSinceEpoch - 1;
    final prevWeekStartMs = addPeriods(TrainingPeriod.week, shiftedWeekStart, -1).millisecondsSinceEpoch;
    final prevWeekEndMs = weekStartMs - 1;

    int? startMs;
    int? endMs;
    if (todayOnly) {
      startMs = DateTime(now.year, now.month, now.day)
          .toUtc()
          .millisecondsSinceEpoch;
      endMs = nowMs;
    } else if (range == TimeFilterRange.custom) {
      startMs = customStartMs;
      endMs = customEndMs;
    } else if (range == TimeFilterRange.sevenDays) {
      // Calendar-week boundary in user's local timezone so muscle activation resets cleanly each week.
      startMs = weekStartMs;
      endMs = weekOffset == 0 ? nowMs : weekEndMs;
    } else if (range.days != null) {
      startMs = now
          .subtract(Duration(days: range.days!))
          .toUtc()
          .millisecondsSinceEpoch;
      endMs = nowMs;
    }

    final hasEntityFilter =
        exerciseId != null || muscleGroupId != null || equipment != null;

    // 1. Load reference metadata (muscle groups, exercise calculation configs, links).
    final references = await _loadReferences();
    final mgRows = references.muscleGroups;
    final mgById = references.muscleGroupById;

    // 2. Fetch all completed workouts and compute exact bounds / 7d / prev-period windows in one pass.
    final workoutRows =
        await (_db.select(_db.workouts)
              ..where((t) => t.status.equals(WorkoutStatus.completed.dbValue))
              ..orderBy([(t) => OrderingTerm.asc(t.startedAtMs)]))
            .get();

    final startOfWeekMs = weekStartMs;

    int? prevStartMs;
    int? prevEndMs;
    if (range == TimeFilterRange.sevenDays && !todayOnly && customStartMs == null) {
      prevStartMs = prevWeekStartMs;
      prevEndMs = prevWeekEndMs;
    } else if (startMs != null && endMs != null && endMs > startMs) {
      final span = endMs - startMs;
      prevStartMs = startMs - span;
      prevEndMs = startMs - 1;
    }

    final workoutIdsNeeded = <String>{};
    for (final w in workoutRows) {
      final inSelected =
          (startMs == null || w.startedAtMs >= startMs) &&
          (endMs == null || w.startedAtMs <= endMs);
      final inWeek = w.startedAtMs >= startOfWeekMs && w.startedAtMs <= weekEndMs;
      final inPrevWeek =
          w.startedAtMs >= prevWeekStartMs && w.startedAtMs <= prevWeekEndMs;
      final inPrevPeriod =
          prevStartMs != null &&
          prevEndMs != null &&
          w.startedAtMs >= prevStartMs &&
          w.startedAtMs <= prevEndMs;
      if (inSelected || inWeek || inPrevPeriod || inPrevWeek) {
        workoutIdsNeeded.add(w.id);
      }
    }

    final weByWorkout = <String, List<WorkoutExercise>>{};
    final setsByWe = <String, List<WorkoutSet>>{};
    if (workoutIdsNeeded.isNotEmpty) {
      final weRows =
          await (_db.select(_db.workoutExercises)
                ..where((t) => t.workoutId.isIn(workoutIdsNeeded))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();
      final weIds = weRows.map((e) => e.id).toList();
      for (final we in weRows) {
        weByWorkout.putIfAbsent(we.workoutId, () => []).add(we);
      }
      if (weIds.isNotEmpty) {
        final setRows =
            await (_db.select(_db.workoutSets)
                  ..where((t) => t.workoutExerciseId.isIn(weIds))
                  ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
                .get();
        for (final s in setRows) {
          setsByWe.putIfAbsent(s.workoutExerciseId, () => []).add(s);
        }
      }
    }

    bool matchesEntityFilter(
      WorkoutExercise we,
      ExerciseCalculationProfile profile,
    ) {
      if (exerciseId != null && we.exerciseId != exerciseId) return false;
      if (equipment != null &&
          EquipmentType.fromDb(we.equipmentSnapshot) != equipment) {
        return false;
      }
      if (muscleGroupId != null) {
        final hitsPrimary = profile.primaryMuscleId == muscleGroupId;
        final hitsSecondary = profile.secondaryMuscleIds.contains(muscleGroupId);
        if (!hitsPrimary && !hitsSecondary) return false;
      }
      return true;
    }

    // 3. Accumulate selected period, rolling 7d weekly, current calendar week & previous period.
    var matchedWorkoutCount = 0;
    var sumDurationSeconds = 0;
    var totalCompletedSets = 0;
    var totalReps = 0;
    var totalLegacyVolume = 0;
    var totalExtWorkingVolume = 0;
    var totalEstEffectiveVolume = 0;
    var totalBodyweightVolume = 0;
    var totalIsometricDurationSec = 0;
    var totalIsometricSetCount = 0;
    var totalDurationVolumeSec = 0;
    var totalDurationExSetCount = 0;
    var hasUnresolvedBodyweight = false;
    final bwCtx = await _db.loadBodyweightFallbackContext();

    var weekWorkoutCount = 0;
    var weekDurationSeconds = 0;
    var weekVolume = 0;
    var weekEstEffVolume = 0;
    var weekWorkingSets = 0;

    var prevPeriodWorkouts = 0;
    var prevPeriodVolume = 0;
    var prevPeriodSets = 0;
    var prevPeriodReps = 0;
    final prevMgVolById = <String, int>{};

    final volumeSeries = <AnalyticsTimePoint>[];
    final estEffVolumeSeries = <AnalyticsTimePoint>[];
    final isometricDurationSeries = <AnalyticsTimePoint>[];
    final setsSeries = <AnalyticsTimePoint>[];
    final repsSeries = <AnalyticsTimePoint>[];
    final durationSeries = <AnalyticsTimePoint>[];
    final freqByWeekStartMs = <int, int>{};

    final periodMuscleAccum = <String, _PeriodMuscleBucket>{};
    final weeklyMuscleAccum = <String, _PeriodMuscleBucket>{};
    final exAccum = <String, _ExerciseAccumBucket>{};
    final anatomyInputs = <AnatomyExerciseInput>[];
    final parentAccum = <String, _MutableMuscleAccum>{};
    final subAccum = <String, _MutableMuscleAccum>{};
    final allStreakTimestamps = <int>[];

    for (final w in workoutRows) {
      final weList = weByWorkout[w.id] ?? const <WorkoutExercise>[];
      final matchingWe = <({WorkoutExercise we, ExerciseCalculationProfile profile})>[];
      for (final we in weList) {
        final prof = references.profileOf(we);
        if (matchesEntityFilter(we, prof)) {
          matchingWe.add((we: we, profile: prof));
        }
      }

      if (!hasEntityFilter || matchingWe.isNotEmpty) {
        allStreakTimestamps.add(w.startedAtMs);
      }

      if (!workoutIdsNeeded.contains(w.id)) continue;

      final inSelected =
          (startMs == null || w.startedAtMs >= startMs) &&
          (endMs == null || w.startedAtMs <= endMs);
      final inWeek = w.startedAtMs >= startOfWeekMs && w.startedAtMs <= weekEndMs;
      final inPrevPeriod =
          prevStartMs != null &&
          prevEndMs != null &&
          w.startedAtMs >= prevStartMs &&
          w.startedAtMs <= prevEndMs;

      if (hasEntityFilter && matchingWe.isEmpty) continue;

      var wCompletedSets = 0;
      var wWorkingSets = 0;
      var wReps = 0;
      var wLegacyVol = 0;
      var wExtWorkingVol = 0;
      var wEstEffVol = 0;
      var wBwVol = 0;
      var wIsoDuration = 0;
      var wIsoSets = 0;
      var wDurVolSec = 0;
      var wDurExSets = 0;
      final effectiveBw = AppDatabase.resolveBodyweightForTimestamp(
        snapshotGrams: w.bodyweightGramsSnapshot,
        startedAtMs: w.startedAtMs,
        measurementsAsc: bwCtx.measurementsAsc,
        profileBwGrams: bwCtx.profileBwGrams,
      );

      for (final pair in matchingWe) {
        final we = pair.we;
        final prof = pair.profile;
        final rawSets = setsByWe[we.id] ?? const <WorkoutSet>[];
        final setEntities = rawSets.map(_setEntity).toList();

        final exSummary = ExerciseCalculationEngine.calculateWorkoutExercise(
          profile: prof,
          sets: setEntities,
          bodyweightGrams: effectiveBw,
          loadInputMode: LoadInputMode.fromDb(we.loadInputMode),
          excludeWarmupsFromWorking: true,
        );

        final exType = ExerciseType.fromDb(we.exerciseTypeSnapshot);
        final legacyExVol = exSummary.combinedDisplayVolumeGramReps;

        wCompletedSets += exSummary.completedSetCount;
        wWorkingSets += exSummary.workingSetCount;
        wReps += exSummary.totalReps;
        wLegacyVol += legacyExVol;
        wExtWorkingVol += exSummary.externalVolumeGramReps;
        wEstEffVol += exSummary.estimatedEffectiveVolumeGramReps;
        wBwVol += exSummary.bodyweightVolumeGramReps;
        wIsoDuration += exSummary.isometricDurationSeconds;
        wIsoSets += exSummary.isometricSetCount;
        if (prof.isDurationBased) {
          wDurVolSec += exSummary.totalDurationSeconds;
          wDurExSets += exSummary.completedSetCount;
        }

        if (inSelected && exSummary.hasUnresolvedBodyweight) {
          hasUnresolvedBodyweight = true;
        }

        // Accumulate muscle credits (direct 1.0, indirect 0.5, stabilizer exposure without double-counting).
        void addMuscleBucket(
          Map<String, _PeriodMuscleBucket> target,
          String workoutId,
        ) {
          if (exSummary.workingSetCount <= 0) return;
          for (final c in prof.contributions) {
            final bucket = target.putIfAbsent(
              c.muscleId,
              () => _PeriodMuscleBucket(muscleId: c.muscleId),
            );
            switch (c.role) {
              case MuscleContributionRole.primary:
                bucket.sessionIds.add(workoutId);
                bucket.primarySets += exSummary.workingSetCount;
                bucket.directSets +=
                    exSummary.totalWorkingSetCredit * c.setCredit;
                bucket.externalVol +=
                    (legacyExVol > 0 ? legacyExVol : exSummary.externalVolumeGramReps);
                bucket.estEffVol += exSummary.estimatedEffectiveVolumeGramReps;
                bucket.isometricSeconds += exSummary.isometricDurationSeconds;
              case MuscleContributionRole.secondary:
                bucket.indirectSets +=
                    exSummary.totalWorkingSetCredit * c.setCredit;
                bucket.estEffVol +=
                    (exSummary.estimatedEffectiveVolumeGramReps * c.volumeCredit)
                        .round();
              case MuscleContributionRole.stabilizer:
                bucket.stabilizerExposures += exSummary.workingSetCount;
            }
          }
        }

        if (inSelected) {
          addMuscleBucket(periodMuscleAccum, w.id);

          final exBucket = exAccum.putIfAbsent(
            we.exerciseId,
            () => _ExerciseAccumBucket(
              exerciseId: we.exerciseId,
              exerciseName: we.exerciseNameSnapshot,
              equipment: EquipmentType.fromDb(we.equipmentSnapshot),
              exerciseType: exType,
              muscleSlug: mgById[we.primaryMuscleIdSnapshot]?.slug ?? '',
              resistanceMode: prof.resistanceMode,
              isUnilateral: prof.isUnilateral,
            ),
          );
          exBucket.workoutIds.add(w.id);
          exBucket.setCount += exSummary.completedSetCount;
          exBucket.legacyVol += legacyExVol;
          exBucket.estEffVol += exSummary.estimatedEffectiveVolumeGramReps;
          exBucket.bwVol += exSummary.bodyweightVolumeGramReps;
          exBucket.isoDuration += exSummary.isometricDurationSeconds;
          if (prof.isDurationBased) {
            exBucket.totalDurationSec += exSummary.totalDurationSeconds;
            if (exSummary.bestDurationSeconds >
                (exBucket.bestDurationSec ?? 0)) {
              exBucket.bestDurationSec = exSummary.bestDurationSeconds;
            }
          }
          exBucket.totalReps += exSummary.totalReps;
          if (exSummary.peakExternalLoadGrams > exBucket.bestExternalLoad) {
            exBucket.bestExternalLoad = exSummary.peakExternalLoadGrams;
          }
          if (exSummary.peakEstimatedEffectiveLoadGrams != null &&
              (exBucket.bestEffectiveLoad == null ||
                  exSummary.peakEstimatedEffectiveLoadGrams! >
                      exBucket.bestEffectiveLoad!)) {
            exBucket.bestEffectiveLoad =
                exSummary.peakEstimatedEffectiveLoadGrams;
          }
          if (exSummary.completedSetCount > 0) {
            exBucket.sessionSnapshots.add(
              _ExSessionPerf(
                startedAtMs: w.startedAtMs,
                peakWeightGrams: exSummary.peakExternalLoadGrams,
                peakEffGrams: exSummary.peakEstimatedEffectiveLoadGrams ?? 0,
                totalReps: exSummary.totalReps,
                totalDurationSec: exSummary.totalDurationSeconds > 0
                    ? exSummary.totalDurationSeconds
                    : exSummary.isometricDurationSeconds,
                minAssistanceGrams: setEntities
                    .where((s) => s.isCompleted && s.setType.isWorkingSet)
                    .map((s) => s.assistanceGrams ?? s.weightGrams ?? 0)
                    .fold<int?>(
                      null,
                      (prev, val) => prev == null || val < prev ? val : prev,
                    ),
              ),
            );
          }

          if (exSummary.completedSetCount > 0) {
            final primSlug = AnatomyCatalog.normalizeParentSlug(
              mgById[we.primaryMuscleIdSnapshot]?.slug ?? '',
            );
            final secSlugs = prof.secondaryMuscleIds
                .map((id) => mgById[id]?.slug ?? '')
                .where((s) => s.isNotEmpty)
                .map(AnatomyCatalog.normalizeParentSlug)
                .toList();
            final anatVol = exSummary.estimatedEffectiveVolumeGramReps > 0
                ? exSummary.estimatedEffectiveVolumeGramReps
                : legacyExVol;

            anatomyInputs.add(
              AnatomyExerciseInput(
                exerciseId: we.exerciseId,
                exerciseName: we.exerciseNameSnapshot,
                equipment: prof.equipment,
                primaryMuscleSlug: primSlug,
                secondaryMuscleSlugs: secSlugs,
                completedSets: exSummary.completedSetCount,
                totalVolumeGramReps: anatVol,
              ),
            );

            void recordAccum(
              Map<String, _MutableMuscleAccum> targetMap,
              String key, {
              required bool isPrimary,
            }) {
              if (key.isEmpty) return;
              final acc = targetMap.putIfAbsent(
                key,
                () => _MutableMuscleAccum(),
              );
              acc.exerciseIds.add(we.exerciseId);
              acc.workoutIds.add(w.id);
              if (isPrimary) {
                acc.primarySets += exSummary.completedSetCount;
              } else {
                acc.secondarySets += exSummary.completedSetCount;
              }
              acc.totalVolumeGramReps +=
                  isPrimary ? anatVol : (anatVol * 0.5).round();
              if (w.startedAtMs > acc.lastTrainedMs) {
                acc.lastTrainedMs = w.startedAtMs;
              }
              if (w.startedAtMs >= startOfWeekMs && w.startedAtMs <= weekEndMs) {
                acc.recent7dSets += exSummary.completedSetCount;
              }
              if (w.startedAtMs >= prevWeekStartMs &&
                  w.startedAtMs <= prevWeekEndMs) {
                acc.prev7dSets += exSummary.completedSetCount;
              }
            }

            recordAccum(parentAccum, primSlug, isPrimary: true);
            for (final sec in secSlugs) {
              if (sec != primSlug) {
                recordAccum(parentAccum, sec, isPrimary: false);
              }
            }
            final primarySubWeights = AnatomyCatalog.subMuscleWeightsForExercise(
              exerciseName: we.exerciseNameSnapshot,
              muscleSlug: primSlug,
              isPrimary: true,
            );
            for (final subEntry in primarySubWeights.entries) {
              recordAccum(
                subAccum,
                subEntry.key,
                isPrimary: true,
              );
            }
            for (final sec in secSlugs) {
              if (sec == primSlug) continue;
              final secSubWeights = AnatomyCatalog.subMuscleWeightsForExercise(
                exerciseName: we.exerciseNameSnapshot,
                muscleSlug: sec,
                isPrimary: false,
              );
              for (final subEntry in secSubWeights.entries) {
                recordAccum(
                  subAccum,
                  subEntry.key,
                  isPrimary: false,
                );
              }
            }
          }
        }

        if (w.startedAtMs >= startOfWeekMs && w.startedAtMs <= weekEndMs) {
          addMuscleBucket(weeklyMuscleAccum, w.id);
        }

        if (inPrevPeriod) {
          prevMgVolById[prof.primaryMuscleId] =
              (prevMgVolById[prof.primaryMuscleId] ?? 0) + legacyExVol;
        }
      }

      if (inSelected) {
        matchedWorkoutCount++;
        sumDurationSeconds += w.durationSeconds;
        totalCompletedSets += wCompletedSets;
        totalReps += wReps;
        totalLegacyVolume += wLegacyVol;
        totalExtWorkingVolume += wExtWorkingVol;
        totalEstEffectiveVolume += wEstEffVol;
        totalBodyweightVolume += wBwVol;
        totalIsometricDurationSec += wIsoDuration;
        totalIsometricSetCount += wIsoSets;
        totalDurationVolumeSec += wDurVolSec;
        totalDurationExSetCount += wDurExSets;

        volumeSeries.add(
          AnalyticsTimePoint(
            timestampMs: w.startedAtMs,
            value: wLegacyVol,
            label: w.name,
          ),
        );
        estEffVolumeSeries.add(
          AnalyticsTimePoint(
            timestampMs: w.startedAtMs,
            value: wEstEffVol,
            label: w.name,
          ),
        );
        isometricDurationSeries.add(
          AnalyticsTimePoint(
            timestampMs: w.startedAtMs,
            value: wDurVolSec > wIsoDuration ? wDurVolSec : wIsoDuration,
            label: w.name,
          ),
        );
        setsSeries.add(
          AnalyticsTimePoint(
            timestampMs: w.startedAtMs,
            value: wCompletedSets,
            label: w.name,
          ),
        );
        repsSeries.add(
          AnalyticsTimePoint(
            timestampMs: w.startedAtMs,
            value: wReps,
            label: w.name,
          ),
        );
        durationSeries.add(
          AnalyticsTimePoint(
            timestampMs: w.startedAtMs,
            value: w.durationSeconds,
            label: w.name,
          ),
        );

        final localStart = DateTime.fromMillisecondsSinceEpoch(
          w.startedAtMs,
          isUtc: true,
        ).toLocal();
        final wkStartMs = _startOfWeek(localStart, weekStartDay)
            .toUtc()
            .millisecondsSinceEpoch;
        freqByWeekStartMs[wkStartMs] =
            (freqByWeekStartMs[wkStartMs] ?? 0) + 1;
      }

      if (inWeek) {
        weekWorkoutCount++;
        weekDurationSeconds += w.durationSeconds;
        weekVolume += wLegacyVol;
        weekEstEffVolume += wEstEffVol;
        weekWorkingSets += wWorkingSets;
      }

      if (inPrevPeriod) {
        prevPeriodWorkouts++;
        prevPeriodSets += wCompletedSets;
        prevPeriodReps += wReps;
        prevPeriodVolume += wLegacyVol;
      }
    }

    final avgDur = matchedWorkoutCount == 0
        ? 0
        : (sumDurationSeconds / matchedWorkoutCount).round();
    final (currentStreak, longestStreak) = _computeWeeklyStreaks(
      allStreakTimestamps,
      weekStartDay: weekStartDay,
      now: now,
    );

    final frequencySeries =
        freqByWeekStartMs.entries
            .map(
              (e) => AnalyticsTimePoint(timestampMs: e.key, value: e.value),
            )
            .toList()
          ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));

    // Build sorted MuscleDistributionEntry lists (period & rolling 7d).
    MuscleDistributionEntry toMgEntry(MuscleGroup mg) {
      final per = periodMuscleAccum[mg.id];
      final wk = weeklyMuscleAccum[mg.id];
      return MuscleDistributionEntry(
        muscleId: mg.id,
        muscleName: mg.name,
        muscleSlug: mg.slug,
        setCount: per?.primarySets ?? 0,
        volumeGramReps: per?.externalVol ?? 0,
        weeklySetCount: wk?.primarySets ?? 0,
        weeklyVolumeGramReps: wk?.externalVol ?? 0,
        previousPeriodVolumeGramReps: prevMgVolById[mg.id] ?? 0,
        sessionCount: per?.sessionIds.length ?? wk?.sessionIds.length ?? 0,
        directSets: per?.directSets ?? 0.0,
        indirectSets: per?.indirectSets ?? 0.0,
        weeklyDirectSets: wk?.directSets ?? 0.0,
        weeklyIndirectSets: wk?.indirectSets ?? 0.0,
        stabilizerExposures: per?.stabilizerExposures ?? 0,
        estimatedEffectiveVolumeGramReps: per?.estEffVol ?? 0,
        weeklyEstimatedEffectiveVolumeGramReps: wk?.estEffVol ?? 0,
        isometricDurationSeconds: per?.isometricSeconds ?? 0,
      );
    }

    final muscleDistribution =
        mgRows
            .where((mg) {
              final p = periodMuscleAccum[mg.id];
              return p != null && (p.primarySets > 0 || p.indirectSets > 0);
            })
            .map(toMgEntry)
            .toList()
          ..sort((a, b) {
            final cmpEff = b.effectiveTotalSets.compareTo(a.effectiveTotalSets);
            if (cmpEff != 0) return cmpEff;
            return b.volumeGramReps.compareTo(a.volumeGramReps);
          });

    final weeklyMuscleStats =
        mgRows
            .where((mg) => mg.slug != 'cardio' && mg.slug != 'cardio_mobility')
            .map(toMgEntry)
            .toList()
          ..sort((a, b) {
            final cmpWk = b.weeklySetCount.compareTo(a.weeklySetCount);
            if (cmpWk != 0) return cmpWk;
            final cmpSet = b.setCount.compareTo(a.setCount);
            if (cmpSet != 0) return cmpSet;
            return b.weeklyVolumeGramReps.compareTo(a.weeklyVolumeGramReps);
          });

    final frequentlyTrainedMuscles = muscleDistribution.take(4).toList();
    final undertrainedMuscles = matchedWorkoutCount == 0
        ? const <MuscleDistributionEntry>[]
        : (weeklyMuscleStats
              .where((m) => m.weeklySetCount < 4)
              .toList()
            ..sort((a, b) {
              final cmpWk = a.weeklySetCount.compareTo(b.weeklySetCount);
              if (cmpWk != 0) return cmpWk;
              return a.setCount.compareTo(b.setCount);
            }))
            .take(5)
            .toList();

    final topExercises =
        exAccum.values.map((e) => e.toTopExerciseStat()).toList()..sort((a, b) {
          final cmpWk = b.workoutCount.compareTo(a.workoutCount);
          if (cmpWk != 0) return cmpWk;
          final cmpVol = b.estimatedEffectiveVolumeGramReps.compareTo(
            a.estimatedEffectiveVolumeGramReps,
          );
          if (cmpVol != 0) return cmpVol;
          final cmpDur = b.totalDurationSeconds.compareTo(
            a.totalDurationSeconds,
          );
          if (cmpDur != 0) return cmpDur;
          return b.isometricDurationSeconds.compareTo(a.isometricDurationSeconds);
        });

    // PRs matching timeframe & entity filter cleanly.
    final prWhere = <String>[];
    final prVars = <Variable>[];
    if (startMs != null) {
      prWhere.add('pr.achieved_at_ms >= ?');
      prVars.add(Variable.withInt(startMs));
    }
    if (endMs != null) {
      prWhere.add('pr.achieved_at_ms <= ?');
      prVars.add(Variable.withInt(endMs));
    }
    if (exerciseId != null) {
      prWhere.add('pr.exercise_id = ?');
      prVars.add(Variable.withString(exerciseId));
    }
    if (muscleGroupId != null) {
      prWhere.add('e.primary_muscle_id = ?');
      prVars.add(Variable.withString(muscleGroupId));
    }
    if (equipment != null) {
      prWhere.add('e.equipment = ?');
      prVars.add(Variable.withString(equipment.dbValue));
    }
    final prWhereClause = prWhere.isEmpty ? '1 = 1' : prWhere.join(' AND ');
    final prCountRow = await _db
        .customSelect(
          'SELECT COUNT(*) AS cnt FROM personal_records pr LEFT JOIN exercises e ON e.id = pr.exercise_id WHERE $prWhereClause;',
          variables: prVars,
        )
        .getSingle();
    final prCountInRange = prCountRow.read<int>('cnt');

    final prListRows = await _db.customSelect('''
      SELECT
        pr.id,
        pr.exercise_id,
        COALESCE(e.name, pr.exercise_id) AS exercise_name,
        pr.record_type,
        pr.value_primary,
        pr.value_secondary,
        pr.achieved_at_ms
      FROM personal_records pr
      LEFT JOIN exercises e ON e.id = pr.exercise_id
      WHERE $prWhereClause
      ORDER BY pr.achieved_at_ms DESC
      LIMIT 15;
      ''', variables: prVars).get();
    final recentRecords = prListRows
        .map(
          _recordOf,
        )
        .toList();

    final anatomyProfile = AnatomyCatalog.buildWorkoutProfile(anatomyInputs);
    final parentMuscleStats = {
      for (final e in parentAccum.entries) e.key: e.value.toStats(),
    };
    final subMuscleStats = {
      for (final e in subAccum.entries) e.key: e.value.toStats(),
    };

    return TrainingDashboardStats(
      totalWorkouts: matchedWorkoutCount,
      weeklyWorkoutCount: weekWorkoutCount,
      weeklyDurationSeconds: weekDurationSeconds,
      weeklyVolumeGramReps: weekVolume,
      totalCompletedSets: totalCompletedSets,
      totalReps: totalReps,
      totalVolumeGramReps: totalLegacyVolume,
      averageWorkoutDurationSeconds: avgDur,
      currentWeeklyStreak: currentStreak,
      longestWeeklyStreak: longestStreak,
      volumeSeries: volumeSeries,
      frequencySeries: frequencySeries,
      muscleDistribution: muscleDistribution,
      topExercises: topExercises.take(50).toList(),
      anatomyProfile: anatomyProfile,
      subMuscleStats: subMuscleStats,
      parentMuscleStats: parentMuscleStats,
      prCountInRange: prCountInRange,
      setsSeries: setsSeries,
      repsSeries: repsSeries,
      durationSeries: durationSeries,
      previousPeriodWorkouts: prevPeriodWorkouts,
      previousPeriodVolumeGramReps: prevPeriodVolume,
      previousPeriodSets: prevPeriodSets,
      previousPeriodReps: prevPeriodReps,
      weeklyMuscleStats: weeklyMuscleStats,
      frequentlyTrainedMuscles: frequentlyTrainedMuscles,
      undertrainedMuscles: undertrainedMuscles,
      recentRecords: recentRecords,
      externalWorkingVolumeGramReps: totalExtWorkingVolume,
      estimatedEffectiveVolumeGramReps: totalEstEffectiveVolume,
      bodyweightVolumeGramReps: totalBodyweightVolume,
      weeklyEstimatedEffectiveVolumeGramReps: weekEstEffVolume,
      weeklyWorkingSetCount: weekWorkingSets,
      isometricDurationSeconds: totalIsometricDurationSec,
      isometricSetCount: totalIsometricSetCount,
      totalDurationVolumeSeconds: totalDurationVolumeSec,
      durationExerciseSetCount: totalDurationExSetCount,
      estimatedEffectiveVolumeSeries: estEffVolumeSeries,
      isometricDurationSeries: isometricDurationSeries,
      hasUnresolvedBodyweightWorkouts: hasUnresolvedBodyweight,
    );
  }

  Future<List<RecentPersonalRecord>> getExercisePersonalRecords(
    String exerciseId,
  ) async {
    final rows = await _db.customSelect('''
      SELECT
        pr.id,
        pr.exercise_id,
        COALESCE(e.name, pr.exercise_id) AS exercise_name,
        pr.record_type,
        pr.value_primary,
        pr.value_secondary,
        pr.achieved_at_ms
      FROM personal_records pr
      LEFT JOIN exercises e ON e.id = pr.exercise_id
      WHERE pr.exercise_id = ?
      ORDER BY pr.achieved_at_ms DESC;
      ''', variables: [Variable.withString(exerciseId)]).get();

    return rows
        .map(
          _recordOf,
        )
        .toList();
  }

  /// Whether the records reach back far enough to compare with the period before.
  Future<bool> _isComparable(StatsPeriod period, DateTime now) async {
    final row = await _db
        .customSelect("SELECT MIN(started_at_ms) AS first FROM workouts WHERE status = 'completed';")
        .getSingle();
    final first = row.readNullable<int>('first');
    return first != null &&
        period.before(now, since: DateTime.fromMillisecondsSinceEpoch(first)) != null;
  }

  /// The month and what it is compared with: the month before, and while this one is still
  /// running only as many days of it as have passed.
  Future<MonthlyReportSummary> getMonthlyReport({
    required int year,
    required int month,
    DateTime? now,
  }) async {
    final today = now ?? DateTime.now();
    final period = StatsPeriod.of(
      StatsRange.month,
      now: today,
      back: (today.year - year) * 12 + today.month - month,
    );
    final before = period.before(today)!;
    final isComparable = await _isComparable(period, today);
    final startMs = period.start.millisecondsSinceEpoch;
    final endMs = period.end.millisecondsSinceEpoch - 1;
    final prevStartMs = before.start.millisecondsSinceEpoch;
    final prevEndMs = before.end.millisecondsSinceEpoch - 1;

    final stats = await getDashboardStats(
      range: TimeFilterRange.custom,
      customStartMs: startMs,
      customEndMs: endMs,
    );

    final prevStats = await getDashboardStats(
      range: TimeFilterRange.custom,
      customStartMs: prevStartMs,
      customEndMs: prevEndMs,
    );

    final durRow = await _db
        .customSelect(
          '''
      SELECT COALESCE(SUM(duration_seconds), 0) AS total_dur
      FROM workouts
      WHERE status = 'completed' AND started_at_ms >= ? AND started_at_ms <= ?;
      ''',
          variables: [Variable.withInt(startMs), Variable.withInt(endMs)],
        )
        .getSingle();

    final prRow = await _db
        .customSelect(
          '''
      SELECT COUNT(*) AS pr_count
      FROM personal_records
      WHERE achieved_at_ms >= ? AND achieved_at_ms <= ?;
      ''',
          variables: [Variable.withInt(startMs), Variable.withInt(endMs)],
        )
        .getSingle();

    final prevPrRow = await _db
        .customSelect(
          '''
      SELECT COUNT(*) AS pr_count
      FROM personal_records
      WHERE achieved_at_ms >= ? AND achieved_at_ms <= ?;
      ''',
          variables: [Variable.withInt(prevStartMs), Variable.withInt(prevEndMs)],
        )
        .getSingle();

    final dayRows = await _db
        .customSelect(
          '''
      SELECT started_at_ms
      FROM workouts
      WHERE status = 'completed' AND started_at_ms >= ? AND started_at_ms <= ?;
      ''',
          variables: [Variable.withInt(startMs), Variable.withInt(endMs)],
        )
        .get();

    final activeDays =
        dayRows
            .map(
              (r) => DateTime.fromMillisecondsSinceEpoch(
                r.read<int>('started_at_ms'),
                isUtc: true,
              ).toLocal().day,
            )
            .toSet()
            .toList()
          ..sort();

    return MonthlyReportSummary(
      year: year,
      month: month,
      workoutsCompleted: stats.totalWorkouts,
      totalDurationSeconds: durRow.read<int>('total_dur'),
      totalVolumeGramReps: stats.totalVolumeGramReps,
      completedSets: stats.totalCompletedSets,
      prCount: prRow.read<int>('pr_count'),
      activeDays: activeDays,
      muscleDistribution: stats.muscleDistribution,
      topExercises: stats.topExercises,
      previousMonthWorkouts: isComparable ? prevStats.totalWorkouts : 0,
      previousMonthVolumeGramReps: isComparable ? prevStats.totalVolumeGramReps : 0,
      totalReps: stats.totalReps,
      previousMonthSets: isComparable ? prevStats.totalCompletedSets : 0,
      previousMonthReps: isComparable ? prevStats.totalReps : 0,
      previousMonthPrCount: isComparable ? prevPrRow.read<int>('pr_count') : 0,
      volumeSeries: stats.volumeSeries,
      setsSeries: stats.setsSeries,
      repsSeries: stats.repsSeries,
      recentRecords: stats.recentRecords,
      anatomyProfile: stats.anatomyProfile,
      subMuscleStats: stats.subMuscleStats,
      parentMuscleStats: stats.parentMuscleStats,
      totalDurationVolumeSeconds: stats.totalDurationVolumeSeconds,
    );
  }

  /// The year and what it is compared with, by the same rule as for a month.
  Future<YearlyReportSummary> getYearlyReport(
    int year, {
    int weekStartDay = 7,
    DateTime? now,
  }) async {
    final today = now ?? DateTime.now();
    final period = StatsPeriod.of(StatsRange.year, now: today, back: today.year - year);
    final before = period.before(today)!;
    final isComparable = await _isComparable(period, today);
    final startMs = period.start.millisecondsSinceEpoch;
    final endMs = period.end.millisecondsSinceEpoch - 1;
    final prevStartMs = before.start.millisecondsSinceEpoch;
    final prevEndMs = before.end.millisecondsSinceEpoch - 1;

    final stats = await getDashboardStats(
      range: TimeFilterRange.custom,
      customStartMs: startMs,
      customEndMs: endMs,
    );

    final prevYearStats = await getDashboardStats(
      range: TimeFilterRange.custom,
      customStartMs: prevStartMs,
      customEndMs: prevEndMs,
    );

    final durRow = await _db
        .customSelect(
          '''
      SELECT COALESCE(SUM(duration_seconds), 0) AS total_dur
      FROM workouts
      WHERE status = 'completed' AND started_at_ms >= ? AND started_at_ms <= ?;
      ''',
          variables: [Variable.withInt(startMs), Variable.withInt(endMs)],
        )
        .getSingle();

    final prRows = await _db
        .customSelect(
          '''
      SELECT achieved_at_ms
      FROM personal_records
      WHERE achieved_at_ms >= ? AND achieved_at_ms <= ?;
      ''',
          variables: [Variable.withInt(startMs), Variable.withInt(endMs)],
        )
        .get();

    final monthPrCounts = <int, int>{};
    for (final r in prRows) {
      final m = DateTime.fromMillisecondsSinceEpoch(
        r.read<int>('achieved_at_ms'),
        isUtc: true,
      ).toLocal().month;
      monthPrCounts[m] = (monthPrCounts[m] ?? 0) + 1;
    }

    final dateRows = await _db
        .customSelect(
          '''
      SELECT started_at_ms
      FROM workouts
      WHERE status = 'completed' AND started_at_ms >= ? AND started_at_ms <= ?
      ORDER BY started_at_ms ASC;
      ''',
          variables: [Variable.withInt(startMs), Variable.withInt(endMs)],
        )
        .get();

    final monthWorkouts = <int, int>{};
    final activeDayKeys = <String>{};
    for (final r in dateRows) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        r.read<int>('started_at_ms'),
        isUtc: true,
      ).toLocal();
      monthWorkouts[dt.month] = (monthWorkouts[dt.month] ?? 0) + 1;
      activeDayKeys.add('${dt.year}-${dt.month}-${dt.day}');
    }

    final monthVolumes = <int, int>{};
    for (final pt in stats.volumeSeries) {
      final m = DateTime.fromMillisecondsSinceEpoch(
        pt.timestampMs,
        isUtc: true,
      ).toLocal().month;
      monthVolumes[m] = (monthVolumes[m] ?? 0) + pt.value;
    }
    final monthSets = <int, int>{};
    for (final pt in stats.setsSeries) {
      final m = DateTime.fromMillisecondsSinceEpoch(
        pt.timestampMs,
        isUtc: true,
      ).toLocal().month;
      monthSets[m] = (monthSets[m] ?? 0) + pt.value;
    }
    final monthReps = <int, int>{};
    for (final pt in stats.repsSeries) {
      final m = DateTime.fromMillisecondsSinceEpoch(
        pt.timestampMs,
        isUtc: true,
      ).toLocal().month;
      monthReps[m] = (monthReps[m] ?? 0) + pt.value;
    }

    final monthlyBreakdown = [
      for (var m = 1; m <= 12; m++)
        YearMonthBreakdownPoint(
          month: m,
          workouts: monthWorkouts[m] ?? 0,
          volumeGramReps: monthVolumes[m] ?? 0,
          completedSets: monthSets[m] ?? 0,
          totalReps: monthReps[m] ?? 0,
          prCount: monthPrCounts[m] ?? 0,
        ),
    ];

    int? topMonth;
    var topCount = 0;
    for (final e in monthWorkouts.entries) {
      if (e.value > topCount) {
        topCount = e.value;
        topMonth = e.key;
      }
    }

    final (_, longestStreak) = _computeWeeklyStreaks(
      dateRows.map((r) => r.read<int>('started_at_ms')).toList(),
      weekStartDay: weekStartDay,
      now: today,
    );

    return YearlyReportSummary(
      year: year,
      totalWorkouts: stats.totalWorkouts,
      totalVolumeGramReps: stats.totalVolumeGramReps,
      totalReps: stats.totalReps,
      totalDurationSeconds: durRow.read<int>('total_dur'),
      mostProductiveMonth: topMonth,
      muscleDistribution: stats.muscleDistribution,
      topExercises: stats.topExercises,
      longestWeeklyStreak: longestStreak,
      prCount: prRows.length,
      totalCompletedSets: stats.totalCompletedSets,
      activeDaysCount: activeDayKeys.length,
      previousYearWorkouts: isComparable ? prevYearStats.totalWorkouts : 0,
      previousYearVolumeGramReps: isComparable ? prevYearStats.totalVolumeGramReps : 0,
      monthlyBreakdown: monthlyBreakdown,
      recentRecords: stats.recentRecords,
      anatomyProfile: stats.anatomyProfile,
      subMuscleStats: stats.subMuscleStats,
      parentMuscleStats: stats.parentMuscleStats,
      totalDurationVolumeSeconds: stats.totalDurationVolumeSeconds,
    );
  }

  DateTime _startOfWeek(DateTime dt, int weekStartDay) =>
      startOfPeriod(TrainingPeriod.week, dt, weekStartDay: weekStartDay);

  (int current, int longest) _computeWeeklyStreaks(
    List<int> timestampsMs, {
    required int weekStartDay,
    required DateTime now,
  }) {
    final streaks = weekStreaks(
      timestampsMs.map((ms) => dayOf(DateTime.fromMillisecondsSinceEpoch(ms))),
      now: now,
      weekStartDay: weekStartDay,
    );
    return (streaks.current, streaks.longest);
  }
}

/// The exercises and muscles as they are now, to complete what a workout has stored of them.
class _References {
  _References({
    required this.muscleGroups,
    required List<Exercise> exercises,
    required List<ExerciseMuscle> links,
  }) : muscleGroupById = {for (final m in muscleGroups) m.id: m},
       _exercises = {for (final e in exercises) e.id: e} {
    for (final e in exercises) {
      if (e.stabilizerMuscleIdsJson.isEmpty) continue;
      try {
        final parsed = jsonDecode(e.stabilizerMuscleIdsJson);
        if (parsed is List) _stabilizers[e.id] = parsed.whereType<String>().toList();
      } catch (_) {
        // Without them the exercise only has no stabilizers.
      }
    }
    for (final link in links) {
      if (link.role == 'secondary') {
        _secondaries.putIfAbsent(link.exerciseId, () => []).add(link.muscleGroupId);
      } else if (link.role == 'stabilizer') {
        final list = _stabilizers.putIfAbsent(link.exerciseId, () => []);
        if (!list.contains(link.muscleGroupId)) list.add(link.muscleGroupId);
      }
    }
  }

  final List<MuscleGroup> muscleGroups;
  final Map<String, MuscleGroup> muscleGroupById;
  final Map<String, Exercise> _exercises;
  final _secondaries = <String, List<String>>{};
  final _stabilizers = <String, List<String>>{};

  /// How the sets of an exercise are calculated: as stored in the workout, and only where the
  /// workout has nothing stored as the exercise says today.
  ExerciseCalculationProfile profileOf(WorkoutExercise we) {
    final meta = _exercises[we.exerciseId];
    return ExerciseCalculationEngine.resolveProfile(
      exerciseId: we.exerciseId,
      exerciseName: we.exerciseNameSnapshot,
      equipment: EquipmentType.fromDb(we.equipmentSnapshot),
      exerciseType: ExerciseType.fromDb(we.exerciseTypeSnapshot),
      primaryMuscleId: we.primaryMuscleIdSnapshot,
      secondaryMuscleIds: _secondaries[we.exerciseId] ?? const [],
      stabilizerMuscleIds: _stabilizers[we.exerciseId] ?? const [],
      resistanceModeOverride:
          ResistanceCalculationMode.fromDbOrNull(we.resistanceModeSnapshot) ??
          ResistanceCalculationMode.fromDbOrNull(meta?.resistanceMode),
      bodyweightFactorOverride: we.bodyweightFactorBpsSnapshot != null
          ? we.bodyweightFactorBpsSnapshot! / 10000.0
          : (meta?.bodyweightFactorBps != null ? meta!.bodyweightFactorBps! / 10000.0 : null),
      resistanceRatioOverride: we.resistanceRatioBpsSnapshot != null
          ? we.resistanceRatioBpsSnapshot! / 10000.0
          : (meta?.resistanceRatioBps != null ? meta!.resistanceRatioBps! / 10000.0 : null),
      machineBaseWeightGramsOverride: we.machineBaseWeightGramsSnapshot ?? meta?.machineBaseWeightGrams,
      isUnilateralOverride: we.isUnilateralSnapshot ?? meta?.isUnilateral,
      supportsPerHandPairInputOverride: meta?.supportsPerHandPair,
    );
  }
}

class _PeriodMuscleBucket {
  _PeriodMuscleBucket({required this.muscleId});

  final String muscleId;
  final Set<String> sessionIds = <String>{};
  int primarySets = 0;
  double directSets = 0.0;
  double indirectSets = 0.0;
  int stabilizerExposures = 0;
  int externalVol = 0;
  int estEffVol = 0;
  int isometricSeconds = 0;
}

class _ExSessionPerf {
  const _ExSessionPerf({
    required this.startedAtMs,
    required this.peakWeightGrams,
    required this.peakEffGrams,
    required this.totalReps,
    required this.totalDurationSec,
    this.minAssistanceGrams,
  });

  final int startedAtMs;
  final int peakWeightGrams;
  final int peakEffGrams;
  final int totalReps;
  final int totalDurationSec;
  final int? minAssistanceGrams;
}

class _ExerciseAccumBucket {
  _ExerciseAccumBucket({
    required this.exerciseId,
    required this.exerciseName,
    required this.equipment,
    required this.exerciseType,
    required this.muscleSlug,
    required this.resistanceMode,
    required this.isUnilateral,
  });

  final String exerciseId;
  final String exerciseName;
  final EquipmentType equipment;
  final ExerciseType exerciseType;
  final String muscleSlug;
  final ResistanceCalculationMode resistanceMode;
  final bool isUnilateral;
  final Set<String> workoutIds = <String>{};
  final List<_ExSessionPerf> sessionSnapshots = <_ExSessionPerf>[];
  int setCount = 0;
  int legacyVol = 0;
  int estEffVol = 0;
  int bwVol = 0;
  int isoDuration = 0;
  int totalDurationSec = 0;
  int? bestDurationSec;
  int totalReps = 0;
  int bestExternalLoad = 0;
  int? bestEffectiveLoad;

  TopExerciseStat toTopExerciseStat() {
    String? progNote;
    var progPositive = false;
    if (sessionSnapshots.length >= 2) {
      final prev = sessionSnapshots[sessionSnapshots.length - 2];
      final latest = sessionSnapshots.last;
      if (resistanceMode == ResistanceCalculationMode.assistedBodyweight) {
        final pA = prev.minAssistanceGrams;
        final lA = latest.minAssistanceGrams;
        if (pA != null && lA != null && lA != pA) {
          final diffKg = ((pA - lA) / 1000.0).abs().toStringAsFixed(1);
          progPositive = lA < pA;
          progNote = lA < pA
              ? '-$diffKg kg assistance'
              : '+$diffKg kg assistance';
        }
      } else if (resistanceMode == ResistanceCalculationMode.isometricDuration ||
          exerciseType == ExerciseType.duration) {
        final dDelta = latest.totalDurationSec - prev.totalDurationSec;
        if (dDelta != 0) {
          progPositive = dDelta > 0;
          progNote = dDelta > 0 ? '+${dDelta}s hold time' : '${dDelta}s hold time';
        }
      } else if (resistanceMode.usesBodyweight) {
        final repDelta = latest.totalReps - prev.totalReps;
        final wDelta = latest.peakWeightGrams - prev.peakWeightGrams;
        if (wDelta > 0) {
          progPositive = true;
          progNote = '+${(wDelta / 1000.0).toStringAsFixed(1)} kg added';
        } else if (repDelta != 0) {
          progPositive = repDelta > 0;
          progNote = repDelta > 0 ? '+$repDelta reps' : '$repDelta reps';
        }
      } else {
        final wDelta = latest.peakWeightGrams - prev.peakWeightGrams;
        final rDelta = latest.totalReps - prev.totalReps;
        if (wDelta != 0) {
          progPositive = wDelta > 0;
          final sign = wDelta > 0 ? '+' : '-';
          progNote =
              '$sign${(wDelta.abs() / 1000.0).toStringAsFixed(1)} kg top set';
        } else if (rDelta != 0) {
          progPositive = rDelta > 0;
          progNote = rDelta > 0 ? '+$rDelta reps' : '$rDelta reps';
        }
      }
    }

    return TopExerciseStat(
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      equipment: equipment,
      exerciseType: exerciseType,
      muscleSlug: muscleSlug,
      resistanceMode: resistanceMode,
      isUnilateral: isUnilateral,
      workoutCount: workoutIds.length,
      setCount: setCount,
      totalVolumeGramReps: legacyVol,
      estimatedEffectiveVolumeGramReps: estEffVol,
      bodyweightVolumeGramReps: bwVol,
      isometricDurationSeconds: isoDuration,
      totalDurationSeconds: totalDurationSec,
      bestDurationSeconds: bestDurationSec,
      totalReps: totalReps,
      bestExternalLoadGrams: bestExternalLoad,
      bestEffectiveLoadGrams: bestEffectiveLoad,
      progressionNote: progNote,
      progressionPositive: progPositive,
    );
  }
}

class _MutableMuscleAccum {
  final Set<String> exerciseIds = <String>{};
  final Set<String> workoutIds = <String>{};
  int primarySets = 0;
  int secondarySets = 0;
  int totalVolumeGramReps = 0;
  int lastTrainedMs = 0;
  int recent7dSets = 0;
  int prev7dSets = 0;

  AnatomyMuscleStats toStats() {
    String? trend;
    if (recent7dSets > 0 || prev7dSets > 0) {
      final delta = recent7dSets - prev7dSets;
      if (delta > 0) {
        trend = '+$delta sets vs prev 7d';
      } else if (delta < 0) {
        trend = '$delta sets vs prev 7d';
      } else {
        trend = 'Steady vs prev 7d';
      }
    }
    return AnatomyMuscleStats(
      exerciseCount: exerciseIds.length,
      totalSets: primarySets + secondarySets,
      totalVolumeGramReps: totalVolumeGramReps,
      sessionFrequency: workoutIds.length,
      primarySets: primarySets,
      secondarySets: secondarySets,
      lastTrainedMs: lastTrainedMs > 0 ? lastTrainedMs : null,
      weeklyTrendLabel: trend,
    );
  }
}
