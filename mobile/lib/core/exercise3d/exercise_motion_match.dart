import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';

/// Finds the demonstration that fits an exercise best.
///
/// Built-in exercises have their own. For exercises the user made, the movement
/// words in the name count most, then equipment and trained muscle, so that
/// "Seal Row (dumbbells)" shows a rowing movement and not just any back exercise.
abstract final class ExerciseMotionMatch {
  /// [exact] is false when a similar movement stands in for the real one.
  static ({ExerciseMotion motion, bool exact})? find(
    ExerciseMotionCatalog catalog, {
    String? exerciseId,
    String name = '',
    String equipment = '',
    String? primaryMuscle,
  }) {
    final own = catalog.forExerciseId(exerciseId);
    if (own != null) return (motion: own, exact: true);

    final words = _words(name);
    final muscle = AnatomyCatalog.normalizeParentSlug(primaryMuscle ?? '');
    ExerciseMotion? best;
    var bestScore = double.negativeInfinity;
    for (final motion in catalog.motions.values) {
      final sameMuscle = muscle.isNotEmpty && motion.primaryMuscle == muscle;
      final score =
          _similarity(words, _words(motion.name)) +
          (sameMuscle ? 0.24 : 0) +
          (motion.secondaryMuscles.contains(muscle) ? 0.06 : 0) +
          (equipment.isNotEmpty && motion.equipment == equipment ? 0.16 : 0);
      if (score > bestScore) {
        best = motion;
        bestScore = score;
      }
    }
    if (best == null) return null;
    return (motion: best, exact: bestScore >= 1.3 && _words(best.name).difference(words).isEmpty);
  }

  /// Words that say what the body does; they matter more than the others.
  static const _movements = {
    'curl',
    'press',
    'squat',
    'row',
    'deadlift',
    'raise',
    'fly',
    'extension',
    'pulldown',
    'pull',
    'push',
    'chin',
    'lunge',
    'crunch',
    'plank',
    'dip',
    'shrug',
    'thrust',
    'bridge',
    'kickback',
    'pullover',
    'twist',
    'carry',
    'walk',
    'run',
    'jump',
    'swing',
    'clean',
    'snatch',
    'jerk',
    'rotation',
    'abduction',
    'adduction',
    'hang',
    'climber',
    'burpee',
    'stretch',
    'step',
    'good',
    'crossover',
    'face',
    'rollout',
    'sit',
    'hold',
    'throw',
    'slam',
    'rotate',
    'kick',
  };

  /// Words for the kind of the movement count a little more than equipment.
  static const _variants = {
    'incline',
    'decline',
    'reverse',
    'front',
    'rear',
    'side',
    'lateral',
    'overhead',
    'single',
    'seated',
    'standing',
    'lying',
    'kneeling',
    'hanging',
    'preacher',
    'hammer',
    'sumo',
    'wide',
  };

  static const _sameWord = {
    'db': 'dumbbell',
    'dbs': 'dumbbell',
    'bb': 'barbell',
    'kb': 'kettlebell',
    'bw': 'bodyweight',
    'flye': 'fly',
    'flyes': 'fly',
    'flies': 'fly',
    'flys': 'fly',
    'presses': 'press',
    'crunches': 'crunch',
    'lunges': 'lunge',
    'raises': 'raise',
    'bridges': 'bridge',
    'military': 'overhead',
    'running': 'run',
    'walking': 'walk',
    'walks': 'walk',
    'jumping': 'jump',
    'pushdown': 'pushdown',
    'pressdown': 'pushdown',
    'abs': 'crunch',
    'situp': 'sit',
    'skullcrusher': 'skull',
    'crusher': 'skull',
    'planks': 'plank',
    'squats': 'squat',
    'machine': 'machine',
    'one': 'single',
    'wood': 'chop',
    'woodchopper': 'chop',
  };

  static const _phrases = {
    'rdl': 'romanian deadlift',
    'ohp': 'overhead press',
    'sldl': 'stiff leg deadlift',
    'pushup': 'push up',
    'pushups': 'push up',
    'pullup': 'pull up',
    'pullups': 'pull up',
    'chinup': 'chin up',
    'chinups': 'chin up',
    'pull down': 'pulldown',
    'press down': 'pushdown',
    'push down': 'pushdown',
    'sit up': 'situp',
    'sit ups': 'situp',
    'sit-up': 'situp',
    'lat pull': 'lat pulldown',
    'pull over': 'pullover',
    'kick back': 'kickback',
    'dead lift': 'deadlift',
    'glute ham': 'nordic curl',
    'jumping jack': 'jumping jack jump',
  };

  static Set<String> _words(String name) {
    var text = ' ${name.toLowerCase().replaceAll(RegExp('[^a-z]+'), ' ')} ';
    for (final e in _phrases.entries) {
      text = text.replaceAll(' ${e.key} ', ' ${e.value} ');
    }
    return {
      for (final raw in text.split(' '))
        if (raw.length > 1 && raw != 'the' && raw != 'with' && raw != 'and')
          _sameWord[raw] ??
              (raw.length > 4 && raw.endsWith('s') && !raw.endsWith('ss')
                  ? _sameWord[raw.substring(0, raw.length - 1)] ?? raw.substring(0, raw.length - 1)
                  : raw),
    };
  }

  /// Shared words in relation to all words, 0 (nothing in common) … 1 (same name).
  static double _similarity(Set<String> a, Set<String> b) {
    double weight(Iterable<String> words) => words.fold(
      0,
      (sum, w) =>
          sum +
          (_movements.contains(w)
              ? 3
              : _variants.contains(w)
              ? 1.5
              : 1),
    );
    final total = weight(a) + weight(b);
    return total == 0 ? 0 : 2 * weight(a.intersection(b)) / total;
  }
}
