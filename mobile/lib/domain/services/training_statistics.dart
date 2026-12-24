import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/domain/services/training_effort.dart';

// The numbers behind the statistics screen. Everything is worked out from finished workouts and
// logged activities as they are now; nothing is stored, so an edited or
// deleted workout can never leave an old number behind.

DateTime dayOf(DateTime time) => DateTime(time.year, time.month, time.day);

/// Whole calendar days from [a] to [b], also across a clock change.
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime _plusDays(DateTime day, int count) => DateTime(day.year, day.month, day.day + count);

/// One exercise of a finished workout, with what the statistics add up.
@immutable
class SessionExercise {
  const SessionExercise({
    required this.exerciseId,
    required this.name,
    this.equipment = EquipmentType.other,
    required this.primaryMuscleId,
    this.completedSets = 0,
    this.workingSets = 0,
    this.reps = 0,
    this.volumeGramReps = 0,
    this.setsByMuscle = const {},
    this.primaryMuscleSlug = '',
    this.secondaryMuscleSlugs = const [],
    this.hardSets = 0,
    this.intensity,
    this.bestOneRepMaxGrams,
  });

  final String exerciseId;
  final String name;
  final EquipmentType equipment;
  final String primaryMuscleId;
  final String primaryMuscleSlug;
  final List<String> secondaryMuscleSlugs;
  final int completedSets;

  /// Completed sets without warm-up sets.
  final int workingSets;
  final int reps;
  final int volumeGramReps;

  /// Working sets credited to each muscle: whole for the main muscle, in part for others.
  final Map<String, double> setsByMuscle;

  /// Working sets by effort, see [StrengthHistory].
  final double hardSets;

  /// Average load of the working sets as a part of the estimated best single lift, 0 to 1.
  final double? intensity;

  /// The best set of this workout, as the load that could probably be lifted once.
  final int? bestOneRepMaxGrams;
}

/// A finished workout.
@immutable
class TrainingSession {
  const TrainingSession({
    required this.id,
    required this.name,
    required this.startedAt,
    this.durationSeconds = 0,
    this.exercises = const [],
  });

  final String id;
  final String name;

  /// In local time.
  final DateTime startedAt;

  /// Zero when the workout was saved without a duration.
  final int durationSeconds;

  /// Exercises with at least one completed set.
  final List<SessionExercise> exercises;

  DateTime get day => dayOf(startedAt);
  int get volumeGramReps => exercises.fold(0, (sum, e) => sum + e.volumeGramReps);
  int get completedSets => exercises.fold(0, (sum, e) => sum + e.completedSets);
  int get reps => exercises.fold(0, (sum, e) => sum + e.reps);

  /// The workout with only the exercises for a muscle or a kind of equipment; null when it has
  /// none of them. The duration stays that of the whole workout.
  TrainingSession? only({String? muscleId, EquipmentType? equipment}) {
    if (muscleId == null && equipment == null) return this;
    final kept = [
      for (final e in exercises)
        if ((equipment == null || e.equipment == equipment) &&
            (muscleId == null || (e.setsByMuscle[muscleId] ?? 0) > 0 || e.primaryMuscleId == muscleId))
          e,
    ];
    if (kept.isEmpty) return null;
    return TrainingSession(
      id: id,
      name: name,
      startedAt: startedAt,
      durationSeconds: durationSeconds,
      exercises: kept,
    );
  }
}

/// How much every muscle was trained in these workouts. [weeks] is the length of the period they
/// come from; leave it out for a single day or workout.
WorkoutAnatomyProfile muscleActivation(Iterable<TrainingSession> sessions, {double? weeks}) =>
    AnatomyCatalog.buildWorkoutProfile([
      for (final s in sessions)
        for (final e in s.exercises)
          AnatomyExerciseInput(
            exerciseId: e.exerciseId,
            exerciseName: e.name,
            equipment: e.equipment,
            primaryMuscleSlug: e.primaryMuscleSlug,
            secondaryMuscleSlugs: e.secondaryMuscleSlugs,
            completedSets: e.workingSets > 0 ? e.workingSets : e.completedSets,
            totalVolumeGramReps: e.volumeGramReps,
            hardSets: e.hardSets,
            intensity: e.intensity,
            workoutId: s.id,
            performedAtMs: s.startedAt.millisecondsSinceEpoch,
          ),
    ], weeks: weeks);

// ---- Periods

enum StatsRange {
  today('Today'),
  week('Week'),
  month('Month'),
  quarter('3 months'),
  halfYear('6 months'),
  year('Year'),
  all('All time'),
  custom('Custom');

  const StatsRange(this.label);

  final String label;

  /// Whether there is a period before and after it to go to.
  bool get canStep => this != all && this != custom;
}

enum StatsStep { day, week, month, year }

/// The days a statistic covers, and the columns its charts divide them into.
@immutable
class StatsPeriod {
  const StatsPeriod._(this.range, this.start, this.end, this.step, this.weekStartDay);

  /// The current period, or the one [back] periods earlier. Three and six months are 13 and 26
  /// whole weeks, so that every column of a chart is a full week.
  factory StatsPeriod.of(
    StatsRange range, {
    required DateTime now,
    int weekStartDay = DateTime.sunday,
    int back = 0,

    /// First training day ever, for [StatsRange.all].
    DateTime? first,

    /// First and last day of [StatsRange.custom].
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final today = dayOf(now);
    final week = startOfPeriod(TrainingPeriod.week, today, weekStartDay: weekStartDay);
    StatsPeriod weeks(int count, StatsStep step) {
      final end = addPeriods(TrainingPeriod.week, week, 1 - back * count);
      return StatsPeriod._(range, addPeriods(TrainingPeriod.week, end, -count), end, step, weekStartDay);
    }

    StatsPeriod free(DateTime from, DateTime to) {
      final start = dayOf(from.isAfter(to) ? to : from);
      final end = _plusDays(dayOf(from.isAfter(to) ? from : to), 1);
      final days = daysBetween(start, end);
      final step = switch (days) {
        <= 31 => StatsStep.day,
        <= 26 * 7 => StatsStep.week,
        <= 3 * 366 => StatsStep.month,
        _ => StatsStep.year,
      };
      return StatsPeriod._(range, start, end, step, weekStartDay);
    }

    return switch (range) {
      StatsRange.today => StatsPeriod._(
        range,
        _plusDays(today, -back),
        _plusDays(today, 1 - back),
        StatsStep.day,
        weekStartDay,
      ),
      StatsRange.week => weeks(1, StatsStep.day),
      StatsRange.month => StatsPeriod._(
        range,
        DateTime(today.year, today.month - back),
        DateTime(today.year, today.month - back + 1),
        StatsStep.day,
        weekStartDay,
      ),
      StatsRange.quarter => weeks(13, StatsStep.week),
      StatsRange.halfYear => weeks(26, StatsStep.week),
      StatsRange.year => StatsPeriod._(
        range,
        DateTime(today.year - back),
        DateTime(today.year - back + 1),
        StatsStep.month,
        weekStartDay,
      ),
      StatsRange.all => free(first ?? today, today),
      StatsRange.custom => free(customStart ?? today, customEnd ?? today),
    };
  }

  final StatsRange range;

  /// The first day.
  final DateTime start;

  /// The first day after it.
  final DateTime end;

  /// What one column of a chart stands for.
  final StatsStep step;
  final int weekStartDay;

  /// The same days in other columns.
  StatsPeriod by(StatsStep step) => StatsPeriod._(range, start, end, step, weekStartDay);

  DateTime get lastDay => _plusDays(end, -1);
  bool contains(DateTime day) => !day.isBefore(start) && day.isBefore(end);
  bool isRunning(DateTime now) => contains(dayOf(now)) && lastDay != dayOf(now);

  /// The first day that has not come yet, or the end.
  DateTime elapsedEnd(DateTime now) {
    final tomorrow = _plusDays(dayOf(now), 1);
    return tomorrow.isBefore(end) ? tomorrow : end;
  }

  /// The period before this one. While this one is still running, only as many days of it as have
  /// passed: half a month is compared with half a month. Null where there is nothing to compare.
  ///
  /// [since] is the first day with an entry. Someone who began in the middle of the period before
  /// would seem to have improved by hundreds of percent, so that is no comparison either.
  StatsPeriod? before(DateTime now, {DateTime? since}) {
    if (range == StatsRange.all) return null;
    final from = switch (range) {
      StatsRange.month => DateTime(start.year, start.month - 1),
      StatsRange.year => DateTime(start.year - 1),
      _ => _plusDays(start, -daysBetween(start, end)),
    };
    if (since != null && daysBetween(from, since) >= 7) return null;
    var to = start;
    if (isRunning(now)) {
      final sameDays = _plusDays(from, daysBetween(start, elapsedEnd(now)));
      if (sameDays.isBefore(to)) to = sameDays;
    }
    return StatsPeriod._(range, from, to, step, weekStartDay);
  }

  /// The columns of a chart, without gaps. Only the first and the last can be cut off.
  List<({DateTime start, DateTime end})> get columns {
    final result = <({DateTime start, DateTime end})>[];
    var from = start;
    while (from.isBefore(end)) {
      final next = switch (step) {
        StatsStep.day => _plusDays(from, 1),
        StatsStep.week => addPeriods(
          TrainingPeriod.week,
          startOfPeriod(TrainingPeriod.week, from, weekStartDay: weekStartDay),
          1,
        ),
        StatsStep.month => DateTime(from.year, from.month + 1),
        StatsStep.year => DateTime(from.year + 1),
      };
      result.add((start: from, end: next.isBefore(end) ? next : end));
      from = next;
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is StatsPeriod &&
      other.range == range &&
      other.start == start &&
      other.end == end &&
      other.step == step &&
      other.weekStartDay == weekStartDay;

  @override
  int get hashCode => Object.hash(range, start, end, step, weekStartDay);
}

// ---- Sums

/// The sums of some workouts.
@immutable
class StrengthTotals {
  const StrengthTotals({
    this.workouts = 0,
    this.seconds = 0,
    this.timedWorkouts = 0,
    this.volumeGramReps = 0,
    this.completedSets = 0,
    this.reps = 0,
    this.exercises = 0,
    this.exerciseIds = const {},
    this.muscleIds = const {},
    this.days = const {},
  });

  factory StrengthTotals.of(Iterable<TrainingSession> sessions) {
    var workouts = 0, seconds = 0, timed = 0, volume = 0, sets = 0, reps = 0, exercises = 0;
    final exerciseIds = <String>{};
    final muscleIds = <String>{};
    final days = <DateTime>{};
    for (final s in sessions) {
      workouts++;
      days.add(s.day);
      if (s.durationSeconds > 0) {
        timed++;
        seconds += s.durationSeconds;
      }
      for (final e in s.exercises) {
        exercises++;
        exerciseIds.add(e.exerciseId);
        if (e.workingSets > 0) muscleIds.add(e.primaryMuscleId);
        volume += e.volumeGramReps;
        sets += e.completedSets;
        reps += e.reps;
      }
    }
    return StrengthTotals(
      workouts: workouts,
      seconds: seconds,
      timedWorkouts: timed,
      volumeGramReps: volume,
      completedSets: sets,
      reps: reps,
      exercises: exercises,
      exerciseIds: exerciseIds,
      muscleIds: muscleIds,
      days: days,
    );
  }

  final int workouts;
  final int seconds;

  /// Workouts that have a duration; only they count for the average.
  final int timedWorkouts;
  final int volumeGramReps;
  final int completedSets;
  final int reps;

  /// Exercises done, the same one again in every workout.
  final int exercises;

  /// The different ones among them.
  final Set<String> exerciseIds;

  /// Muscles that were the main muscle of a working set.
  final Set<String> muscleIds;
  final Set<DateTime> days;

  int? get averageSeconds => timedWorkouts == 0 ? null : (seconds / timedWorkouts).round();
}

/// How much a number changed, in percent. Null when there was nothing before: from zero there is
/// no percentage.
double? changeInPercent(num now, num before) => before <= 0 ? null : (now - before) / before * 100;

/// One column of the charts.
@immutable
class StatsColumn {
  const StatsColumn({
    required this.start,
    required this.end,
    required this.strength,
    this.cardio = const TrainingAmount(),
    this.sport = const TrainingAmount(),
  });

  final DateTime start;

  /// The first day after it.
  final DateTime end;
  final StrengthTotals strength;
  final TrainingAmount cardio;
  final TrainingAmount sport;

  int get sessions => strength.workouts + cardio.sessions + sport.sessions;
  int get seconds => strength.seconds + cardio.seconds + sport.seconds;
}

/// How often and how long.
@immutable
class TrainingAmount {
  const TrainingAmount({this.sessions = 0, this.seconds = 0});

  factory TrainingAmount.of(Iterable<ActivityLogEntity> activities) => TrainingAmount(
    sessions: activities.length,
    seconds: activities.fold(0, (sum, a) => sum + a.durationSeconds),
  );

  final int sessions;
  final int seconds;
}

/// An exercise with everything that was done of it.
@immutable
class ExerciseTotals {
  const ExerciseTotals({
    required this.exerciseId,
    required this.name,
    required this.workouts,
    required this.sets,
    required this.reps,
    required this.volumeGramReps,
    required this.lastDay,
  });

  final String exerciseId;

  /// As it was called in the latest workout.
  final String name;
  final int workouts;
  final int sets;
  final int reps;
  final int volumeGramReps;
  final DateTime lastDay;
}

/// The exercises of some workouts, the most frequent first.
List<ExerciseTotals> exerciseTotals(Iterable<TrainingSession> sessions) {
  final result = <String, ExerciseTotals>{};
  final seen = <String, Set<String>>{};
  for (final s in sessions) {
    for (final e in s.exercises) {
      final before = result[e.exerciseId];
      final workouts = seen.putIfAbsent(e.exerciseId, () => {})..add(s.id);
      final isLatest = before == null || !s.day.isBefore(before.lastDay);
      result[e.exerciseId] = ExerciseTotals(
        exerciseId: e.exerciseId,
        name: isLatest ? e.name : before.name,
        workouts: workouts.length,
        sets: (before?.sets ?? 0) + e.completedSets,
        reps: (before?.reps ?? 0) + e.reps,
        volumeGramReps: (before?.volumeGramReps ?? 0) + e.volumeGramReps,
        lastDay: isLatest ? s.day : before.lastDay,
      );
    }
  }
  return result.values.sorted((a, b) {
    for (final order in [
      b.workouts.compareTo(a.workouts),
      b.sets.compareTo(a.sets),
      a.name.compareTo(b.name),
    ]) {
      if (order != 0) return order;
    }
    return 0;
  });
}

/// How much of the training went to one muscle.
@immutable
class MuscleShare {
  const MuscleShare({
    required this.muscleId,
    required this.volumeGramReps,
    required this.sets,
    required this.workouts,
    required this.volumeShare,
    required this.setShare,
  });

  final String muscleId;

  /// The volume of the exercises whose main muscle this is, so that all muscles together make
  /// up exactly the total volume.
  final int volumeGramReps;

  /// Working sets, with part of a set for supporting muscles.
  final double sets;

  /// Workouts in which it was the main muscle of an exercise.
  final int workouts;

  /// 0 to 1.
  final double volumeShare;
  final double setShare;
}

/// Which muscles were trained and how much, the most trained first.
List<MuscleShare> muscleShares(Iterable<TrainingSession> sessions, {bool bySets = false}) {
  final volume = <String, int>{};
  final sets = <String, double>{};
  final workouts = <String, Set<String>>{};
  for (final s in sessions) {
    for (final e in s.exercises) {
      if (e.workingSets > 0) {
        volume[e.primaryMuscleId] = (volume[e.primaryMuscleId] ?? 0) + e.volumeGramReps;
        workouts.putIfAbsent(e.primaryMuscleId, () => {}).add(s.id);
      }
      e.setsByMuscle.forEach((id, count) => sets[id] = (sets[id] ?? 0) + count);
    }
  }
  final allVolume = volume.values.sum;
  final allSets = sets.values.sum;
  final result = [
    for (final id in {...volume.keys, ...sets.keys})
      if ((volume[id] ?? 0) > 0 || (sets[id] ?? 0) > 0)
        MuscleShare(
          muscleId: id,
          volumeGramReps: volume[id] ?? 0,
          sets: sets[id] ?? 0,
          workouts: workouts[id]?.length ?? 0,
          volumeShare: allVolume == 0 ? 0 : (volume[id] ?? 0) / allVolume,
          setShare: allSets == 0 ? 0 : (sets[id] ?? 0) / allSets,
        ),
  ];
  result.sort((a, b) {
    final byVolume = b.volumeGramReps.compareTo(a.volumeGramReps);
    final byCount = b.sets.compareTo(a.sets);
    final main = bySets ? byCount : byVolume;
    if (main != 0) return main;
    final other = bySets ? byVolume : byCount;
    return other != 0 ? other : a.muscleId.compareTo(b.muscleId);
  });
  return result;
}

// ---- Regularity

/// Weeks in a row with training. The running week can still be empty without ending the row.
({int current, int longest}) weekStreaks(
  Iterable<DateTime> days, {
  required DateTime now,
  int weekStartDay = DateTime.sunday,
}) {
  DateTime weekOf(DateTime day) => startOfPeriod(TrainingPeriod.week, day, weekStartDay: weekStartDay);
  final weeks = days.map(weekOf).toSet();
  if (weeks.isEmpty) return (current: 0, longest: 0);
  DateTime back(DateTime week) => addPeriods(TrainingPeriod.week, week, -1);

  final thisWeek = weekOf(now);
  var current = 0;
  for (var w = weeks.contains(thisWeek) ? thisWeek : back(thisWeek); weeks.contains(w); w = back(w)) {
    current++;
  }
  var longest = 0;
  for (final week in weeks) {
    if (weeks.contains(addPeriods(TrainingPeriod.week, week, 1))) continue; // not the end of a row
    var length = 0;
    for (var w = week; weeks.contains(w); w = back(w)) {
      length++;
    }
    longest = math.max(longest, length);
  }
  return (current: current, longest: longest);
}

/// How regularly someone trains, measured against the sessions per week they aim for. Counts all
/// training: gym, cardio and sport.
@immutable
class TrainingConsistency {
  const TrainingConsistency({
    required this.weeklyGoal,
    required this.monthlyGoal,
    required this.sessionsThisWeek,
    required this.sessionsThisMonth,
    required this.currentStreak,
    required this.longestStreak,
  });

  factory TrainingConsistency.of(
    Map<DateTime, TrainingDay> days, {
    required DateTime now,
    required int weeklyGoal,
    int weekStartDay = DateTime.sunday,
  }) {
    final today = dayOf(now);
    final month = DateTime(today.year, today.month);
    final streaks = weekStreaks(days.keys, now: now, weekStartDay: weekStartDay);
    int since(DateTime from) => days.entries
        .where((d) => !d.key.isBefore(from) && !d.key.isAfter(today))
        .fold(0, (sum, d) => sum + d.value.sessions);
    return TrainingConsistency(
      weeklyGoal: math.max(1, weeklyGoal),
      monthlyGoal: monthlyGoalOf(weeklyGoal, month),
      sessionsThisWeek: since(startOfPeriod(TrainingPeriod.week, today, weekStartDay: weekStartDay)),
      sessionsThisMonth: since(month),
      currentStreak: streaks.current,
      longestStreak: streaks.longest,
    );
  }

  /// Sessions per week the user aims for, and the same for the days of this month.
  final int weeklyGoal;
  final int monthlyGoal;
  final int sessionsThisWeek;
  final int sessionsThisMonth;

  /// Weeks in a row.
  final int currentStreak;
  final int longestStreak;

  /// 0 to 1.
  double get week => math.min(1, sessionsThisWeek / weeklyGoal);
  double get month => math.min(1, sessionsThisMonth / monthlyGoal);
}

/// The sessions of [period] against the weekly goal. A single day is judged by its week, and of a
/// month that is still running only the days so far.
({int done, int goal}) goalOf(
  StatsPeriod period,
  Map<DateTime, TrainingDay> days, {
  required DateTime now,
  required int weeklyGoal,
}) {
  final shown = period.range == StatsRange.today
      ? StatsPeriod.of(StatsRange.week, now: period.start, weekStartDay: period.weekStartDay)
      : period;
  final done = days.entries.where((d) => shown.contains(d.key)).fold(0, (sum, d) => sum + d.value.sessions);
  final length = shown.range == StatsRange.week ? 7 : daysBetween(shown.start, shown.elapsedEnd(now));
  return (done: done, goal: math.max(1, (math.max(1, weeklyGoal) * length / 7).round()));
}

/// The sessions of the last [count] weeks up to [last], the oldest first. Weeks before the first
/// training ever are left out.
List<({DateTime start, int sessions})> sessionsPerWeek(
  Map<DateTime, TrainingDay> days, {
  required DateTime last,
  required int count,
  int weekStartDay = DateTime.sunday,
}) {
  DateTime weekOf(DateTime day) => startOfPeriod(TrainingPeriod.week, day, weekStartDay: weekStartDay);
  final first = days.keys.minOrNull;
  if (first == null) return const [];
  final perWeek = <DateTime, int>{};
  days.forEach((day, d) => perWeek.update(weekOf(day), (n) => n + d.sessions, ifAbsent: () => d.sessions));
  final end = weekOf(last);
  return [
    for (var i = 1 - count; i <= 0; i++)
      if (addPeriods(TrainingPeriod.week, end, i) case final week when !week.isBefore(weekOf(first)))
        (start: week, sessions: perWeek[week] ?? 0),
  ];
}

/// A goal per week, for all days of a month.
int monthlyGoalOf(int weeklyGoal, DateTime month) => math.max(
  1,
  (math.max(1, weeklyGoal) *
          daysBetween(DateTime(month.year, month.month), DateTime(month.year, month.month + 1)) /
          7)
      .round(),
);

/// What was done on one day.
@immutable
class TrainingDay {
  const TrainingDay({this.gym = 0, this.cardio = 0, this.sport = 0, this.seconds = 0, this.volumeGramReps = 0});

  final int gym;
  final int cardio;
  final int sport;
  final int seconds;
  final int volumeGramReps;

  int get sessions => gym + cardio + sport;
}

Map<DateTime, TrainingDay> trainingDays(
  Iterable<TrainingSession> sessions,
  Iterable<ActivityLogEntity> activities,
) {
  final days = <DateTime, TrainingDay>{};
  void add(DateTime day, {int gym = 0, int cardio = 0, int sport = 0, int seconds = 0, int volume = 0}) {
    final d = days[day] ?? const TrainingDay();
    days[day] = TrainingDay(
      gym: d.gym + gym,
      cardio: d.cardio + cardio,
      sport: d.sport + sport,
      seconds: d.seconds + seconds,
      volumeGramReps: d.volumeGramReps + volume,
    );
  }

  for (final s in sessions) {
    add(s.day, gym: 1, seconds: s.durationSeconds, volume: s.volumeGramReps);
  }
  for (final a in activities) {
    final cardio = a.kind == ActivityKind.cardio;
    add(a.day, cardio: cardio ? 1 : 0, sport: cardio ? 0 : 1, seconds: a.durationSeconds);
  }
  return days;
}

// ---- All of it for one period

@immutable
class TrainingReport {
  const TrainingReport({
    required this.period,
    required this.totals,
    required this.before,
    required this.columns,
    required this.workoutsPerWeek,
    required this.weeks,
    required this.weeksTrained,
    required this.weeksWithGoal,
    required this.trainingDayCount,
  });

  factory TrainingReport.of({
    required Iterable<TrainingSession> sessions,
    Iterable<ActivityLogEntity> activities = const [],
    required StatsPeriod period,
    required DateTime now,
    int weeklyGoal = 4,
  }) {
    final within = sessions.where((s) => period.contains(s.day)).toList();
    final others = activities.where((a) => period.contains(a.day)).toList();
    final totals = StrengthTotals.of(within);
    // Someone who began in the middle of the period is measured from that day on.
    final firstEver = [
      for (final s in sessions) s.day,
      for (final a in activities) a.day,
    ].minOrNull;
    final previous = period.before(now, since: firstEver);
    final from = firstEver != null && firstEver.isAfter(period.start) ? firstEver : period.start;
    final to = period.elapsedEnd(now);
    final days = math.max(0, daysBetween(from, to));

    DateTime weekOf(DateTime day) =>
        startOfPeriod(TrainingPeriod.week, day, weekStartDay: period.weekStartDay);
    final perWeek = <DateTime, int>{};
    for (final day in [for (final s in within) s.day, for (final a in others) a.day]) {
      perWeek.update(weekOf(day), (count) => count + 1, ifAbsent: () => 1);
    }
    final thisWeek = weekOf(now);
    final goal = math.max(1, weeklyGoal);
    var weeks = 0, trained = 0, reached = 0;
    if (days > 0) {
      for (var w = weekOf(from); w.isBefore(to); w = addPeriods(TrainingPeriod.week, w, 1)) {
        final count = perWeek[w] ?? 0;
        // The running week is not held against anyone while it is still empty.
        if (w == thisWeek && count == 0) continue;
        weeks++;
        if (count > 0) trained++;
        if (count >= goal) reached++;
      }
    }

    // Each entry falls into exactly one column.
    final columns = period.columns;
    int indexOf(DateTime day) {
      var low = 0, high = columns.length - 1;
      while (low < high) {
        final middle = (low + high + 1) ~/ 2;
        if (columns[middle].start.isAfter(day)) {
          high = middle - 1;
        } else {
          low = middle;
        }
      }
      return low;
    }

    final sessionsAt = groupBy(within, (s) => indexOf(s.day));
    final othersAt = groupBy(others, (a) => indexOf(a.day));
    return TrainingReport(
      period: period,
      totals: totals,
      before: previous == null ? null : StrengthTotals.of(sessions.where((s) => previous.contains(s.day))),
      columns: [
        for (final (i, c) in columns.indexed)
          StatsColumn(
            start: c.start,
            end: c.end,
            strength: StrengthTotals.of(sessionsAt[i] ?? const []),
            cardio: TrainingAmount.of((othersAt[i] ?? const []).where((a) => a.kind == ActivityKind.cardio)),
            sport: TrainingAmount.of((othersAt[i] ?? const []).where((a) => a.kind == ActivityKind.sport)),
          ),
      ],
      workoutsPerWeek: totals.workouts == 0 ? 0 : totals.workouts / math.max(1, days / 7),
      weeks: weeks,
      weeksTrained: trained,
      weeksWithGoal: reached,
      trainingDayCount: {for (final s in within) s.day, for (final a in others) a.day}.length,
    );
  }

  final StatsPeriod period;
  final StrengthTotals totals;

  /// The same for the period before; null for all time.
  final StrengthTotals? before;
  final List<StatsColumn> columns;

  /// Average over the days that have passed, and at least one week.
  final double workoutsPerWeek;

  /// Weeks of the period that have begun, since the first training ever.
  final int weeks;

  /// Those with gym, cardio or sport.
  final int weeksTrained;

  /// Those with as many sessions as the weekly goal.
  final int weeksWithGoal;

  /// Days with gym, cardio or sport.
  final int trainingDayCount;

  /// All training: gym, cardio and sport.
  int get sessions => columns.fold(0, (sum, c) => sum + c.sessions);
  int get seconds => columns.fold(0, (sum, c) => sum + c.seconds);
}
