import 'package:flutter/foundation.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

// The progress of one exercise, worked out from its logged sets.

/// What can be followed from one workout to the next.
enum ProgressMetric {
  weight('Heaviest Weight', 'Weight'),
  oneRepMax('One Rep Max', 'Est. 1RM'),
  bestSetReps('Most Reps (Set)', 'Reps'),
  sessionReps('Total Reps', 'Total reps'),
  bestSetVolume('Best Set Volume', 'Set volume'),
  sessionVolume('Session Volume', 'Volume'),
  longestDuration('Longest Duration', 'Longest'),
  totalDuration('Total Duration', 'Time'),
  distance('Greatest Distance', 'Distance');

  const ProgressMetric(this.label, this.shortLabel);

  final String label;
  final String shortLabel;

  /// Those that say something about an exercise of this type, the most telling first.
  static List<ProgressMetric> of(ExerciseType type) => switch (type) {
    ExerciseType.weightedReps => const [
      weight,
      oneRepMax,
      bestSetReps,
      sessionVolume,
      bestSetVolume,
      sessionReps,
    ],
    ExerciseType.bodyweightReps || ExerciseType.assistedBodyweight => const [
      bestSetReps,
      sessionReps,
      sessionVolume,
    ],
    ExerciseType.duration => const [longestDuration, totalDuration],
    ExerciseType.distance || ExerciseType.cardio => const [distance, totalDuration],
  };
}

/// One workout in which the exercise was done.
@immutable
class ProgressPoint {
  const ProgressPoint({required this.entry, required this.value});

  final ExerciseHistoryEntry entry;

  /// Grams, gram-repetitions, repetitions, seconds or millimetres, depending on the metric.
  final int value;

  DateTime get date => DateTime.fromMillisecondsSinceEpoch(entry.performedAtMs, isUtc: true).toLocal();
}

/// The working sets of a workout; warm-up sets only where there is nothing else.
List<ExerciseHistorySetItem> workingSetsOf(ExerciseHistoryEntry entry) {
  final working = [
    for (final s in entry.sets)
      if (s.setType != SetType.warmup) s,
  ];
  return working.isEmpty ? entry.sets : working;
}

/// The value of [metric] in one workout; null when nothing was logged for it.
int? progressValue(ProgressMetric metric, ExerciseHistoryEntry entry, ExerciseType type) {
  final sets = workingSetsOf(entry);
  int best(int? Function(ExerciseHistorySetItem s) of) =>
      sets.fold(0, (top, s) => (of(s) ?? 0) > top ? of(s)! : top);
  int sum(int? Function(ExerciseHistorySetItem s) of) => sets.fold(0, (sum, s) => sum + (of(s) ?? 0));

  final value = switch (metric) {
    ProgressMetric.weight => best((s) => s.weightGrams),
    ProgressMetric.oneRepMax => best(
      (s) => UnitConverter.calculateEstimated1RmGrams(
        exerciseType: type,
        weightGrams: s.weightGrams,
        reps: s.reps,
      ),
    ),
    ProgressMetric.bestSetReps => best((s) => s.reps),
    ProgressMetric.sessionReps => sum((s) => s.reps),
    ProgressMetric.bestSetVolume => best(
      (s) => UnitConverter.calculateSetVolumeGramReps(
        exerciseType: type,
        weightGrams: s.weightGrams,
        reps: s.reps,
      ),
    ),
    ProgressMetric.sessionVolume =>
      entry.totalVolumeGramReps > 0 ? entry.totalVolumeGramReps : entry.estimatedEffectiveVolumeGramReps,
    ProgressMetric.longestDuration => best((s) => s.durationSeconds),
    ProgressMetric.totalDuration => sum((s) => s.durationSeconds),
    ProgressMetric.distance => best((s) => s.distanceMm),
  };
  return value > 0 ? value : null;
}

/// How [metric] developed, the oldest workout first. Days are local; both ends are optional and
/// [end] is the first day that no longer counts.
List<ProgressPoint> progressOf(
  ProgressMetric metric,
  Iterable<ExerciseHistoryEntry> history,
  ExerciseType type, {
  DateTime? start,
  DateTime? end,
}) {
  final points = [
    for (final entry in history)
      if (progressValue(metric, entry, type) case final value?) ProgressPoint(entry: entry, value: value),
  ];
  return [
    for (final p in points)
      if ((start == null || !p.date.isBefore(start)) && (end == null || p.date.isBefore(end))) p,
  ]..sort((a, b) => a.entry.performedAtMs.compareTo(b.entry.performedAtMs));
}

/// The highest point; when it was reached more than once, the first time.
ProgressPoint? bestOf(Iterable<ProgressPoint> points) {
  ProgressPoint? best;
  for (final p in points) {
    if (best == null ||
        p.value > best.value ||
        (p.value == best.value && p.entry.performedAtMs < best.entry.performedAtMs)) {
      best = p;
    }
  }
  return best;
}

/// The latest workout next to the one before it.
@immutable
class SessionComparison {
  const SessionComparison({required this.metric, required this.latest, this.previous});

  final ProgressMetric metric;
  final int latest;

  /// Null when the workout before has nothing to compare with.
  final int? previous;

  int? get difference => previous == null ? null : latest - previous!;
}

/// Compares the two latest workouts in everything that both or the latest one have.
List<SessionComparison> compareLatest(Iterable<ExerciseHistoryEntry> history, ExerciseType type) {
  final latestFirst = history.toList()..sort((a, b) => b.performedAtMs.compareTo(a.performedAtMs));
  if (latestFirst.isEmpty) return const [];
  final before = latestFirst.length > 1 ? latestFirst[1] : null;
  return [
    for (final metric in ProgressMetric.of(type))
      if (progressValue(metric, latestFirst.first, type) case final value?)
        SessionComparison(
          metric: metric,
          latest: value,
          previous: before == null ? null : progressValue(metric, before, type),
        ),
  ];
}
