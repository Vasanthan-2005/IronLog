import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

/// How an exercise has developed: its best set of the last weeks against that of the weeks before.
@immutable
class ExerciseTrend {
  const ExerciseTrend({
    required this.exerciseId,
    required this.name,
    required this.muscleSlug,
    required this.change,
    required this.hardSets,
  });

  final String exerciseId;
  final String name;
  final String muscleSlug;

  /// 0.05 for five percent more. By the estimated best single lift, or by the repetitions of a set
  /// for exercises without a weight.
  final double change;
  final double hardSets;

  /// Less than this is no difference: one repetition more or less already makes three percent.
  static const double noticeable = 0.01;

  bool get isUp => change >= noticeable;
  bool get isDown => change <= -noticeable;
}

@immutable
class MuscleTrend {
  const MuscleTrend({required this.slug, required this.name, required this.change});

  final String slug;
  final String name;

  /// Average of its exercises, those with more sets counting more.
  final double change;
}

@immutable
class NeglectedMuscle {
  const NeglectedMuscle({required this.slug, required this.name, required this.hardSetsPerWeek});

  final String slug;
  final String name;
  final double hardSetsPerWeek;
}

/// How much of the training was one exercise.
@immutable
class ExerciseShare {
  const ExerciseShare({required this.exerciseId, required this.name, required this.share});

  final String exerciseId;
  final String name;

  /// Of all hard sets, 0 to 1.
  final double share;
}

/// What the numbers mean: is it getting better, and what is missing. Strength and habits do not
/// change within days, so this always compares the last four weeks with the four before.
@immutable
class TrainingInsights {
  const TrainingInsights({
    required this.hasHabit,
    required this.trends,
    required this.improving,
    required this.neglected,
    required this.sessionsPerWeek,
    required this.sessionsPerWeekBefore,
  });

  factory TrainingInsights.of(
    Iterable<TrainingSession> sessions, {

    /// Days of all training, also cardio and sports.
    required Map<DateTime, TrainingDay> days,

    /// The first day that does not count any more.
    required DateTime until,
  }) {
    final from = DateTime(until.year, until.month, until.day - weeks * 7);
    final before = DateTime(until.year, until.month, until.day - weeks * 14);
    final now = sessions.where((s) => !s.day.isBefore(from) && s.day.isBefore(until)).toList();
    final earlier = sessions.where((s) => !s.day.isBefore(before) && s.day.isBefore(from)).toList();
    final first = days.keys.minOrNull;

    final trends = _trends(now, earlier);
    final names = {for (final m in AnatomyCatalog.subMuscles) m.parentSlug: m.parentName};
    final improving = [
      for (final group in groupBy(trends, (t) => t.muscleSlug).entries)
        if (names[group.key] case final name?) MuscleTrend(slug: group.key, name: name, change: _average(group.value)),
    ].where((m) => m.change >= ExerciseTrend.noticeable).sorted((a, b) => b.change.compareTo(a.change));

    // Someone who has only just begun has not neglected anything yet.
    final hasHabit = now.length >= 4 && first != null && daysBetween(first, until) >= 14;
    final trainedWeeks = first == null ? 1.0 : (daysBetween(first, until) / 7).clamp(1.0, weeks.toDouble());
    final hardSets = muscleActivation(now, weeks: trainedWeeks).hardSetsByParent;
    final neglected = !hasHabit
        ? const <NeglectedMuscle>[]
        : [
            for (final MapEntry(key: slug, value: name) in names.entries)
              // The forearms work along with every pull.
              if (slug != 'forearms')
                if ((hardSets[slug] ?? 0) / trainedWeeks case final sets when sets < fewSets)
                  NeglectedMuscle(slug: slug, name: name, hardSetsPerWeek: sets),
          ].sorted((a, b) => a.hardSetsPerWeek.compareTo(b.hardSetsPerWeek));

    int count(DateTime from, DateTime to) => days.entries
        .where((d) => !d.key.isBefore(from) && d.key.isBefore(to))
        .fold(0, (sum, d) => sum + d.value.sessions);
    return TrainingInsights(
      hasHabit: hasHabit,
      trends: trends,
      improving: improving,
      neglected: neglected,
      sessionsPerWeek: count(from, until) / trainedWeeks,
      sessionsPerWeekBefore: first == null || first.isAfter(before.add(const Duration(days: 6)))
          ? null
          : count(before, from) / weeks,
    );
  }

  /// Length of each of the two times that are compared.
  static const int weeks = 4;

  /// Fewer hard sets a week than this hardly make a muscle grow.
  static const double fewSets = 3;

  /// Enough training to say what is missing.
  final bool hasHabit;

  /// Exercises done in both times, the greatest gain first.
  final List<ExerciseTrend> trends;
  final List<MuscleTrend> improving;

  /// Muscles with little or no training, the least trained first.
  final List<NeglectedMuscle> neglected;
  final double sessionsPerWeek;

  /// Null when there was not yet training for as long.
  final double? sessionsPerWeekBefore;

  Iterable<ExerciseTrend> get up => trends.where((t) => t.isUp);
  Iterable<ExerciseTrend> get down => trends.where((t) => t.isDown);

  static List<ExerciseTrend> _trends(List<TrainingSession> now, List<TrainingSession> earlier) {
    final recent = _bests(now), previous = _bests(earlier);
    return [
      for (final MapEntry(key: id, value: best) in recent.entries)
        if (previous[id] case final old?)
          if ((best.load, old.load) case (final a?, final b?) when a > 0 && b > 0)
            best.trend(a / b - 1)
          else if (best.load == null && old.load == null && best.reps > 0 && old.reps > 0)
            best.trend(best.reps / old.reps - 1),
    ].sorted((a, b) => b.change.compareTo(a.change));
  }

  static Map<String, _Best> _bests(List<TrainingSession> sessions) {
    final result = <String, _Best>{};
    for (final s in sessions) {
      for (final e in s.exercises) {
        if (e.workingSets <= 0) continue;
        (result[e.exerciseId] ??= _Best(e)).add(e);
      }
    }
    return result;
  }

  static double _average(List<ExerciseTrend> trends) {
    final weight = trends.map((t) => t.hardSets).sum;
    if (weight <= 0) return trends.map((t) => t.change).average;
    return trends.map((t) => t.change * t.hardSets).sum / weight;
  }
}

class _Best {
  _Best(this.latest);

  SessionExercise latest;
  int? load;
  double reps = 0;
  double hardSets = 0;

  void add(SessionExercise e) {
    latest = e;
    if (e.bestOneRepMaxGrams case final grams? when grams > (load ?? 0)) load = grams;
    if (e.completedSets > 0) reps = math.max(reps, e.reps / e.completedSets);
    hardSets += e.hardSets;
  }

  ExerciseTrend trend(double change) => ExerciseTrend(
    exerciseId: latest.exerciseId,
    name: latest.name,
    muscleSlug: AnatomyCatalog.normalizeParentSlug(latest.primaryMuscleSlug),
    change: change,
    hardSets: hardSets,
  );
}

/// The exercises that made up most of these workouts, the most important first.
List<ExerciseShare> exerciseShares(Iterable<TrainingSession> sessions) {
  final sets = <String, double>{};
  final names = <String, String>{};
  for (final s in sessions) {
    for (final e in s.exercises) {
      if (e.hardSets <= 0) continue;
      sets[e.exerciseId] = (sets[e.exerciseId] ?? 0) + e.hardSets;
      names[e.exerciseId] = e.name;
    }
  }
  final all = sets.values.sum;
  return [
    for (final MapEntry(key: id, value: count) in sets.entries)
      ExerciseShare(exerciseId: id, name: names[id]!, share: count / all),
  ].sorted((a, b) => b.share != a.share ? b.share.compareTo(a.share) : a.name.compareTo(b.name));
}
