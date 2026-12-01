import 'package:drift/drift.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Repository-level SQL analytics & report aggregation engine.
class AnalyticsService {
  AnalyticsService(this._db);

  final AppDatabase _db;

  Future<TrainingDashboardStats> getDashboardStats({
    required TimeFilterRange range,
    int? customStartMs,
    int? customEndMs,
    int weekStartDay = 1,
    DateTime? nowOverride,
  }) async {
    final now = nowOverride ?? DateTime.now();
    final nowMs = now.toUtc().millisecondsSinceEpoch;

    int? startMs;
    int? endMs;
    if (range == TimeFilterRange.custom) {
      startMs = customStartMs;
      endMs = customEndMs;
    } else if (range.days != null) {
      startMs = now
          .subtract(Duration(days: range.days!))
          .toUtc()
          .millisecondsSinceEpoch;
      endMs = nowMs;
    }

    final whereRange = <String>["w.status = 'completed'"];
    final whereRangeW2 = <String>["w2.status = 'completed'"];
    final rangeVars = <Variable>[];
    if (startMs != null) {
      whereRange.add('w.started_at_ms >= ?');
      whereRangeW2.add('w2.started_at_ms >= ?');
      rangeVars.add(Variable.withInt(startMs));
    }
    if (endMs != null) {
      whereRange.add('w.started_at_ms <= ?');
      whereRangeW2.add('w2.started_at_ms <= ?');
      rangeVars.add(Variable.withInt(endMs));
    }
    final rangeWhereSql = whereRange.join(' AND ');
    final rangeWhereSqlW2 = whereRangeW2.join(' AND ');

    // Overall aggregates within selected filter range.
    // Note: avg_dur averages over distinct workouts (not multiplied by set rows).
    final aggRows = await _db
        .customSelect(
          '''
      SELECT
        COUNT(DISTINCT w.id) AS workout_count,
        COALESCE((SELECT CAST(AVG(w2.duration_seconds) AS REAL) FROM workouts w2 WHERE $rangeWhereSqlW2), 0.0) AS avg_dur,
        COALESCE(SUM(CASE WHEN ws.is_completed = 1 THEN 1 ELSE 0 END), 0) AS set_count,
        COALESCE(SUM(CASE WHEN ws.is_completed = 1 THEN COALESCE(ws.reps, 0) ELSE 0 END), 0) AS total_reps,
        COALESCE(SUM(CASE WHEN ws.is_completed = 1 AND we.exercise_type_snapshot = 'weighted_reps'
          THEN COALESCE(ws.weight_grams, 0) * COALESCE(ws.reps, 0) ELSE 0 END), 0) AS total_vol
      FROM workouts w
      LEFT JOIN workout_exercises we ON we.workout_id = w.id
      LEFT JOIN workout_sets ws ON ws.workout_exercise_id = we.id
      WHERE $rangeWhereSql;
      ''',
          variables: [...rangeVars, ...rangeVars],
        )
        .get();

    final agg = aggRows.first;
    final totalWorkouts = agg.read<int>('workout_count');
    final avgDur = agg.read<double>('avg_dur').round();
    final totalSets = agg.read<int>('set_count');
    final totalReps = agg.read<int>('total_reps');
    final totalVol = agg.read<int>('total_vol');

    // Current week metrics (respecting weekStartDay).
    final startOfWeekLocal = _startOfWeek(now, weekStartDay);
    final weekStartMs = startOfWeekLocal.toUtc().millisecondsSinceEpoch;
    final weekRows = await _db
        .customSelect(
          '''
      SELECT
        COUNT(DISTINCT w.id) AS wk_count,
        COALESCE((SELECT SUM(w2.duration_seconds) FROM workouts w2 WHERE w2.status = 'completed' AND w2.started_at_ms >= ?), 0) AS wk_dur,
        COALESCE(SUM(CASE WHEN ws.is_completed = 1 AND we.exercise_type_snapshot = 'weighted_reps'
          THEN COALESCE(ws.weight_grams, 0) * COALESCE(ws.reps, 0) ELSE 0 END), 0) AS wk_vol
      FROM workouts w
      LEFT JOIN workout_exercises we ON we.workout_id = w.id
      LEFT JOIN workout_sets ws ON ws.workout_exercise_id = we.id
      WHERE w.status = 'completed' AND w.started_at_ms >= ?;
      ''',
          variables: [
            Variable.withInt(weekStartMs),
            Variable.withInt(weekStartMs),
          ],
        )
        .get();
    final wkRow = weekRows.first;

    // Streaks from all completed workout timestamps.
    final allDatesRows = await _db
        .customSelect(
          "SELECT started_at_ms FROM workouts WHERE status = 'completed' ORDER BY started_at_ms ASC;",
        )
        .get();
    final (currentStreak, longestStreak) = _computeWeeklyStreaks(
      allDatesRows.map((r) => r.read<int>('started_at_ms')).toList(),
      weekStartDay: weekStartDay,
      now: now,
    );

    // Volume per workout series.
    final volSeriesRows = await _db.customSelect('''
      SELECT
        w.id,
        w.name,
        w.started_at_ms,
        COALESCE(SUM(CASE WHEN ws.is_completed = 1 AND we.exercise_type_snapshot = 'weighted_reps'
          THEN COALESCE(ws.weight_grams, 0) * COALESCE(ws.reps, 0) ELSE 0 END), 0) AS vol
      FROM workouts w
      LEFT JOIN workout_exercises we ON we.workout_id = w.id
      LEFT JOIN workout_sets ws ON ws.workout_exercise_id = we.id
      WHERE $rangeWhereSql
      GROUP BY w.id
      ORDER BY w.started_at_ms ASC;
      ''', variables: rangeVars).get();

    final volumeSeries = volSeriesRows
        .map(
          (r) => AnalyticsTimePoint(
            timestampMs: r.read<int>('started_at_ms'),
            value: r.read<int>('vol'),
            label: r.read<String>('name'),
          ),
        )
        .toList();

    // Frequency grouped by week start.
    final freqByWeek = <int, int>{};
    for (final r in volSeriesRows) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        r.read<int>('started_at_ms'),
        isUtc: true,
      ).toLocal();
      final wk = _startOfWeek(dt, weekStartDay).millisecondsSinceEpoch;
      freqByWeek[wk] = (freqByWeek[wk] ?? 0) + 1;
    }
    final freqKeys = freqByWeek.keys.toList()..sort();
    final frequencySeries = freqKeys
        .map((k) => AnalyticsTimePoint(timestampMs: k, value: freqByWeek[k]!))
        .toList();

    // Muscle group distribution.
    final mgRows = await _db.customSelect('''
      SELECT
        mg.id AS muscle_id,
        mg.name AS muscle_name,
        mg.slug AS muscle_slug,
        COUNT(ws.id) AS set_count,
        COALESCE(SUM(CASE WHEN we.exercise_type_snapshot = 'weighted_reps'
          THEN COALESCE(ws.weight_grams, 0) * COALESCE(ws.reps, 0) ELSE 0 END), 0) AS vol
      FROM workouts w
      INNER JOIN workout_exercises we ON we.workout_id = w.id
      INNER JOIN workout_sets ws ON ws.workout_exercise_id = we.id AND ws.is_completed = 1
      INNER JOIN muscle_groups mg ON mg.id = we.primary_muscle_id_snapshot
      WHERE $rangeWhereSql
      GROUP BY mg.id, mg.name, mg.slug
      ORDER BY set_count DESC, vol DESC;
      ''', variables: rangeVars).get();

    final muscleDistribution = mgRows
        .map(
          (r) => MuscleDistributionEntry(
            muscleId: r.read<String>('muscle_id'),
            muscleName: r.read<String>('muscle_name'),
            muscleSlug: r.read<String>('muscle_slug'),
            setCount: r.read<int>('set_count'),
            volumeGramReps: r.read<int>('vol'),
          ),
        )
        .toList();

    // Top exercises (for Main Exercises breakdown & reports).
    final topExRows = await _db.customSelect('''
      SELECT
        we.exercise_id,
        we.exercise_name_snapshot,
        we.equipment_snapshot,
        we.exercise_type_snapshot,
        COALESCE(mg.slug, '') AS muscle_slug,
        COUNT(DISTINCT w.id) AS wk_count,
        COUNT(ws.id) AS set_count,
        COALESCE(SUM(CASE WHEN we.exercise_type_snapshot = 'weighted_reps'
          THEN COALESCE(ws.weight_grams, 0) * COALESCE(ws.reps, 0) ELSE 0 END), 0) AS vol
      FROM workouts w
      INNER JOIN workout_exercises we ON we.workout_id = w.id
      INNER JOIN workout_sets ws ON ws.workout_exercise_id = we.id AND ws.is_completed = 1
      LEFT JOIN muscle_groups mg ON mg.id = we.primary_muscle_id_snapshot
      WHERE $rangeWhereSql
      GROUP BY we.exercise_id, we.exercise_name_snapshot, we.equipment_snapshot, we.exercise_type_snapshot, mg.slug
      ORDER BY wk_count DESC, vol DESC
      LIMIT 50;
      ''', variables: rangeVars).get();

    final topExercises = topExRows
        .map(
          (r) => TopExerciseStat(
            exerciseId: r.read<String>('exercise_id'),
            exerciseName: r.read<String>('exercise_name_snapshot'),
            equipment: EquipmentType.fromDb(
              r.read<String>('equipment_snapshot'),
            ),
            exerciseType: ExerciseType.fromDb(
              r.read<String>('exercise_type_snapshot'),
            ),
            muscleSlug: r.read<String>('muscle_slug'),
            workoutCount: r.read<int>('wk_count'),
            setCount: r.read<int>('set_count'),
            totalVolumeGramReps: r.read<int>('vol'),
          ),
        )
        .toList();

    return TrainingDashboardStats(
      totalWorkouts: totalWorkouts,
      weeklyWorkoutCount: wkRow.read<int>('wk_count'),
      weeklyDurationSeconds: wkRow.read<int>('wk_dur'),
      weeklyVolumeGramReps: wkRow.read<int>('wk_vol'),
      totalCompletedSets: totalSets,
      totalReps: totalReps,
      totalVolumeGramReps: totalVol,
      averageWorkoutDurationSeconds: avgDur,
      currentWeeklyStreak: currentStreak,
      longestWeeklyStreak: longestStreak,
      volumeSeries: volumeSeries,
      frequencySeries: frequencySeries,
      muscleDistribution: muscleDistribution,
      topExercises: topExercises,
    );
  }

  Future<MonthlyReportSummary> getMonthlyReport({
    required int year,
    required int month,
  }) async {
    final startLocal = DateTime(year, month, 1);
    final nextMonthLocal = DateTime(year, month + 1, 1);
    final prevMonthLocal = DateTime(year, month - 1, 1);

    final startMs = startLocal.toUtc().millisecondsSinceEpoch;
    final endMs = nextMonthLocal.toUtc().millisecondsSinceEpoch - 1;
    final prevStartMs = prevMonthLocal.toUtc().millisecondsSinceEpoch;
    final prevEndMs = startMs - 1;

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
      previousMonthWorkouts: prevStats.totalWorkouts,
      previousMonthVolumeGramReps: prevStats.totalVolumeGramReps,
    );
  }

  Future<YearlyReportSummary> getYearlyReport(
    int year, {
    int weekStartDay = 1,
  }) async {
    final startMs = DateTime(year, 1, 1).toUtc().millisecondsSinceEpoch;
    final endMs = DateTime(year + 1, 1, 1).toUtc().millisecondsSinceEpoch - 1;

    final stats = await getDashboardStats(
      range: TimeFilterRange.custom,
      customStartMs: startMs,
      customEndMs: endMs,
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

    final monthCounts = <int, int>{};
    for (final r in dateRows) {
      final m = DateTime.fromMillisecondsSinceEpoch(
        r.read<int>('started_at_ms'),
        isUtc: true,
      ).toLocal().month;
      monthCounts[m] = (monthCounts[m] ?? 0) + 1;
    }

    int? topMonth;
    var topCount = 0;
    for (final e in monthCounts.entries) {
      if (e.value > topCount) {
        topCount = e.value;
        topMonth = e.key;
      }
    }

    final (_, longestStreak) = _computeWeeklyStreaks(
      dateRows.map((r) => r.read<int>('started_at_ms')).toList(),
      weekStartDay: weekStartDay,
      now: DateTime.now(),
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
      prCount: prRow.read<int>('pr_count'),
    );
  }

  DateTime _startOfWeek(DateTime dt, int weekStartDay) {
    final localDate = DateTime(dt.year, dt.month, dt.day);
    final diff = (localDate.weekday - weekStartDay + 7) % 7;
    return localDate.subtract(Duration(days: diff));
  }

  (int current, int longest) _computeWeeklyStreaks(
    List<int> timestampsMs, {
    required int weekStartDay,
    required DateTime now,
  }) {
    if (timestampsMs.isEmpty) return (0, 0);
    final weekStarts =
        timestampsMs
            .map(
              (ms) => _startOfWeek(
                DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal(),
                weekStartDay,
              ),
            )
            .toSet()
            .toList()
          ..sort();

    var longest = 1;
    var running = 1;
    for (var i = 1; i < weekStarts.length; i++) {
      final diffDays = weekStarts[i].difference(weekStarts[i - 1]).inDays;
      if (diffDays == 7) {
        running++;
        if (running > longest) longest = running;
      } else if (diffDays > 7) {
        running = 1;
      }
    }

    final thisWeek = _startOfWeek(now, weekStartDay);
    final lastWeek = thisWeek.subtract(const Duration(days: 7));
    final weekSet = weekStarts.toSet();
    DateTime? cursor;
    if (weekSet.contains(thisWeek)) {
      cursor = thisWeek;
    } else if (weekSet.contains(lastWeek)) {
      cursor = lastWeek;
    }

    var current = 0;
    while (cursor != null && weekSet.contains(cursor)) {
      current++;
      cursor = cursor.subtract(const Duration(days: 7));
    }
    return (current, longest);
  }
}
