import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

// What was reached so far, worked out from the finished workouts and the personal records as they
// are now. Nothing is stored: a deleted workout takes back what it alone had earned.

enum AchievementGroup {
  workouts('Workouts'),
  consistency('Consistency'),
  records('Personal Records'),
  volume('Weight Lifted'),
  muscles('Muscle Targets');

  const AchievementGroup(this.label);

  final String label;
}

/// What an achievement counts.
enum AchievementMeasure { workouts, daysInARow, weeksInARow, records, heavierLifts, biggestWorkouts, volume, targets }

@immutable
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.rule,
    required this.group,
    required this.measure,
    required this.goal,
    required this.reached,
    this.earnedAt,
    this.lastAt,
  });

  final String id;
  final String title;

  /// What it takes, in one sentence.
  final String rule;
  final AchievementGroup group;
  final AchievementMeasure measure;

  /// Counts, or gram-repetitions for [AchievementMeasure.volume].
  final int goal;
  final int reached;

  /// When it was reached for the first time; null while it is open.
  final DateTime? earnedAt;

  /// The latest time, for what can happen again and again.
  final DateTime? lastAt;

  bool get isEarned => earnedAt != null;

  /// Can be earned more than once: [reached] is how often.
  bool get isRepeatable => measure == AchievementMeasure.heavierLifts || measure == AchievementMeasure.biggestWorkouts;

  double get progress => isEarned ? 1 : (reached / goal).clamp(0, 1).toDouble();
}

@immutable
class Achievements {
  const Achievements(this.all);

  /// [sessions] are all finished workouts, the oldest first. [weekStartDay] is a [DateTime] weekday.
  factory Achievements.of({
    required List<TrainingSession> sessions,
    required List<RecentPersonalRecord> records,
    required DateTime today,
    int weekStartDay = DateTime.sunday,
    WeightUnit unit = WeightUnit.kg,
  }) {
    final byTime = [...sessions]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final recordsByTime = [...records]..sort((a, b) => a.achievedAtMs.compareTo(b.achievedAtMs));

    final workouts = [for (final s in byTime) (s.startedAt, 1)];
    final won = [for (final r in recordsByTime) (_timeOf(r), 1)];
    final volume = [for (final s in byTime) (s.startedAt, s.volumeGramReps)];
    final targets = _muscleTargets(byTime, weekStartDay);
    final days = _streaks([for (final s in byTime) s.startedAt], today: today, next: (day) => _plusDays(day, 1));
    final weeks = _streaks(
      [for (final s in byTime) s.startedAt],
      today: today,
      startOf: (at) => startOfPeriod(TrainingPeriod.week, at, weekStartDay: weekStartDay),
      next: (week) => addPeriods(TrainingPeriod.week, week, 1),
    );

    return Achievements([
      for (final goal in const [1, 10, 25, 50, 100, 250, 500])
        _counted(
          id: 'workouts-$goal',
          title: goal == 1 ? 'First Workout' : '$goal Workouts',
          rule: goal == 1 ? 'Finish your first workout.' : 'Finish $goal workouts.',
          group: AchievementGroup.workouts,
          measure: AchievementMeasure.workouts,
          goal: goal,
          events: workouts,
        ),
      for (final goal in const [3, 5, 7])
        _streak(
          id: 'days-$goal',
          title: '$goal-Day Streak',
          rule: 'Train on $goal days in a row.',
          measure: AchievementMeasure.daysInARow,
          goal: goal,
          streaks: days,
        ),
      for (final goal in const [4, 8, 12, 26, 52])
        _streak(
          id: 'weeks-$goal',
          title: '$goal-Week Streak',
          rule: 'Train at least once a week, $goal weeks in a row.',
          measure: AchievementMeasure.weeksInARow,
          goal: goal,
          streaks: weeks,
        ),
      for (final goal in const [1, 10, 25, 50, 100, 250])
        _counted(
          id: 'records-$goal',
          title: goal == 1 ? 'First Personal Record' : '$goal Personal Records',
          rule: goal == 1 ? 'Set your first personal record.' : 'Set $goal personal records.',
          group: AchievementGroup.records,
          measure: AchievementMeasure.records,
          goal: goal,
          events: won,
        ),
      _repeatable(
        id: 'heavier',
        title: 'Heavier Than Before',
        rule: 'Lift more weight in an exercise than ever before.',
        group: AchievementGroup.records,
        measure: AchievementMeasure.heavierLifts,
        times: _heavierLifts(recordsByTime),
      ),
      _repeatable(
        id: 'biggest',
        title: 'Biggest Workout Yet',
        rule: 'Lift more in one workout than in every workout before it.',
        group: AchievementGroup.volume,
        measure: AchievementMeasure.biggestWorkouts,
        times: _biggestWorkouts(byTime),
      ),
      for (final (amount, goal) in _volumeSteps(unit))
        _counted(
          id: 'volume-$amount-${unit.dbValue}',
          title: '$amount ${unit.label} Lifted',
          rule: 'Lift $amount ${unit.label} in all your workouts together: weight times repetitions.',
          group: AchievementGroup.volume,
          measure: AchievementMeasure.volume,
          goal: goal,
          events: volume,
        ),
      for (final goal in const [1, 3, 6, 12, 25, 50, 100])
        _counted(
          id: 'targets-$goal',
          title: goal == 1 ? 'First Muscle Target' : '$goal Muscle Targets',
          rule:
              '${goal == 1 ? 'Reach a muscle target' : 'Reach $goal muscle targets'}: '
              '$setsPerTarget working sets for one muscle group within a week.',
          group: AchievementGroup.muscles,
          measure: AchievementMeasure.targets,
          goal: goal,
          events: [for (final at in targets) (at, 1)],
        ),
    ]);
  }

  /// Working sets for a muscle group within a week that count as a reached target.
  static const setsPerTarget = 10;

  final List<Achievement> all;

  Iterable<Achievement> get earned => all.where((a) => a.isEarned);

  /// The one that was earned last; of several at once the largest.
  Achievement? get latest {
    Achievement? last;
    for (final a in earned) {
      if (last == null || !a.earnedAt!.isBefore(last.earnedAt!)) last = a;
    }
    return last;
  }

  List<Achievement> of(AchievementGroup group) => [
    for (final a in all)
      if (a.group == group) a,
  ];

  /// The open ones that are closest, at most one for everything that is counted.
  List<Achievement> next([int count = 3]) {
    final seen = <AchievementMeasure>{};
    final open = [
      for (final a in all)
        if (!a.isEarned && seen.add(a.measure)) a,
    ];
    final order = {for (final (i, a) in open.indexed) a: i};
    open.sort(
      (a, b) => switch (b.progress.compareTo(a.progress)) {
        0 => order[a]!.compareTo(order[b]!),
        final byProgress => byProgress,
      },
    );
    return open.take(count).toList();
  }

  /// What the workout that started at [start] has earned, for the first time or once more.
  List<Achievement> earnedAt(DateTime start) => [
    for (final a in all)
      if (a.earnedAt == start || (a.isRepeatable && a.lastAt == start)) a,
  ];
}

DateTime _timeOf(RecentPersonalRecord record) => DateTime.fromMillisecondsSinceEpoch(record.achievedAtMs);

DateTime _plusDays(DateTime day, int count) => DateTime(day.year, day.month, day.day + count);

/// Round amounts in the unit of the user, with what they are in gram-repetitions.
List<(String, int)> _volumeSteps(WeightUnit unit) => [
  for (final (name, amount) in switch (unit) {
    WeightUnit.kg => const [
      ('10,000', 10000),
      ('50,000', 50000),
      ('100,000', 100000),
      ('250,000', 250000),
      ('500,000', 500000),
      ('1,000,000', 1000000),
    ],
    WeightUnit.lb => const [
      ('25,000', 25000),
      ('100,000', 100000),
      ('250,000', 250000),
      ('500,000', 500000),
      ('1,000,000', 1000000),
      ('2,000,000', 2000000),
    ],
  })
    (name, unit == WeightUnit.kg ? amount * 1000 : (amount * 453.59237).ceil()),
];

/// Reached when the [events] add up to [goal].
Achievement _counted({
  required String id,
  required String title,
  required String rule,
  required AchievementGroup group,
  required AchievementMeasure measure,
  required int goal,
  required List<(DateTime, int)> events,
}) {
  var sum = 0;
  DateTime? earnedAt;
  for (final (at, amount) in events) {
    sum += amount;
    if (earnedAt == null && sum >= goal) earnedAt = at;
  }
  return Achievement(
    id: id,
    title: title,
    rule: rule,
    group: group,
    measure: measure,
    goal: goal,
    reached: sum,
    earnedAt: earnedAt,
  );
}

Achievement _repeatable({
  required String id,
  required String title,
  required String rule,
  required AchievementGroup group,
  required AchievementMeasure measure,
  required List<DateTime> times,
}) => Achievement(
  id: id,
  title: title,
  rule: rule,
  group: group,
  measure: measure,
  goal: 1,
  reached: times.length,
  earnedAt: times.firstOrNull,
  lastAt: times.lastOrNull,
);

/// Every length a streak had, with the workout that made it that long, and the one that still runs.
typedef _Streaks = ({List<(int length, DateTime at)> lengths, int running});

_Streaks _streaks(
  List<DateTime> times, {
  required DateTime today,
  DateTime Function(DateTime at) startOf = dayOf,
  required DateTime Function(DateTime start) next,
}) {
  final lengths = <(int, DateTime)>[];
  DateTime? last;
  var length = 0;
  for (final at in times) {
    final start = startOf(at);
    if (start == last) continue;
    length = last != null && next(last) == start ? length + 1 : 1;
    last = start;
    lengths.add((length, at));
  }
  // Today, or this week, may still follow.
  final now = startOf(today);
  final goesOn = last != null && (last == now || next(last) == now);
  return (lengths: lengths, running: goesOn ? length : 0);
}

Achievement _streak({
  required String id,
  required String title,
  required String rule,
  required AchievementMeasure measure,
  required int goal,
  required _Streaks streaks,
}) {
  final earned = streaks.lengths.where((s) => s.$1 >= goal).firstOrNull;
  return Achievement(
    id: id,
    title: title,
    rule: rule,
    group: AchievementGroup.consistency,
    measure: measure,
    goal: goal,
    // What is open starts again after a break.
    reached: earned == null
        ? streaks.running
        : streaks.lengths.fold(0, (longest, s) => s.$1 > longest ? s.$1 : longest),
    earnedAt: earned?.$2,
  );
}

/// The workouts with a weight record in an exercise that had one before. [records] by time.
List<DateTime> _heavierLifts(List<RecentPersonalRecord> records) {
  final best = <String, (int grams, int atMs)>{};
  final times = <int>{};
  for (final r in records) {
    if (r.recordType != PersonalRecordType.heaviestWeight) continue;
    final before = best[r.exerciseId];
    if (before != null && r.valuePrimary > before.$1 && r.achievedAtMs > before.$2) times.add(r.achievedAtMs);
    if (before == null || r.valuePrimary > before.$1) best[r.exerciseId] = (r.valuePrimary, r.achievedAtMs);
  }
  return [for (final ms in times) DateTime.fromMillisecondsSinceEpoch(ms)];
}

/// The workouts that beat all before them. The first one has nothing to beat.
List<DateTime> _biggestWorkouts(List<TrainingSession> sessions) {
  final times = <DateTime>[];
  var most = 0;
  for (final s in sessions) {
    final volume = s.volumeGramReps;
    if (most > 0 && volume > most) times.add(s.startedAt);
    if (volume > most) most = volume;
  }
  return times;
}

/// When a muscle group got enough sets within a week, once for every group and week.
List<DateTime> _muscleTargets(List<TrainingSession> sessions, int weekStartDay) {
  final times = <DateTime>[];
  final sets = <String, double>{};
  DateTime? week;
  for (final s in sessions) {
    final start = startOfPeriod(TrainingPeriod.week, s.startedAt, weekStartDay: weekStartDay);
    if (start != week) {
      week = start;
      sets.clear();
    }
    for (final exercise in s.exercises) {
      for (final MapEntry(key: muscle, value: count) in exercise.setsByMuscle.entries) {
        final before = sets[muscle] ?? 0;
        final after = sets[muscle] = before + count;
        if (before < Achievements.setsPerTarget && after >= Achievements.setsPerTarget) times.add(s.startedAt);
      }
    }
  }
  return times;
}
