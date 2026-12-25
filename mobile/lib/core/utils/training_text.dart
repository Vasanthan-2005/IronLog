import 'package:flutter/material.dart' show DateUtils;
import 'package:intl/intl.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/exercise_progress.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/domain/services/workout_idle_rule.dart';

// How numbers and days of the training are written, everywhere in the app.

final _whole = NumberFormat('#,##0');

/// The units chosen in Settings.
typedef TrainingUnits = ({WeightUnit weight, DistanceUnit distance});

const defaultUnits = (weight: WeightUnit.kg, distance: DistanceUnit.km);

String formatCount(int count) => _whole.format(count);

/// "1 set" or "12 sets".
String countOf(int count, String one, [String? many]) => '${_whole.format(count)} ${count == 1 ? one : many ?? '${one}s'}';

/// "12,340 kg"
String formatVolume(int gramReps, WeightUnit unit) =>
    '${_whole.format(UnitConverter.gramsToWeight(gramReps, unit).round())} ${unit.label}';

/// "45 s", "1:30 min" or "1h 05m"
String formatHold(int seconds) => switch (seconds) {
  < 60 => '$seconds s',
  < 3600 => '${UnitConverter.formatDuration(seconds)} min',
  _ => UnitConverter.formatDuration(seconds),
};

/// "5.2 km"; what is shorter than a kilometre is told in metres.
String formatDistanceOf(int mm, DistanceUnit unit) => UnitConverter.formatDistance(
  mm,
  unit == DistanceUnit.km && mm < UnitConverter.mmPerKm ? DistanceUnit.m : unit,
);

/// "100 kg × 8", "12 reps", "1:30 min" or "5.2 km · 28:10 min"
String liftText(TrainingUnits units, {int? weightGrams, int? reps, int? distanceMm, int? durationSeconds}) {
  final weight = weightGrams == null || weightGrams == 0
      ? null
      : UnitConverter.formatWeight(weightGrams, units.weight);
  return [
    ?(weight != null && reps != null ? '$weight × $reps' : weight ?? (reps == null ? null : countOf(reps, 'rep'))),
    if (distanceMm != null && distanceMm > 0) formatDistanceOf(distanceMm, units.distance),
    if (durationSeconds != null && durationSeconds > 0) formatHold(durationSeconds),
  ].join(' · ');
}

String recordText(PersonalRecordType type, int value, TrainingUnits units) => switch (type) {
  PersonalRecordType.heaviestWeight ||
  PersonalRecordType.estimated1Rm => UnitConverter.formatWeight(value, units.weight),
  PersonalRecordType.bestSetVolume ||
  PersonalRecordType.bestWorkoutVolume => formatVolume(value, units.weight),
  PersonalRecordType.bestReps => countOf(value, 'rep'),
  PersonalRecordType.longestDuration => formatHold(value),
  PersonalRecordType.greatestDistance => formatDistanceOf(value, units.distance),
};

String progressText(ProgressMetric metric, int value, TrainingUnits units) => switch (metric) {
  ProgressMetric.weight || ProgressMetric.oneRepMax => UnitConverter.formatWeight(value, units.weight),
  ProgressMetric.bestSetVolume || ProgressMetric.sessionVolume => formatVolume(value, units.weight),
  ProgressMetric.bestSetReps || ProgressMetric.sessionReps => countOf(value, 'rep'),
  ProgressMetric.longestDuration || ProgressMetric.totalDuration => formatHold(value),
  ProgressMetric.distance => formatDistanceOf(value, units.distance),
};

/// What a routine asks for, equal sets together: "Warm-up: 1 × 10 reps", "3 × 8–12 reps, 60 kg".
List<String> targetLines(Iterable<RoutineSetEntity> sets, TrainingUnits units) {
  final lines = <(String kind, String target, int count)>[];
  for (final set in sets) {
    final kind = set.setType == SetType.normal ? '' : '${set.setType.label}: ';
    final target = _targetText(set, units);
    if (lines.lastOrNull case (final lastKind, final lastTarget, final count)
        when lastKind == kind && lastTarget == target) {
      lines.last = (kind, target, count + 1);
    } else {
      lines.add((kind, target, 1));
    }
  }
  return [
    for (final (kind, target, count) in lines) '$kind${target.isEmpty ? countOf(count, 'set') : '$count × $target'}',
  ];
}

String _targetText(RoutineSetEntity set, TrainingUnits units) => [
  if ((set.minReps, set.maxReps) case (final min?, final max?) when min != max)
    '$min–$max reps'
  else if (set.targetReps ?? set.maxReps case final reps?)
    countOf(reps, 'rep'),
  if (set.targetDurationSeconds case final seconds?) formatHold(seconds),
  if (set.targetDistanceMm case final mm?) formatDistanceOf(mm, units.distance),
  if (set.targetWeightGrams case final grams?) UnitConverter.formatWeight(grams, units.weight),
].join(', ');

/// The number that is drawn in a chart, in the unit chosen in Settings.
double progressNumber(ProgressMetric metric, int value, TrainingUnits units) => switch (metric) {
  ProgressMetric.weight ||
  ProgressMetric.oneRepMax ||
  ProgressMetric.bestSetVolume ||
  ProgressMetric.sessionVolume => UnitConverter.gramsToWeight(value, units.weight),
  ProgressMetric.distance => UnitConverter.mmToDistance(value, units.distance),
  _ => value.toDouble(),
};

// ---- Days

bool _sameYear(DateTime a, DateTime b) => a.year == b.year;

/// "Dec 23", with the year when it is not this one.
String formatDay(DateTime day, {DateTime? now}) =>
    (_sameYear(day, now ?? DateTime.now()) ? DateFormat.MMMd() : DateFormat.yMMMd()).format(day);

/// "10:05 AM" today, "Dec 23, 10:05 PM" on any other day.
String formatMoment(int ms, {DateTime? now}) {
  final at = DateTime.fromMillisecondsSinceEpoch(ms);
  final today = now ?? DateTime.now();
  final time = DateFormat.jm().format(at);
  return DateUtils.isSameDay(at, today) ? time : '${formatDay(at, now: today)}, $time';
}

/// Why a workout is over although nobody finished it.
String autoFinishedText(AutoFinishedWorkout workout, {DateTime? now}) =>
    'Nothing was logged for ${WorkoutIdleRule.limit.inMinutes} minutes, so it ended at '
    '${formatMoment(workout.endedAtMs, now: now)}.';

/// "Dec 20 – 26", "Nov 29 – Dec 5" or "Dec 29, 2025 – Jan 4, 2026".
String formatDays(DateTime first, DateTime last, {DateTime? now}) {
  if (first == last) return formatDay(first, now: now);
  if (!_sameYear(first, last)) return '${DateFormat.yMMMd().format(first)} – ${DateFormat.yMMMd().format(last)}';
  final end = first.month == last.month ? DateFormat.d().format(last) : DateFormat.MMMd().format(last);
  final year = _sameYear(last, now ?? DateTime.now()) ? '' : ', ${last.year}';
  return '${DateFormat.MMMd().format(first)} – $end$year';
}

/// The name of a period: "Today", "This week", "December 2026", "Sep 27 – Dec 26", "2026".
String periodTitle(StatsPeriod period, DateTime now) => switch (period.range) {
  StatsRange.today => switch (daysBetween(period.start, now)) {
    0 => 'Today',
    1 => 'Yesterday',
    _ => '${DateFormat.EEEE().format(period.start)}, ${formatDay(period.start, now: now)}',
  },
  StatsRange.week => period.contains(dayOf(now)) ? 'This week' : formatDays(period.start, period.lastDay, now: now),
  StatsRange.month => DateFormat.yMMMM().format(period.start),
  StatsRange.year => '${period.start.year}',
  StatsRange.all => 'All time',
  _ => formatDays(period.start, period.lastDay, now: now),
};

/// The name of one column of a chart: "Today", "Thu, Dec 24", "This week", "Dec 13 – 19",
/// "November 2026".
String columnTitle(StatsStep step, DateTime start, DateTime end, DateTime now) {
  final today = dayOf(now);
  final last = DateTime(end.year, end.month, end.day - 1);
  final isCurrent = !today.isBefore(start) && today.isBefore(end);
  return switch (step) {
    StatsStep.day => isCurrent ? 'Today' : '${DateFormat.E().format(start)}, ${formatDay(start, now: now)}',
    StatsStep.week => isCurrent ? 'This week' : formatDays(start, last, now: now),
    StatsStep.month => isCurrent ? 'This month' : DateFormat.yMMMM().format(start),
    StatsStep.year => '${start.year}',
  };
}

/// What stands below a column.
String columnLabel(StatsStep step, DateTime start, {bool isWeek = false}) => switch (step) {
  StatsStep.day => isWeek ? DateFormat.E().format(start) : DateFormat.d().format(start),
  StatsStep.week => DateFormat.MMMd().format(start),
  StatsStep.month => DateFormat.MMM().format(start),
  StatsStep.year => '${start.year}',
};
