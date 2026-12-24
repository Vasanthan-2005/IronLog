import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// What the sets of one exercise in one workout are worth for the muscles.
@immutable
class ExerciseEffort {
  const ExerciseEffort({this.hardSets = 0, this.intensity, this.bestOneRepMax});

  /// Sets counted by effort: 1 for a set close to the limit, less for an easy one. Warm-up sets
  /// do not count.
  final double hardSets;

  /// Average load of the working sets as a part of the estimated best single lift at that time
  /// (0 to 1), or null for exercises without a known load.
  final double? intensity;

  /// Estimated best single lift in grams, from the best set of this workout.
  final double? bestOneRepMax;
}

/// Judges how hard sets were, compared with what someone could lift at that time.
///
/// Feed it the workouts in the order they happened. The load alone says little, because 60 kg are
/// a warm-up for one person and the limit for another. So the repetitions of a set are compared
/// with those that would have been possible with that load, going by the best set of the last six
/// months. A set with three or fewer repetitions left counts in full, and easier sets count less.
/// Everything here is an estimate from the logged numbers.
class StrengthHistory {
  final Map<String, List<_Best>> _bests = {};

  /// Older bests no longer say what someone can lift now.
  static const _valid = Duration(days: 182);

  /// A steady ten minutes of cardio counts as about a third of a hard set.
  static const double _cardioPerTenMinutes = 0.35;

  /// The load that could probably be lifted once (Epley). Long sets say little about it.
  static double oneRepMax(num load, int reps) => reps <= 1 ? load.toDouble() : load * (1 + math.min(reps, 15) / 30);

  /// Values the sets of an exercise and remembers its best one for later workouts.
  ExerciseEffort add({
    required String exerciseId,
    required DateTime at,
    required ExerciseVolumeSummary summary,
    List<WorkoutSetEntity> sets = const [],
    bool isCardio = false,
  }) {
    final done = [
      for (final r in summary.setResults)
        if (r.isCompleted && r.setType.isWorkingSet) r,
    ];
    if (done.isEmpty) return const ExerciseEffort();

    if (isCardio || summary.profile.resistanceMode == ResistanceCalculationMode.cardioOrDistance) {
      final seconds = done.fold(0, (sum, r) => sum + r.durationSeconds);
      return ExerciseEffort(hardSets: math.min(3, seconds / 600) * _cardioPerTenMinutes);
    }

    final bests = _bests.putIfAbsent(exerciseId, () => [])..removeWhere((b) => at.difference(b.at) > _valid);
    var load = 0.0, reps = 0;
    for (final r in done) {
      if (r.reps > 0) load = math.max(load, oneRepMax(_loadOf(r), r.reps));
      reps = math.max(reps, r.reps);
    }
    final today = load;
    bests.add(_Best(at, load, reps));
    load = bests.map((b) => b.load).reduce(math.max);
    reps = bests.map((b) => b.reps).reduce(math.max);

    final rpe = {
      for (final s in sets)
        if (s.rpeTenths case final value?) s.id: value / 10,
    };
    var hardSets = 0.0, intensities = 0.0, loaded = 0;
    for (final r in done) {
      final own = _loadOf(r);
      if (load > 0 && own > 0 && r.reps > 0) {
        intensities += math.min(1, own / load);
        loaded++;
      }
      hardSets += r.setType.workingSetCredit * _effort(r, own, load, reps, rpe[r.setId]);
    }
    return ExerciseEffort(
      hardSets: hardSets,
      intensity: loaded == 0 ? null : intensities / loaded,
      bestOneRepMax: loaded == 0 ? null : today,
    );
  }

  static int _loadOf(SetCalculationResult r) => r.estimatedEffectiveLoadGrams ?? r.externalLoadGrams;

  /// 0.4 for an easy set up to 1 for a hard one.
  static double _effort(SetCalculationResult r, int own, double bestLoad, int bestReps, double? rpe) {
    // Holds: half a minute is a full set.
    if (r.reps <= 0) return r.durationSeconds <= 0 ? 1 : (r.durationSeconds / 30).clamp(0.3, 1.0);

    final double left; // repetitions that would still have been possible
    final double part; // done of those that were possible
    if (rpe != null) {
      left = math.max(0, 10 - rpe);
      part = r.reps / (r.reps + left);
    } else if (r.setType == SetType.failure || r.setType == SetType.dropSet) {
      left = 0;
      part = 1;
    } else if (own > 0 && bestLoad > 0) {
      final possible = math.max(r.reps.toDouble(), 30 * (bestLoad / own - 1));
      left = possible - r.reps;
      part = r.reps / possible;
    } else {
      left = math.max(0, bestReps - r.reps).toDouble();
      part = bestReps == 0 ? 1 : r.reps / bestReps;
    }
    final byLeft = 1 - 0.6 * ((left - 3) / 12).clamp(0.0, 1.0);
    final byPart = (part / 0.75).clamp(0.4, 1.0);
    // One or two heavy repetitions are hard, but short work for the muscle.
    final length = r.reps >= 5 ? 1.0 : 0.5 + 0.1 * r.reps;
    return math.max(byLeft, byPart) * length;
  }
}

class _Best {
  const _Best(this.at, this.load, this.reps);

  final DateTime at;
  final double load;
  final int reps;
}
