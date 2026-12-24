import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';

// Everything here is worked out from the entries themselves whenever they change,
// so an edited or deleted entry can never leave an old total or record behind.

/// Sums of some entries. Distance, climb and calories only cover the entries that
/// have them: nothing is estimated.
@immutable
class ActivityTotals {
  const ActivityTotals({
    this.count = 0,
    this.durationSeconds = 0,
    this.distanceMeters = 0,
    this.elevationGainMm = 0,
    this.caloriesKcal = 0,
    this.activeDays = 0,
  });

  factory ActivityTotals.of(Iterable<ActivityLogEntity> entries) {
    var count = 0, seconds = 0, meters = 0, climb = 0, kcal = 0;
    final days = <DateTime>{};
    for (final a in entries) {
      count++;
      seconds += a.durationSeconds;
      meters += a.distanceMeters ?? 0;
      climb += a.elevationGainMm ?? 0;
      kcal += a.caloriesKcal ?? 0;
      days.add(a.day);
    }
    return ActivityTotals(
      count: count,
      durationSeconds: seconds,
      distanceMeters: meters,
      elevationGainMm: climb,
      caloriesKcal: kcal,
      activeDays: days.length,
    );
  }

  final int count;
  final int durationSeconds;
  final int distanceMeters;
  final int elevationGainMm;
  final int caloriesKcal;
  final int activeDays;
}

/// A calendar week or month.
enum TrainingPeriod { week, month }

DateTime startOfPeriod(TrainingPeriod period, DateTime date, {int weekStartDay = DateTime.sunday}) => switch (period) {
  // Counting days, not hours: a week with a clock change has 167 or 169 of them.
  TrainingPeriod.week => DateTime(date.year, date.month, date.day - (date.weekday - weekStartDay + 7) % 7),
  TrainingPeriod.month => DateTime(date.year, date.month),
};

DateTime addPeriods(TrainingPeriod period, DateTime start, int count) => switch (period) {
  TrainingPeriod.week => DateTime(start.year, start.month, start.day + 7 * count),
  TrainingPeriod.month => DateTime(start.year, start.month + count),
};

@immutable
class ActivityBucket {
  const ActivityBucket({required this.start, required this.end, required this.totals});

  final DateTime start;

  /// The first moment after it.
  final DateTime end;
  final ActivityTotals totals;
}

/// The last [count] weeks or months up to today, the current one last. Periods
/// without an entry are included as zero.
List<ActivityBucket> activityBuckets(
  Iterable<ActivityLogEntity> entries, {
  required TrainingPeriod period,
  required int count,
  required DateTime now,
  int weekStartDay = DateTime.sunday,
}) {
  final byStart = groupBy(entries, (a) => startOfPeriod(period, a.day, weekStartDay: weekStartDay));
  final current = startOfPeriod(period, now, weekStartDay: weekStartDay);
  return [
    for (var i = count - 1; i >= 0; i--)
      if (addPeriods(period, current, -i) case final start)
        ActivityBucket(
          start: start,
          end: addPeriods(period, start, 1),
          totals: ActivityTotals.of(byStart[start] ?? const []),
        ),
  ];
}

/// How regularly something is done.
@immutable
class ActivityFrequency {
  const ActivityFrequency({this.perWeek = 0, this.weeks = 0, this.currentStreak = 0, this.longestStreak = 0});

  /// Average entries per week over the last [weeks] weeks, this week included. A
  /// person who started more recently is measured from their first week.
  final double perWeek;
  final int weeks;

  /// Weeks in a row with at least one entry. The current week can still be empty.
  final int currentStreak;
  final int longestStreak;
}

ActivityFrequency activityFrequency(
  Iterable<ActivityLogEntity> entries, {
  required DateTime now,
  int weekStartDay = DateTime.sunday,
  int window = 8,
}) {
  final perWeek = <DateTime, int>{};
  for (final a in entries) {
    final week = startOfPeriod(TrainingPeriod.week, a.day, weekStartDay: weekStartDay);
    perWeek[week] = (perWeek[week] ?? 0) + 1;
  }
  if (perWeek.isEmpty) return const ActivityFrequency();
  final current = startOfPeriod(TrainingPeriod.week, now, weekStartDay: weekStartDay);
  final first = perWeek.keys.reduce((a, b) => a.isBefore(b) ? a : b);

  DateTime week(int back) => addPeriods(TrainingPeriod.week, current, -back);
  var weeks = 0, recent = 0;
  while (weeks < window && !week(weeks).isBefore(first)) {
    recent += perWeek[week(weeks)] ?? 0;
    weeks++;
  }
  var streak = 0;
  for (var i = perWeek.containsKey(current) ? 0 : 1; perWeek.containsKey(week(i)); i++) {
    streak++;
  }
  var longest = 0, run = 0;
  for (var w = first; !w.isAfter(current); w = addPeriods(TrainingPeriod.week, w, 1)) {
    run = perWeek.containsKey(w) ? run + 1 : 0;
    if (run > longest) longest = run;
  }
  return ActivityFrequency(
    perWeek: weeks == 0 ? 0 : recent / weeks,
    weeks: weeks,
    currentStreak: streak,
    longestStreak: longest,
  );
}

/// What progress and records are kept for: one activity, or all activities of a
/// group whose distances can be compared. "Other" entries are told apart by name.
@immutable
class ActivitySubject {
  const ActivitySubject.type(ActivityType this.type, [this.name = '']) : group = null;
  const ActivitySubject.group(ActivityGroup this.group) : type = null, name = '';

  factory ActivitySubject.of(ActivityLogEntity a) => ActivitySubject.type(a.type, a.type.isCustom ? a.name.trim() : '');

  final ActivityType? type;
  final ActivityGroup? group;

  /// The user's own name of an "Other" activity.
  final String name;

  String get label => group != null ? 'All ${group!.label}' : (name.isEmpty ? type!.label : name);

  /// What the entries can have; for a group, what its most general activity has.
  ActivityType get lead => type ?? ActivityType.ofGroup(group!).first;

  bool includes(ActivityLogEntity a) => group != null
      ? a.type.group == group
      : a.type == type && (!a.type.isCustom || a.name.trim().toLowerCase() == name.toLowerCase());

  @override
  bool operator ==(Object other) =>
      other is ActivitySubject &&
      other.type == type &&
      other.group == group &&
      other.name.toLowerCase() == name.toLowerCase();

  @override
  int get hashCode => Object.hash(type, group, name.toLowerCase());
}

/// Everything the user has logged, the most frequent first. A group comes before its
/// activities once more than one of them was used.
List<({ActivitySubject subject, int count})> activitySubjects(Iterable<ActivityLogEntity> entries) {
  final counts = <ActivitySubject, int>{};
  final groupCounts = <ActivityGroup, int>{};
  for (final a in entries) {
    final subject = ActivitySubject.of(a);
    counts[subject] = (counts[subject] ?? 0) + 1;
    groupCounts[a.type.group] = (groupCounts[a.type.group] ?? 0) + 1;
  }
  final result = <({ActivitySubject subject, int count, int rank})>[];
  for (final MapEntry(key: subject, value: count) in counts.entries) {
    final group = subject.type!.group;
    // Activities of a comparable group stay together, sorted by the size of the group.
    result.add((subject: subject, count: count, rank: group.isComparable ? groupCounts[group]! : count));
  }
  for (final MapEntry(key: group, value: count) in groupCounts.entries) {
    if (!group.isComparable || counts.keys.where((s) => s.type!.group == group).length < 2) continue;
    result.add((subject: ActivitySubject.group(group), count: count, rank: count));
  }
  result.sort((a, b) {
    int groupOf(ActivitySubject s) => (s.group ?? s.type!.group).index;
    if (a.rank != b.rank) return b.rank - a.rank;
    if (groupOf(a.subject) != groupOf(b.subject)) return groupOf(a.subject) - groupOf(b.subject);
    if (a.count != b.count) return b.count - a.count;
    if ((a.subject.group == null) != (b.subject.group == null)) return a.subject.group != null ? -1 : 1;
    return a.subject.label.compareTo(b.subject.label);
  });
  return [for (final r in result) (subject: r.subject, count: r.count)];
}

/// The activities that were logged, each once, the one logged last first.
List<ActivitySubject> recentSubjects(Iterable<ActivityLogEntity> entries) {
  final latestFirst = entries.toList()..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
  return {for (final a in latestFirst) ActivitySubject.of(a)}.toList();
}

/// Workouts and activities in one list, the latest first.
List<Object> latestFirst(Iterable<WorkoutEntity> workouts, Iterable<ActivityLogEntity> activities) {
  int at(Object e) => e is WorkoutEntity ? e.startedAtMs : (e as ActivityLogEntity).startedLocal.millisecondsSinceEpoch;
  return <Object>[...workouts, ...activities]..sort((a, b) => at(b).compareTo(at(a)));
}

enum ActivityRecordKind {
  /// The entry with the greatest distance.
  distance,

  /// The entry that took longest.
  duration,

  /// The entry with the best average over its whole distance, among entries of at
  /// least `minMeters`. A fast part of a longer entry does not count.
  pace,

  /// The entry with the most metres climbed.
  elevation,
}

@immutable
class ActivityRecord {
  const ActivityRecord({required this.kind, required this.entry, this.minMeters});

  final ActivityRecordKind kind;
  final ActivityLogEntity entry;

  /// Only for [ActivityRecordKind.pace].
  final int? minMeters;
}

/// The best entry of each kind. When two are equal the earlier one keeps the record.
List<ActivityRecord> activityRecords(Iterable<ActivityLogEntity> entries, ActivityProfile profile) {
  final oldestFirst = entries.toList()..sort((a, b) => a.startedLocal.compareTo(b.startedLocal));
  ActivityLogEntity? best(num? Function(ActivityLogEntity) value) {
    ActivityLogEntity? found;
    num top = 0;
    for (final a in oldestFirst) {
      final v = value(a) ?? 0;
      if (v > top) {
        top = v;
        found = a;
      }
    }
    return found;
  }

  final distance = best((a) => a.distanceMeters);
  final duration = best((a) => a.durationSeconds);
  final elevation = best((a) => a.elevationGainMm);
  final paces = <ActivityRecord>[];
  if (profile.rates.isNotEmpty) {
    for (final meters in profile.paceDistances) {
      final fastest = best((a) => (a.distanceMeters ?? 0) >= meters ? a.metersPerSecond : null);
      if (fastest == null) break;
      // The same entry over a longer minimum says more.
      if (paces.isNotEmpty && paces.last.entry.id == fastest.id) paces.removeLast();
      paces.add(ActivityRecord(kind: ActivityRecordKind.pace, entry: fastest, minMeters: meters));
    }
  }
  return [
    if (distance != null) ActivityRecord(kind: ActivityRecordKind.distance, entry: distance),
    if (duration != null) ActivityRecord(kind: ActivityRecordKind.duration, entry: duration),
    ...paces,
    if (elevation != null) ActivityRecord(kind: ActivityRecordKind.elevation, entry: elevation),
  ];
}

/// The records [entry] holds for its activity. A record needs something to compare
/// with, so the first entry of an activity holds none.
List<ActivityRecord> recordsHeldBy(ActivityLogEntity entry, Iterable<ActivityLogEntity> all) {
  final subject = ActivitySubject.of(entry);
  final comparable = all.where(subject.includes).toList();
  if (comparable.length < 2) return const [];
  return activityRecords(comparable, entry.type.profile).where((r) => r.entry.id == entry.id).toList();
}

/// Sessions, time and days of one kind of training.
@immutable
class TrainingTotals {
  const TrainingTotals({this.sessions = 0, this.seconds = 0, this.days = const {}});

  factory TrainingTotals._of(List<(DateTime, int)> sessions) => TrainingTotals(
    sessions: sessions.length,
    seconds: sessions.fold(0, (sum, s) => sum + s.$2),
    days: {for (final s in sessions) s.$1},
  );

  final int sessions;
  final int seconds;
  final Set<DateTime> days;
}

/// Gym, cardio and sports side by side, and together.
@immutable
class TrainingSummary {
  const TrainingSummary({
    this.gym = const TrainingTotals(),
    this.cardio = const TrainingTotals(),
    this.sport = const TrainingTotals(),
  });

  factory TrainingSummary.of({
    required Iterable<WorkoutEntity> workouts,
    required Iterable<ActivityLogEntity> activities,
  }) {
    TrainingTotals totals(ActivityKind kind) => TrainingTotals._of([
      for (final a in activities)
        if (a.kind == kind) (a.day, a.durationSeconds),
    ]);
    return TrainingSummary(
      gym: TrainingTotals._of([for (final w in workouts) (_dayOf(w), w.durationSeconds)]),
      cardio: totals(ActivityKind.cardio),
      sport: totals(ActivityKind.sport),
    );
  }

  final TrainingTotals gym;
  final TrainingTotals cardio;
  final TrainingTotals sport;

  int get sessions => gym.sessions + cardio.sessions + sport.sessions;
  int get seconds => gym.seconds + cardio.seconds + sport.seconds;

  /// A day with both gym and cardio counts once.
  int get activeDays => {...gym.days, ...cardio.days, ...sport.days}.length;
}

DateTime _dayOf(WorkoutEntity w) {
  final at = DateTime.fromMillisecondsSinceEpoch(w.startedAtMs);
  return DateTime(at.year, at.month, at.day);
}

/// The last [count] weeks or months of all training, the current one last.
List<({DateTime start, TrainingSummary summary})> trainingBuckets({
  required Iterable<WorkoutEntity> workouts,
  required Iterable<ActivityLogEntity> activities,
  required TrainingPeriod period,
  required int count,
  required DateTime now,
  int weekStartDay = DateTime.sunday,
}) {
  DateTime startOf(DateTime day) => startOfPeriod(period, day, weekStartDay: weekStartDay);
  final gym = groupBy(workouts, (w) => startOf(_dayOf(w)));
  final others = groupBy(activities, (a) => startOf(a.day));
  final current = startOf(now);
  return [
    for (var i = count - 1; i >= 0; i--)
      if (addPeriods(period, current, -i) case final start)
        (
          start: start,
          summary: TrainingSummary.of(workouts: gym[start] ?? const [], activities: others[start] ?? const []),
        ),
  ];
}
